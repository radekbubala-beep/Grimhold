extends "res://tests/smoke.gd"
## Difficulty probe: a simple bot plays the first night. Prints results, asserts nothing.
##   godot --headless --path . --fixed-fps 60 res://tests/balance.tscn -- <class> [runs] [0] [fort]
## "goly" = weapon only, "fort" = gray kit, 11 walls, one opening, two spikes, two healing potions.

var _bot: Player


func _ready() -> void:
	if get_parent() != get_tree().root or name != "BalanceDriver":
		var me: Node = get_script().new()
		me.name = "BalanceDriver"
		get_tree().root.add_child.call_deferred(me)
		return
	var args := OS.get_cmdline_user_args()
	var runs := int(args[1]) if args.size() > 1 else 4
	for fort: bool in ([true] if args.has("fort") else [false, true]):
		var won := 0
		for i in runs:
			seed(100 + i)
			won += int(await _play(args[0], fort, int(args[2]) if args.size() > 2 else 0))
		print("SUMA %s %s: %d/%d nocy" % [args[0], "fort" if fort else "goly", won, runs])
	get_tree().quit()


func _play(cls: String, fort: bool, tempo: int) -> bool:
	Settings.profile = Settings.empty_profile()
	Net.start_solo()
	await frames(5)
	Net.tempo = tempo
	var loadout := Callable(Net, "set_my_loadout")
	if loadout.get_argument_count() == 3:
		loadout.call(cls, [], true)
	else:
		loadout.call(cls, true)
	Net.start_match()
	await frames(10)
	var g := Game.inst
	_bot = g.me()
	assert(_bot.perks.is_empty() and _bot.tree.is_empty())
	_bot.inv.gear.main = Items.weapon_line(cls) + "_0"
	if cls == "warrior":
		_bot.inv.gear.off = "shield_0"
	# What a player can make in a day.
	if fort:
		for slot in Items.ARMOR_SLOTS:
			_bot.inv.gear[slot] = Items.armor_id(cls, slot, 0)
		_bot.inv.box.add("potion_hp", 2)
	if cls == "archer":
		_bot.inv.box.add("arrow", 140)
	if cls == "mage":
		_bot.inv.box.add("potion_mana", 4)
	_bot.inv.push()
	_bot.restore(_bot.max_hp)
	g.structures.place("heart", Vector3.ZERO, 0.0)
	_bot.global_position = Vector3(0, 0.1, 2.5)
	if fort:
		for side in 4:
			var rot := Basis(Vector3.UP, side * PI / 2.0)
			for i in range(-1, 2):
				if side != 0 or i != 0:
					g.structures.place("wall", rot * Vector3(i, 0, 1.5) * Parts.MODULE, side * PI / 2.0)
		for z in [4.6, 5.65]:
			g.structures.place("spikes", Vector3(0, 0, z), 0.0)
	await frames(5)
	g.start_night("")
	var first := g.raid._next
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
		"WYGRANA" if won else "porazka", t, g.stats.kills, g.raid._next - first, low, heart_low])
	if t >= 400.0:
		for e: Enemy in g.raid.all.values():
			print("    utknal %s w %s, cel %s, odleglosc %.1f, bot %s" % [e.kind, e.global_position, e._target, e.global_position.length(), _bot.global_position])
	print("  HP pots ", _bot.inv.box.count("potion_hp"), " arrows ", _bot.inv.box.count("arrow"), " walls+traps ", g.structures.all.size()-1, " position ", _bot.position)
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
	if p.hp < p.max_hp - 36 and p.healing_cd <= 0.0 and p.inv.box.count("potion_hp"):
		p.inv.req_quick("potion_hp")
	var strayed := p.global_position.length() > 14.0
	var e: Enemy
	var best := 19.0
	for candidate: Enemy in g.raid.all.values():
		var d := p.global_position.distance_to(candidate.position)
		if d >= best or (strayed and d > 2.6):
			continue
		var ray := PhysicsRayQueryParameters3D.create(p.eye(), candidate.center(), Tuning.L_BUILD)
		if p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			e = candidate
			best = d
	var melee := p.cls == "warrior"
	if e == null:
		_hold("attack", false)
		_hold("alt_attack", false)
		_hold("move_back", false)
		var home := p.global_position.distance_to(Vector3(0,0,2.4)) > 0.6
		if home:
			look_at_point(p, Vector3(0, 1.6, 2.4))
		_hold("move_forward", home)
		return
	var dist := p.global_position.distance_to(e.global_position)
	var flight: float = dist / {"warrior": 1e9, "archer": 46.0, "mage": 34.0}[p.cls]
	look_at_point(p, e.center() + e.velocity * flight + Vector3(0, 4.0 * flight * flight if p.cls == "archer" else 0.0, 0))
	if melee:
		var threat: bool = g.raid.within(p.global_position, 2.6).any(func(x: Enemy) -> bool: return x._wind > 0.0 and x._wind < 0.3)
		_hold("alt_attack", threat and p.stamina > 20.0)
		_hold("attack", dist < 2.15 and not threat)
		_hold("move_forward", dist > 1.8)
		_hold("move_back", false)
	else:
		_hold("attack", not (p.cls == "archer" and p.act.charge >= 0.95))
		_hold("alt_attack", p.cls == "mage" and g.raid.within(e.global_position, 2.8).size() > 1 and p.mana > 40.0)
		_hold("move_forward", false)
		_hold("move_back", dist < 3.0 and p.global_position.z > 2.0)
	if p.cls == "mage" and p.mana < 25.0:
		p.inv.req_quick("potion_mana")
