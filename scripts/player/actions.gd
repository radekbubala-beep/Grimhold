class_name PlayerActions
extends Node
## Local input for tools, attacks, abilities and interaction + the host side that resolves them.

const HOOK_REACH := 24.0
const TOOLS: Array[String] = ["weapon", "axe", "pick", "hammer"]

var player: Player

# Owner
var tool := 0
var cds := {}  ## ability id -> seconds left
var _draw_sound: AudioStreamPlayer
var charge := 0.0:  ## Bow draw 0..1
	set(value):
		charge = value
		if (charge == 0.0 or charge >= 1.0) and is_instance_valid(_draw_sound):
			var fade := _draw_sound.create_tween()
			fade.tween_property(_draw_sound, "volume_db", -55.0, 0.05)
			fade.tween_callback(_draw_sound.queue_free)
			_draw_sound = null
var steady := 0.0  ## Seconds a full draw has been held ("steady" perk).
var prompt_text := ""
var hold := 0.0  ## Revive progress 0..1
var committed := 0.0
var _cd := 0.0
var _alt_cd := 0.0
var _left_next := false  ## Two weapons: the next swing comes from the left hand.
var _focus: Node

# Host
var _charge_t := 0.0
var _charge_hit: Array = []


func _ready() -> void:
	set_process(player.local)
	if player.local:
		player.inv.updated.connect(_on_inventory)


func tool_name() -> String:
	return TOOLS[tool]


## Fists for a swing without a weapon (and for an archer out of arrows).
const FISTS := {"melee": 8.0, "pace": 0.7, "swing": 12.0, "reach": 2.5, "cone": 0.5, "push": 4.0}


## Bare hands: nothing to hit with in either hand (a shield alone does not count).
func unarmed() -> bool:
	return player.inv.main() == "" and _off_weapon() == ""


## A weapon in the left hand that also strikes (an axe), "" for a shield or an empty hand.
func _off_weapon() -> String:
	var off := player.inv.off()
	return off if Items.line_of(off) in Items.hands_of(player.cls).main else ""


## The weapon a hand swings: 0 = right, 1 = left. A left hand without a weapon falls back to the right one and the
## other way round.
func hand_weapon(hand: int) -> String:
	var main := player.inv.main()
	var off := _off_weapon()
	if hand == 1 and off != "":
		return off
	return main if main != "" else off


## Damage, pace, stamina, reach, width and push of one swing with this weapon (Items.LINES), fists without one.
static func swing_of(id: String) -> Dictionary:
	var line: Dictionary = Items.LINES.get(Items.line_of(id), {})
	return line if line.has("melee") else FISTS


## Arrows this archer can still shoot.
func arrows() -> int:
	return 999 if Devtools.on("ammo") else player.inv.box.count("arrow")


## Host.
func _take_arrows(n: int) -> bool:
	if Devtools.on("ammo"):
		return true
	if player.inv.box.count("arrow") < n:
		return false
	player.inv.box.take("arrow", n)
	player.inv.push()
	return true


func has_slot(i: int) -> bool:
	return i == 0 or player.inv.has_tool(TOOLS[i])


## A tool put away or a weapon just made changes what the hands hold.
func _on_inventory() -> void:
	if not has_slot(tool):
		select(0)
	elif tool != 0 and player.view.iron != player.inv.improved(tool_name()):
		player.view.swap_to(tool_name())
	elif tool == 0 and player.view.built_for != [player.inv.main(), player.inv.off()]:
		charge = 0.0
		player.view.swap_to("weapon")
	if player.view.sleeves != [player.inv.gear.chest, player.inv.gear.hands]:
		player.view.sleeves = [player.inv.gear.chest, player.inv.gear.hands]
		player.view.set_skin(player.view.skin)


func select(i: int) -> void:
	if i == tool:
		return
	if not has_slot(i):
		Game.inst.hud.warn("Nie masz: %s. Wytwórz w [Tab]" % Items.get_name_of(TOOLS[i]))
		return
	tool = i
	charge = 0.0
	_cd = maxf(_cd, 0.25)
	player.view.swap_to(tool_name())


# --- Local input --------------------------------------------------------------------

