extends "res://tests/smoke.gd"
## Difficulty probe: a simple bot plays the first night. Prints results, asserts nothing.
##   godot --headless --path . --fixed-fps 60 res://tests/balance.tscn -- <class> [runs] [tempo 0-2]
## "goly" = weapon only, "fort" = a ring of 14 wooden walls with a gap and six spikes, no towers or potions.

var _bot: Player


func _ready() -> void:
	if get_parent() != get_tree().root or name != "BalanceDriver":
		var me: Node = get_script().new()
		me.name = "BalanceDriver"
		get_tree().root.add_child.call_deferred(me)
		return
	var args := OS.get_cmdline_user_args()
	var runs := int(args[1]) if args.size() > 1 else 4
	for fort: bool in [false, true]:
		var won := 0
		for i in runs:
			seed(100 + i)
			won += int(await _play(args[0], fort, int(args[2]) if args.size() > 2 else 0))
		print("SUMA %s %s: %d/%d nocy" % [args[0], "fort" if fort else "goly", won, runs])
	get_tree().quit()


func _play(cls: String, fort: bool, tempo: int) -> bool:
	Settings.profile.perks[cls] = Mastery.path_nodes(cls, 0)
	Net.start_solo()
	await frames(5)
	Net.tempo = tempo
	Net.set_my_loadout(cls, Classes.default_abilities(cls, Mastery.path_nodes(cls, 0)), true)
	Net.start_match()
	await frames(10)
	var g := Game.inst
	_bot = g.me()
	_bot.inv.gear.main = Items.weapon_line(cls) + "_0"
	if cls == "warrior":
		_bot.inv.gear.off = "shield_0"
	# What a player can make in a day.
	_bot.inv.box.add("arrow", 75)
	_bot.inv.box.add("potion_mana", 4)
	_bot.inv.push()
	g.structures.place("heart", Vector3.ZERO, 0.0)
	_bot.global_position = Vector3(0, 0.1, 2.5)
	if fort:
		for side in 4:
			var rot := Basis(Vector3.UP, side * PI / 2.0)
			for i in 4:
				if side != 0 or i == 0 or i == 3:
					g.structures.place("wall", rot * Vector3(i - 1.5, 0, 2) * Parts.MODULE, side * PI / 2.0)
		for side in 4:
			var out := Basis(Vector3.UP, side * PI / 2.0)
			for x: float in ([-2.0, 2.0] if side == 0 else [0.0]):
				g.structures.place("spikes", out * Vector3(x, 0, 7.5 if side == 0 else 6.9), side * PI / 2.0)
		g.structures.place("spikes", Vector3(0, 0, 8.8), 0.0)
	await frames(5)
	g.start_night("")
	var total := g.raid.left()
	var t := 0.0
	var low := 999.0
	var heart_low := 999.0
	while g.phase == Game.Phase.NIGHT and t < 400.0:
		_steer(g)
		low = minf(low, _bot.hp)
		if g.structures.heart():
			heart_low = minf(heart_low, g.structures.heart().hp)
		await frames(1)
		t += 1.0 / 60.0
	for a: String in ["attack", "alt_attack", "move_forward", "move_back", "sprint"]:
		Input.action_release(a)
	var won := g.phase == Game.Phase.DAY
	print("  %s %s: %s po %.0f s, zabite %d/%d, najnizsze zycie %.0f, artefakt %.0f" % [cls, "fort" if fort else "goly",
		"WYGRANA" if won else "porazka", t, g.stats.kills, total, low, heart_low])
	if t >= 400.0:
		for e: Enemy in g.raid.all.values():
			print("    utknal %s w %s, cel %s, odleglosc %.1f, bot %s" % [e.kind, e.global_position, e._target, e.global_position.length(), _bot.global_position])
	Net.leave_to_menu()
	await frames(5)
	return won


func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Fights whatever is closest, backs off when ranged, returns to the artifact when nothing is near.
func _steer(g: Game) -> void:
	var p := _bot
	if p.downed:
		return
	var strayed := p.global_position.length() > 14.0
	var e: Enemy = null if strayed else g.raid.nearest(p.global_position, 22.0)
	var melee := p.cls == "warrior"
	if e == null:
		_hold("attack", false)
		_hold("alt_attack", false)
		_hold("move_back", false)
		var home := p.global_position.length() > 3.5
		if home:
			look_at_point(p, Vector3(0, 1.6, 0))
		_hold("move_forward", home)
		return
	var dist := p.global_position.distance_to(e.global_position)
	var flight: float = dist / {"warrior": 1e9, "archer": 46.0, "mage": 34.0}[p.cls]
	look_at_point(p, e.center() + e.velocity * flight + Vector3(0, 4.0 * flight * flight if p.cls == "archer" else 0.0, 0))
	if melee:
		var threat: bool = g.raid.within(p.global_position, 2.6).any(func(x: Enemy) -> bool: return x._wind > 0.0 and x._wind < 0.3)
		_hold("alt_attack", threat and p.stamina > 20.0)
		_hold("attack", dist < 2.5 and not threat)
		_hold("move_forward", dist > 1.9)
		_hold("move_back", false)
	else:
		_hold("attack", not (p.cls == "archer" and p.act.charge >= 0.95))
		_hold("alt_attack", p.cls == "mage" and g.raid.within(e.global_position, 2.8).size() > 1 and p.mana > 40.0)
		_hold("move_forward", false)
		_hold("move_back", dist < 5.0)
	if p.cls == "mage" and p.mana < 25.0:
		p.inv.req_quick("potion_mana")
	var close := g.raid.within(p.global_position, 3.4).size()
	for slot in p.abil.size():
		match str(p.abil[slot]):
			"whirl", "warcry", "slam", "frenzy":
				if close >= 2:
					p.act.use_ability(slot)
			"charge", "multishot", "firearrow", "chain", "pierce":
				if dist < 9.0 and (not melee or dist > 3.0):
					p.act.use_ability(slot)
			"nova":
				if dist < 5.0:
					p.act.use_ability(slot)
			"backstep":
				if dist < 2.5:
					p.act.use_ability(slot)
			"healring":
				if p.hp < p.max_hp * 0.6:
					p.act.use_ability(slot)