func _process(delta: float) -> void:
	committed = maxf(0.0, committed - delta)
	_cd -= delta
	_alt_cd -= delta
	for a: String in cds:
		cds[a] = maxf(0.0, cds[a] - delta)
	var active := player.can_act() and Game.inst.started
	_update_focus(active, delta)
	_update_zoom(active, delta)
	if not active:
		charge = 0.0
		player.blocking = false
		player.slow_walk = false
		return
	for i in TOOLS.size():
		if Input.is_action_just_pressed("hotbar_%d" % (i + 1)):
			select(i)
	if Input.is_action_just_pressed("hotbar_5"):
		player.inv.req_quick.rpc_id(1, "potion_hp")
	if player.cls == "mage" and Input.is_action_just_pressed("potion_mana"):
		if player.mana > player.max_mana - 5.0:
			Game.inst.hud.warn("Masz pełną manę")
		else:
			player.inv.req_quick.rpc_id(1, "potion_mana")
	if Input.is_action_just_pressed("hotbar_6"):
		throw_bomb()
	if Input.is_action_just_pressed("hotbar_7"):
		throw_hook()
	# While a ghost is up R and the wheel rotate it and the left button places it (see Builder).
	var placing := player.builder.current() != ""
	if tool_name() != "hammer" and not placing:
		if Input.is_action_just_pressed("tool_next"):
			_cycle(1)
		elif Input.is_action_just_pressed("tool_prev"):
			_cycle(-1)
	# R belongs to the hammer for as long as there is something to rotate.
	var turning := placing and Input.is_action_just_pressed("build_rotate")
	for i in Classes.ABILITY_SLOTS:
		if not turning and Input.is_action_just_pressed("ability_%d" % (i + 1)):
			use_ability(i)
	if placing or tool_name() != "weapon":
		charge = 0.0
		player.blocking = false
		player.slow_walk = false
	if placing:
		return
	match tool_name():
		"weapon":
			_weapon_input(delta)
		"axe", "pick":
			if Input.is_action_pressed("attack") and _cd <= 0.0:
				swing_tool()


## Mouse wheel: skips the tools the player does not have.
func _cycle(step: int) -> void:
	var i := wrapi(tool + step, 0, TOOLS.size())
	while not has_slot(i):
		i = wrapi(i + step, 0, TOOLS.size())
	select(i)


func _weapon_input(delta: float) -> void:
	if unarmed():
		charge = 0.0
		player.blocking = false
		player.slow_walk = false
		if Input.is_action_pressed("attack") and _cd <= 0.0:
			melee()
		return
	match player.cls:
		"warrior":
			player.blocking = committed <= 0.0 and Input.is_action_pressed("alt_attack") and player.stamina > 0.0
			if Input.is_action_pressed("attack") and _cd <= 0.0 and not player.blocking:
				melee()
		"archer":
			if arrows() == 0 and charge <= 0.0:
				# Out of arrows: shoving with the bow, as weak as fists.
				player.slow_walk = false
				if Input.is_action_just_pressed("attack"):
					Game.inst.hud.warn("Brak strzał. Wytwórz je w [Tab]")
				if Input.is_action_pressed("attack") and _cd <= 0.0:
					melee()
				return
			player.slow_walk = charge > 0.0
			if Input.is_action_pressed("attack") and _cd <= 0.0:
				if charge <= 0.0:
					steady = 0.0
					_draw_sound = Sfx.draw_string(self)
				var previous := charge
				charge = minf(1.0, charge + delta / 0.9)
				if previous < 1.0 and charge >= 1.0:
					player.view.full_draw()
					Sfx.play("full")
				if charge >= 1.0 and player.perk("steady"):
					if steady < 1.0 and steady + delta >= 1.0:
						Sfx.play("full", -4.0, 1.12)
					steady += delta
			elif charge > 0.0:
				release_arrow()
		"mage":
			if Input.is_action_pressed("attack") and _cd <= 0.0 and _mana(4.0):
				_cd = 0.5
				_launch("bolt")
				req_shot.rpc_id(1, "bolt", player.eye(), player.aim_dir(), 1.0)
			if Input.is_action_just_pressed("alt_attack") and _alt_cd <= 0.0 and _mana(22.0):
				_alt_cd = 1.4
				_launch("fireball")
				req_shot.rpc_id(1, "fireball", player.eye(), player.aim_dir(), 1.0)


func _update_zoom(active: bool, delta: float) -> void:
	var aiming := active and player.cls == "archer" and tool == 0 and not unarmed() and Input.is_action_pressed("alt_attack")
	player.cam.fov = lerpf(player.cam.fov, Settings.fov * (0.62 if aiming else 1.0), 1.0 - exp(-12.0 * delta))


func _mana(amount: float) -> bool:
	if player.mana < amount:
		Game.inst.hud.warn("Za mało many")
		return false
	player.mana -= amount
	return true


## Present immediately for the owner. The other peers use the confirmed projectile spawn.
func _launch(kind: String, tension := 0.0) -> void:
	player.view.launch(kind, tension)
	var cue: Array = Shots.SOUNDS[kind]
	Sfx.play(cue[0], cue[1], cue[2])


func _swing(left := false) -> void:
	player.view.swing(left)
	if tool_name() != "pick" and (tool != 0 or player.cls == "warrior" or unarmed()):
		Sfx.play("swing", -6.0 if tool != 0 else 0.0)
	player.swing_fx.rpc()


## One swing. With two weapons the hands take turns, each swing quicker than either weapon alone.
func melee() -> void:
	var rage := player.frenzy_t > 0.0 and not unarmed()
	var fists := unarmed() or player.cls != "warrior"
	var hand := 0
	if not fists and player.inv.dual():
		hand = 1 if _left_next else 0
	elif not fists and player.inv.main() == "":
		hand = 1
	var w := FISTS if fists else swing_of(hand_weapon(hand))
	if not rage and not player.spend(float(w.swing)):
		Game.inst.hud.warn("Za mało kondycji")
		_cd = 0.3
		return
	if not fists and player.inv.dual():
		_left_next = not _left_next
	_cd = float(w.pace) * (Items.DUAL_PACE if not fists and player.inv.dual() else 1.0) * (0.5 if rage else 1.0)
	var weapon := hand_weapon(hand)
	if not fists:
		committed = _cd * 0.72
		player.view.swing(hand == 1)
		player.view.begin_cut(_cd)
		player.swing_fx.rpc()
		var contact := _cd * ViewModel.CONTACT
		await get_tree().create_timer(contact * 0.58, false).timeout
		if player.downed or tool != 0:
			return
		Sfx.play("swing", 0.0, 0.88)
		await get_tree().create_timer(contact * 0.42, false).timeout
	else:
		_swing(hand == 1)
		await get_tree().create_timer(0.2, false).timeout
	if not player.downed and tool == 0 and weapon == hand_weapon(hand):
		req_melee.rpc_id(1, player.aim_dir(), hand)


func release_arrow() -> void:
	var c := charge
	charge = 0.0
	_cd = 0.25
	if c < 0.2:
		return
	if not player.spend(6.0 + 6.0 * c):
		Game.inst.hud.warn("Za mało kondycji")
		return
	var sure := c >= 1.0 and steady >= 1.0
	_launch("piercer" if sure else "arrow", c)
	steady = 0.0
	req_shot.rpc_id(1, "piercer" if sure else "arrow", player.eye(), player.aim_dir(), c)


func swing_tool() -> void:
	_cd = 0.65
	if not player.spend(5.0):
		Game.inst.hud.warn("Za mało kondycji")
		return
	_swing()
	var id := tool_name()
	await get_tree().create_timer(ViewModel.WORK_CONTACT, false).timeout
	if Game.inst == null:
		return
	var hit := player.aim_ray(Tuning.REACH, Tuning.L_RES | Tuning.L_BUILD | Tuning.L_WORLD)
	if hit and hit.collider is ResNode:
		var n: ResNode = hit.collider
		if ResNode.KINDS[n.kind].tool != id:
			Game.inst.hud.warn("Potrzebna siekiera" if ResNode.KINDS[n.kind].tool == "axe" else "Potrzebny kilof")
			return
		player.view.work_impact(id)
		Game.inst.world.req_hit_at.rpc_id(1, n.rid, id, hit.position)


## Tries to use the ability in the given slot. Returns true when it fired.
func use_ability(slot: int) -> bool:
	if slot >= player.abil.size():
		return false
	var id: String = player.abil[slot]
	var a: Dictionary = Classes.ABIL[id]
	if cds.get(id, 0.0) > 0.0:
		return false
	if unarmed():
		Game.inst.hud.warn("Najpierw wytwórz broń w [Tab]")
		return false
	if arrows() < int(a.get("arrows", 0)):
		Game.inst.hud.warn("Za mało strzał")
		return false
	if a.has("mana"):
		if not _mana(a.mana):
			return false
	elif player.stamina < float(a.sta):
		Game.inst.hud.warn("Za mało kondycji")
		return false
	else:
		player.spend(a.sta)
	if tool != 0:
		select(0)
	cds[id] = float(a.cd)
	_swing()
	var dir := player.aim_dir()
	var flat := (dir * Vector3(1, 0, 1)).normalized()
	match id:
		"charge":
			Sfx.play("dash")
			player.dash(flat * 15.0, 0.45)
		"frenzy":
			player.frenzy_t = 8.0
		"backstep":
			Sfx.play("dash", -3.0, 1.2)
			player.dash(-flat * 12.0, 0.35, 4.0)
	var reach := 30.0 if id in ["meteor", "blizzard"] else 10.0
	var hit := player.aim_ray(reach, Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_ENEMY)
	var point: Vector3 = hit.position if hit else player.eye() + dir * reach
	point.y = 0.0 if not hit or hit.collider is Enemy else point.y
	req_ability.rpc_id(1, id, player.eye(), dir, point)
	return true


func throw_bomb() -> void:
	if player.inv.box.count("bomb") == 0:
		if player.knows("bomb"):
			Game.inst.hud.warn("Brak bomb. Zrobisz je w alchemii")
		return
	if cds.get("bomb", 0.0) > 0.0:
		return
	cds["bomb"] = 1.0
	_swing()
	req_bomb.rpc_id(1, player.eye(), player.aim_dir())


func throw_hook() -> bool:
	if not player.inv.has_tool("hook"):
		if player.knows("hook"):
			Game.inst.hud.warn("Nie masz haka. Zrobisz go w warsztacie")
		return false
	if cds.get("hook", 0.0) > 0.0:
		return false
	var hit := player.aim_ray(HOOK_REACH, Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES)
	if not hit:
		Game.inst.hud.warn("Za daleko dla haka")
		return false
	if not player.spend(12.0):
		Game.inst.hud.warn("Za mało kondycji")
		return false
	cds["hook"] = 5.0
	_swing()
	player.pull_to(hit.position)
	req_rope.rpc_id(1, hit.position)
	return true


# --- Interaction ----------------------------------------------------------------------

func _update_focus(active: bool, delta: float) -> void:
	prompt_text = ""
	_focus = null
	if not active:
		hold = 0.0
		return
	var hit := player.aim_ray(Tuning.REACH, Tuning.L_RES | Tuning.L_BUILD | Tuning.L_ITEM | Tuning.L_PLAYER | Tuning.L_WORLD)
	if hit and hit.collider.has_method("prompt"):
		prompt_text = hit.collider.prompt(player)
		if prompt_text != "":
			_focus = hit.collider
	if _focus is Player:
		if Input.is_action_pressed("interact"):
			hold += delta / Tuning.REVIVE_TIME
			if hold >= 1.0:
				hold = 0.0
				(_focus as Player).req_revive.rpc_id(1)
		else:
			hold = 0.0
		return
	hold = 0.0
	if _focus and Input.is_action_just_pressed("interact"):
		_focus.interact(player)


# --- Host ------------------------------------------------------------------------------

func _allowed() -> bool:
	if not multiplayer.is_server() or player.downed or Game.inst.phase == Game.Phase.OVER:
		return false
	var id := multiplayer.get_remote_sender_id()
	return id == player.pid or id == 0


## Rarity multiplier of a weapon; abilities use the one in the right hand (the left one when the right is empty).
func _power(id := "") -> float:
	return Items.WEAPON_POWER[Items.rarity_of(id if id != "" else hand_weapon(0))]


## hand: 0 = right, 1 = left (two weapons take turns).
@rpc("any_peer", "call_local", "reliable")
func req_melee(dir: Vector3, hand := 0) -> void:
	var fists := unarmed() or (player.cls == "archer" and arrows() == 0)
	if not _allowed() or (player.cls != "warrior" and not fists):
		return
	var id := "" if fists else hand_weapon(clampi(hand, 0, 1))
	var w := swing_of(id)
	var flat := (dir * Vector3(1, 0, 1)).normalized()
	var targets := Game.inst.raid.within(player.global_position, float(w.reach))
	var origin := player.global_position
	targets.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	var hits := 0
	for e: Enemy in targets:
		var to := (e.global_position - player.global_position) * Vector3(1, 0, 1)
		if to.length() < 0.15 or flat.dot(to.normalized()) > float(w.cone):
			var dmg: float = float(w.melee) * (1.0 if fists else _power(id))
			if not fists and player.perk("execute") and not e.def().get("boss", false) and e.hp < e.max_hp * 0.25:
				dmg = maxf(dmg, e.hp + 1.0)
			if hits == 0 and not fists:
				var point := e.center() - flat * float(e.def().radius)
				Game.inst.fx.play.rpc("strike", point, {"normal": -flat})
			e.take(dmg, player.pid, flat * float(w.push))
			hits += 1
			if hits >= 3:
				break
	if hits == 0:
		var damage := float(w.melee) * (1.0 if fists else _power(id))
		if Game.inst.wildlife.melee(player, flat, w, damage):
			hits += 1
	if hits > 0 and not fists:
		_contact.rpc_id(player.pid)


@rpc("authority", "call_local", "unreliable")
func _contact() -> void:
	player.view.impact()


@rpc("any_peer", "call_local", "reliable")
func req_shot(kind: String, from: Vector3, dir: Vector3, power: float) -> void:
	if not _allowed() or unarmed() or from.distance_to(player.eye()) > 3.0:
		return
	dir = dir.normalized()
	power = clampf(power, 0.0, 1.0)
	match [player.cls, kind]:
		["archer", "arrow"]:
			if _take_arrows(1):
				Game.inst.shots.fire("arrow", from, dir, player.pid, lerpf(8.0, 36.0, power) * _power(), lerpf(0.45, 1.0, power))
		["archer", "piercer"]:
			if player.perk("steady") and _take_arrows(1):
				Game.inst.shots.fire("piercer", from, dir, player.pid, 36.0 * _power())
		["mage", "bolt"]:
			Game.inst.shots.fire("bolt", from, dir, player.pid, 17.0 * _power())
		["mage", "fireball"]:
			Game.inst.shots.fire("fireball", from, dir, player.pid, 30.0 * _power())


@rpc("any_peer", "call_local", "reliable")
func req_bomb(from: Vector3, dir: Vector3) -> void:
	if not _allowed() or from.distance_to(player.eye()) > 3.0 or player.inv.box.take("bomb", 1) == 0:
		return
	player.inv.push()
	Game.inst.shots.fire("bomb", from, dir.normalized(), player.pid, 55.0)


@rpc("any_peer", "call_local", "reliable")
func req_rope(to: Vector3) -> void:
	if _allowed() and player.inv.has_tool("hook") and to.distance_to(player.global_position) < HOOK_REACH + 4.0:
		Game.inst.fx.play.rpc("rope", player.global_position + Vector3.UP, {"to": to, "s": "bow"})


@rpc("any_peer", "call_local", "reliable")
func req_ability(id: String, from: Vector3, dir: Vector3, point: Vector3) -> void:
	if not _allowed() or unarmed() or id not in player.abil or from.distance_to(player.eye()) > 3.0:
		return
	if not _take_arrows(int(Classes.ABIL[id].get("arrows", 0))):
		return
	var g := Game.inst
	var at := player.global_position
	var pw := _power()
	var flat := (dir * Vector3(1, 0, 1)).normalized()
	var tint: Color = player.info().color.lightened(0.2)
	match id:
		"charge":
			_charge_t = 0.5
			_charge_hit.clear()
		"whirl":
			g.fx.play.rpc("ring", at, {"r": 3.6, "c": tint, "s": "dash"})
			_area(at, 3.4, 36.0 * pw, 6.0)
		"warcry":
			player.guard_t = 6.0
			g.fx.play.rpc("ring", at, {"r": 12.0, "c": tint, "s": "warcry"})
			for e: Enemy in g.raid.within(at, 14.0):
				e.taunt(player, 6.0)
		"slam":
			var c := at + flat * 1.5
			g.fx.play.rpc("ring", c, {"r": 5.0, "c": tint, "s": "slam"})
			for e: Enemy in g.raid.within(c, 5.0):
				e.stun(2.0)
			_area(c, 5.0, 25.0 * pw, 3.0)
		"multishot":
			for i in 5:
				g.shots.fire("hotarrow" if player.perk("hail") else "arrow", from, dir.rotated(Vector3.UP, (i - 2) * 0.07), player.pid, 22.0 * pw)
		"frenzy":
			player.frenzy_t = 8.0
			g.fx.play.rpc("ring", at, {"r": 2.5, "c": Color("d0302a"), "s": "warcry"})
		"pierce":
			g.shots.fire("piercer", from, dir, player.pid, 60.0 * pw)
		"mark":
			var e := _aimed(from, dir, 45.0, 0.9)
			if e:
				e.mark(8.0)
				g.fx.play.rpc("ring", e.global_position, {"r": 1.6, "c": Color("e0468f"), "s": "trap"})
		"barrier":
			g.fx.play.rpc("ring", at, {"r": 8.0, "c": Color("a9d8ff"), "s": "awaken"})
			for p: Player in g.players.values():
				if not p.downed and not p.offline and p.global_position.distance_to(at) < 8.0:
					p.give_ward(60.0, 10.0)
		"firearrow":
			g.shots.fire("firearrow", from, dir, player.pid, 34.0 * pw)
		"snare":
			g.raid.add_trap(point, player.pid, 25.0 * pw)
		"nova":
			g.fx.play.rpc("ring", at, {"r": 6.5, "c": Color("8fd0ff"), "s": "nova"})
			for e: Enemy in g.raid.within(at, 6.5):
				e.slow(0.45, 4.0)
				if player.perk("permafrost"):
					e.root(2.0)
			_area(at, 6.5, 18.0 * pw, 2.0)
		"chain":
			_chain(from, dir, 36.0 * pw)
		"blizzard":
			if point.distance_to(at) > 34.0:
				return
			g.raid.add_blizzard(point, 7.0, 6.0 * pw, player)
		"icetomb":
			var e := _aimed(from, dir, 30.0, 0.9)
			if e:
				var c := e.global_position
				g.fx.play.rpc("ring", c, {"r": 2.5, "c": Color("8fd0ff"), "s": "nova"})
				for o: Enemy in g.raid.within(c, 2.5):
					o.stun(4.0)
					o.take(20.0 * pw, player.pid)
		"healring":
			g.raid.add_heal_zone(at, 5.0, 5.0, 5.0, player)
		"meteor":
			if point.distance_to(at) > 34.0:
				return
			_meteor(point, 5.0, 95.0 * pw)
			if player.perk("rain"):
				for i in 2:
					await get_tree().create_timer(0.5, false).timeout
					if not is_inside_tree():
						return
					var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(3.0, 5.0)
					_meteor(point + side, 3.5, 55.0 * pw)


func _meteor(point: Vector3, r: float, dmg: float) -> void:
	Game.inst.fx.play.rpc("meteor", point, {"r": r, "t": 1.1})
	await get_tree().create_timer(1.1, false).timeout
	if is_inside_tree():
		_area(point, r, dmg, 8.0)
		Game.inst.structures.ignite(point, r)


func _area(c: Vector3, r: float, dmg: float, push: float) -> void:
	for e: Enemy in Game.inst.raid.within(c, r):
		e.take(dmg, player.pid, ((e.global_position - c) * Vector3(1, 0, 1)).normalized() * push)


## The monster closest to the crosshair, or failing that the nearest one.
func _aimed(from: Vector3, dir: Vector3, reach: float, best: float) -> Enemy:
	var found: Enemy = null
	for e: Enemy in Game.inst.raid.within(player.global_position, reach):
		var dot := dir.dot((e.center() - from).normalized())
		if dot > best:
			best = dot
			found = e
	return found if found else Game.inst.raid.nearest(player.global_position, 12.0)


func _chain(from: Vector3, dir: Vector3, dmg: float) -> void:
	var raid := Game.inst.raid
	var first := _aimed(from, dir, 25.0, 0.9)
	if first == null:
		return
	var points := PackedVector3Array([from + dir * 0.6 + Vector3(0, -0.3, 0)])
	var hit: Array = []
	var e := first
	while e and hit.size() < 5:
		hit.append(e)
		points.append(e.center())
		e = raid.nearest(e.center(), 8.0, hit)
	Game.inst.fx.play.rpc("beam", from, {"points": points, "c": Color("a9c8ff")})
	for i in hit.size():
		hit[i].take(dmg * pow(0.85, i), player.pid)


func _physics_process(delta: float) -> void:
	if _charge_t <= 0.0:
		return
	_charge_t -= delta
	for e: Enemy in Game.inst.raid.within(player.global_position, 1.6):
		if e not in _charge_hit:
			_charge_hit.append(e)
			e.stun(0.6)
			e.take(30.0 * _power(), player.pid, (Basis(Vector3.UP, player.yaw) * Vector3.FORWARD) * 10.0)
