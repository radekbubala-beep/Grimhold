class_name Player
extends CharacterBody3D
## One player. Movement is owned by the player's peer; health, buffs and items by the host.

const GRAVITY := 16.0
const EYE := 1.62
const F_BLOCK := 1
const F_TOOL_SHIFT := 1  ## Bits 1-2 of the move flags: what the hand holds (PlayerActions.TOOLS).
const STEP := 0.4
const LOW_STEP := 0.2  ## Tried when a ceiling leaves no room for a full step.
const HEIGHT := 1.7

var pid := 1
var nick := ""
var cls := "warrior"
var abil: Array = []
var perks: Array = []  ## Mastery tree nodes (see Mastery).
var tree: Array = []  ## Unlocks of this account (Progress.TREE).
var local := false

# Replicated by the host
var hp := 100.0
var max_hp := 100.0
var downed := false
var offline := false

# Owner only
var stamina := 100.0
var mana := 0.0
var max_mana := 0.0
var yaw := 0.0
var pitch := 0.0
const PERFECT_WINDOW := 0.16
var _perfect_t := 0.0
var _guard_cd := 0.0
var blocking := false:
	set(value):
		if blocking == value:
			return
		blocking = value
		_send_t = 0.0
		_perfect_t = 0.0
		if value and _guard_cd <= 0.0 and inv.has_shield():
			_perfect_t = PERFECT_WINDOW
			_guard_cd = 0.55
var slow_walk := false
var frenzy_t := 0.0  ## Owner and host.
var ward := 0.0  ## Barrier: damage it still absorbs. Replicated.
var hurt_flash := 0.0
var _sta_wait := 0.0
var _dash := Vector3.ZERO
var _dash_t := 0.0
var _hook := Vector3.ZERO
var _hook_t := 0.0
var _send_t := 0.0
var _stride := 0.0
var _step_from := Vector3.ZERO
var _was_floor := true

# Host only
var guard_t := 0.0
var ward_t := 0.0
var immune_t := 0.0
var healing_cd := 0.0
var _saved_night := -1  ## Last night "unbroken" was used.

var head := Node3D.new()
var cam: Camera3D
var view: ViewModel
var inv := PlayerInventory.new()
var act := PlayerActions.new()
var builder: Builder

var _net_pos := Vector3.ZERO
var _net_pitch := 0.0
var _body: ClassBody  ## What the other players see (model or greybox), see ClassBody.
var plate: Nameplate  ## Nick and armour badge above the head, for the other players.
var armor_r := 0  ## Rarity of the worn chest piece (the armour badge), on every peer.
var _hands := ["", ""]  ## Weapon lines in the hands, on every peer.
var _seen_from := Vector3.ZERO  ## Last position, for the speed of the walk animation.
var _seen_speed := 0.0
var _shape: CollisionShape3D


func info() -> Dictionary:
	return Classes.DB[cls]


func knows(node: String) -> bool:
	return node in tree


func perk(id: String) -> bool:
	return id in perks


## Owner: bought a mastery node during the run.
func learn(now: Array) -> void:
	_req_learn.rpc_id(1, now)


@rpc("any_peer", "call_local", "reliable")
func _req_learn(now: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and (id == pid or id == 0):
		now = Mastery.valid(cls, now)
		_set_perks.rpc(now, Classes.valid_abilities(cls, abil, now))


@rpc("authority", "call_local", "reliable")
func _set_perks(now: Array, now_abil: Array) -> void:
	perks = now
	abil = now_abil
	if local:
		Game.inst.hud.fill_abilities()


func setup(id: int, data: Dictionary) -> void:
	pid = id
	nick = data.name
	cls = data.cls
	abil = data.abil.duplicate()
	perks = data.get("perks", []).duplicate()
	tree = data.get("tree", [])
	max_hp = info().hp
	hp = max_hp
	max_mana = info().mana
	mana = max_mana
	collision_layer = Tuning.L_PLAYER
	collision_mask = Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES | Tuning.L_ENEMY
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	_shape = Grey.col_capsule(self, 0.35, HEIGHT, Vector3(0, HEIGHT * 0.5, 0))


func _ready() -> void:
	local = pid == multiplayer.get_unique_id()
	_net_pos = position
	head.position.y = EYE
	add_child(head)
	inv.name = "Inv"
	inv.player = self
	add_child(inv)
	act.name = "Act"
	act.player = self
	add_child(act)
	if local:
		cam = Camera3D.new()
		cam.near = 0.005  # The first-person hands are drawn ViewModel.SHRINK times nearer than they look.
		cam.far = Tuning.VIEW_FAR
		cam.fov = Settings.fov
		head.add_child(cam)
		cam.make_current()
		# Faint personal light so that the night is dark but still playable.
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffd9a8")
		lamp.light_energy = 0.5
		lamp.omni_range = 9.0
		lamp.light_cull_mask = 0xFFFFF & ~ViewModel.LAYER  # The hands have a lamp of their own.
		cam.add_child(lamp)
		view = ViewModel.new()
		view.player = self
		cam.add_child(view)
		builder = Builder.new()
		builder.player = self
		add_child(builder)
		Settings.changed.connect(func() -> void: cam.fov = Settings.fov)
		# Face the middle of the starting circle.
		yaw = atan2(position.x, position.z)
	else:
		_build_body()


func _build_body() -> void:
	_body = ClassBody.make(cls)
	_body.profile = Net.players.get(pid, {}).get("avatar", ClassBody.Avatar.DEFAULT)
	_body.apply_skin(_body.skin)
	add_child(_body)
	_seen_from = global_position
	plate = Nameplate.make(nick, info().color)
	add_child(plate)
	plate.set_armor(armor_r)
	show_hands(_hands[0], _hands[1])


## Every peer sees what is in the hands of every player: weapon lines (Items.LINES), "" for an empty hand.
func show_hands(main_line: String, off_line: String) -> void:
	_hands = [main_line, off_line]
	if _body:
		_body.set_hands(main_line, off_line)


## Every peer knows the armour rarity of every player: the HUD team list and the badge above the head show it.
func show_armor(r: int) -> void:
	armor_r = r
	if plate:
		plate.set_armor(r)


# --- Movement -------------------------------------------------------------------

func can_act() -> bool:
	return not downed and Game.inst.phase != Game.Phase.OVER and not Game.inst.hud.busy()


func _unhandled_input(e: InputEvent) -> void:
	if local and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(e.relative)


func look(rel: Vector2) -> void:
	var zoom := cam.fov / Settings.fov
	yaw -= rel.x * 0.0044 * Settings.sensitivity * zoom
	pitch = clampf(pitch - rel.y * 0.0044 * Settings.sensitivity * zoom, -1.5, 1.5)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		guard_t = maxf(0.0, guard_t - delta)
		_perfect_t = maxf(0.0, _perfect_t - delta)
		_guard_cd = maxf(0.0, _guard_cd - delta)
		immune_t = maxf(0.0, immune_t - delta)
		healing_cd = maxf(0.0, healing_cd - delta)
		ward_t = maxf(0.0, ward_t - delta)
		if ward > 0.0 and ward_t <= 0.0:
			_set_ward.rpc(0.0)
	frenzy_t = maxf(0.0, frenzy_t - delta)
	_footsteps()
	if not local:
		var k := 1.0 - exp(-14.0 * delta)
		global_position = global_position.lerp(_net_pos, k)
		rotation.y = lerp_angle(rotation.y, yaw, k)
		head.rotation.x = lerpf(head.rotation.x, _net_pitch, k)
		_animate_body(delta)
		return
	rotation.y = yaw
	head.rotation.x = pitch
	head.position.y = lerpf(head.position.y, 0.5 if downed else EYE, 1.0 - exp(-8.0 * delta))
	hurt_flash = maxf(0.0, hurt_flash - delta * 2.0)
	_regen(delta)
	_local_move(delta)
	_send_t -= delta
	if _send_t <= 0.0 and Game.inst.started:
		_send_t = 0.05
		# Bits 3..9 carry draw tension or guard recoil in the same ordered snapshot as the equipped slot.
		var flags := (F_BLOCK if blocking else 0) | act.tool << F_TOOL_SHIFT
		if cls == "warrior" and view.guard_recoil > 0.02:
			flags |= roundi(view.guard_recoil * 100.0) << 3
		elif cls == "archer":
			flags |= roundi(act.charge * 100.0) << 3
		_net_move.rpc(global_position, yaw, pitch, flags)


## Another player's body follows what that player does: walking, running, blocking, lying downed.
func _animate_body(delta: float) -> void:
	if _body == null or delta <= 0.0:
		return
	var moved := (global_position - _seen_from) * Vector3(1, 0, 1)
	_seen_from = global_position
	_seen_speed = lerpf(_seen_speed, moved.length() / delta, 1.0 - exp(-10.0 * delta))
	if offline:
		_body.draw_target = 0.0
	if _body.guard:
		_body.guard.aim_pitch = head.rotation.x * _body._draw
	_body.play_state(_seen_speed > 0.4, blocking, downed, _seen_speed)


## Runs on every peer: the local player hears itself, the others are placed in the world.
func _footsteps() -> void:
	var moved := (global_position - _step_from) * Vector3(1, 0, 1)
	_step_from = global_position
	if local:
		var floored := is_on_floor()
		if floored and not _was_floor:
			Sfx.play("step", 5.0, 0.75)
		_was_floor = floored
		if not floored or downed or Devtools.on("fly"):
			return
	_stride += moved.length()
	if _stride > 2.1:
		_stride = 0.0
		if local:
			Sfx.play("step")
		elif not downed:
			Sfx.at("step", global_position, 4.0, 1.0, 25.0)


func _regen(delta: float) -> void:
	_sta_wait -= delta
	if _sta_wait <= 0.0:
		stamina = minf(100.0, stamina + 16.0 * delta)
	mana = minf(max_mana, mana + float(info().get("regen", 0.0)) * delta)


## Spends stamina if there is any left; like in Valheim the last bit may overdraw to zero.
func spend(amount: float) -> bool:
	if stamina < minf(amount, 5.0):
		return false
	stamina = maxf(0.0, stamina - amount)
	_sta_wait = 0.8
	return true


func dash(dir: Vector3, seconds: float, hop := 0.0) -> void:
	_dash = dir
	_dash_t = seconds
	if hop > 0.0:
		velocity.y = hop


func pull_to(point: Vector3) -> void:
	_hook = point
	_hook_t = 1.6


func teleport(to: Vector3) -> void:
	global_position = to
	velocity = Vector3.ZERO
	_hook_t = 0.0
	_dash_t = 0.0


## Flight on the grappling hook. Ends at the target with a hop that carries over the edge of a wall.
func _hook_move(delta: float) -> void:
	_hook_t -= delta
	var to := _hook - global_position
	velocity = to.normalized() * 19.0
	move_and_slide()
	if to.length() < 1.3 or _hook_t <= 0.0 or downed:
		_hook_t = 0.0
		velocity = (to * Vector3(1, 0, 1)).normalized() * 5.0 + Vector3.UP * 5.0


## Local +Z points away from the wall. Keep the capsule outside the rungs
## until its feet clear the landing, then allow ordinary forward movement.
func _climb(wish: Vector3) -> bool:
	if wish.is_zero_approx() or Input.is_action_just_pressed("jump"):
		return false
	var reach := Vector3(1.6, 1.4, 1.6)
	var feet := Transform3D(Basis.IDENTITY, global_position - Vector3.UP * 0.7)
	for s: Structure in Game.inst.structures.touching(feet, reach, reach):
		if s.part != "ladder":
			continue
		var at := s.to_local(global_position)
		var top := Parts.STOREY + Parts.BOARD
		var toward := -wish.dot(s.global_basis.z)
		if absf(at.x) > 0.48 or at.z < 0.32 or at.z > 0.66 or at.y < -0.15 or at.y > top + 0.12:
			continue
		if toward > 0.6 and at.y < top:
			velocity = Vector3.UP * 3.0 - s.global_basis.z * 0.8
		elif toward < -0.6 and at.y > 0.18 and not is_on_floor():
			velocity = Vector3.DOWN * 2.6 - s.global_basis.z * 0.6
		else:
			continue
		move_and_slide()
		return true
	return false


func _local_move(delta: float) -> void:
	if Devtools.on("fly"):
		_fly(delta)
		return
	if _hook_t > 0.0:
		_hook_move(delta)
		return
	var wish := Vector3.ZERO
	var speed: float = info().speed * Devtools.num("speed", 1.0)
	if can_act():
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wish = global_basis * Vector3(v.x, 0, v.y)
		if act.committed > 0.0:
			speed *= 0.36 if v.y > 0.0 else 0.6
		elif slow_walk or blocking:
			speed *= 0.55
		elif Input.is_action_pressed("sprint") and v.y < -0.1 and stamina > 1.0:
			speed *= 1.5
			stamina = maxf(0.0, stamina - 10.0 * delta)
			_sta_wait = 0.6
		if Input.is_action_just_pressed("jump") and is_on_floor() and spend(8.0):
			velocity.y = 5.6
			Sfx.play("step", 0.0, 1.2)
	if _climb(wish):
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.move_toward(wish * speed, (45.0 if is_on_floor() else 14.0) * delta)
	_dash_t -= delta
	if _dash_t > 0.0:
		flat = _dash
	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_step_up(flat * delta)
	move_and_slide()
	if global_position.y < -5.0:
		global_position = Vector3(0, 1, 0)


## Test range: free flight through walls. Space up, Ctrl down, Shift faster.
func _fly(delta: float) -> void:
	velocity = Vector3.ZERO
	if not can_act():
		return
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(v.x, 0, v.y)
	dir.y += float(Input.is_action_pressed("jump")) - float(Input.is_physical_key_pressed(KEY_CTRL))
	global_position += dir * (30.0 if Input.is_action_pressed("sprint") else 11.0) * Devtools.num("speed", 1.0) * delta
	global_position.y = maxf(global_position.y, 0.0)


## Walks over low edges (floors, rubble) without jumping.
func _step_up(motion: Vector3) -> void:
	if not is_on_floor() or motion.length() < 0.001:
		return
	var ahead := motion.normalized() * maxf(motion.length(), 0.08)
	if not test_move(global_transform, ahead):
		return
	var step := STEP
	if test_move(global_transform, Vector3.UP * step):
		step = LOW_STEP
		if test_move(global_transform, Vector3.UP * step):
			return
	var raised := global_transform.translated(Vector3.UP * step)
	if test_move(raised, ahead):
		return
	var c := KinematicCollision3D.new()
	if test_move(raised.translated(ahead), Vector3.DOWN * step, c) and c.get_normal().y > 0.7:
		global_position.y += step - c.get_travel().length() + 0.01


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _net_move(pos: Vector3, new_yaw: float, new_pitch: float, flags: int) -> void:
	if multiplayer.get_remote_sender_id() != pid:
		return
	_net_pos = pos
	yaw = new_yaw
	_net_pitch = new_pitch
	blocking = flags & F_BLOCK != 0
	if _body:
		var intensity := clampf(float((flags >> 3) & 127) * 0.01, 0.0, 1.0)
		if cls == "archer":
			_body.draw_target = intensity
		elif cls == "warrior" and _body.guard:
			_body.guard.recoil = intensity
		_body.hold(PlayerActions.TOOLS[clampi(flags >> F_TOOL_SHIFT & 3, 0, PlayerActions.TOOLS.size() - 1)])


@rpc("any_peer", "call_remote", "unreliable")
func swing_fx() -> void:
	if multiplayer.get_remote_sender_id() != pid or local:
		return
	if not _body or _body.held not in ["pick", "hammer"]:
		Sfx.at("swing", global_position, 0.0, 1.0, 25.0)
	if _body:
		_body.attack()
		if cls == "warrior" and _body.held == "weapon" and _body.main_line == "sword":
			_body.time_attack(Items.LINES.sword.pace)


# --- Health (host) ----------------------------------------------------------------

func hurt(amount: float, from: Vector3, melee: Enemy = null) -> void:
	if not multiplayer.is_server() or downed or offline or Game.inst.phase == Game.Phase.OVER:
		return
	if Devtools.on("god"):
		_hurt_fx.rpc_id(pid, false)
		return
	if immune_t > 0.0:
		_hurt_fx.rpc_id(pid, true, 0.0)
		return
	amount *= 1.0 - inv.armor_cut()
	amount *= 1.0 - float(info().get("tough", 0.0))
	if guard_t > 0.0:
		amount *= 0.6
	if frenzy_t > 0.0:
		amount *= 1.3
	for p: Player in Game.inst.players.values():
		if p != self and p.blocking and not p.downed and p.perk("bulwark") and p.inv.has_shield() and p.global_position.distance_to(global_position) < 5.0:
			amount *= 0.5
			break
	var blocked := false
	if blocking:
		# A shield stops most of a blow, a parry with the weapon half; the shield perks need a shield.
		var shield := inv.has_shield()
		var to := (from - global_position) * Vector3(1, 0, 1)
		var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
		if (shield and perk("bulwark")) or to.length() < 0.1 or fwd.dot(to.normalized()) > 0.25:
			amount *= 1.0 - (Items.SHIELD_BLOCK[Items.rarity_of(inv.off())] if shield else Items.PARRY)
			blocked = true
			if shield and melee != null and not melee.def().get("boss", false) and not melee.def().get("ranged", false):
				var perfect := _perfect_t > 0.0 and fwd.dot(to.normalized()) > 0.25
				if perfect:
					_perfect_t = 0.0
					melee.stun(1.15)
					Game.inst.fx.play.rpc("ring", melee.center(), {"r": 0.75, "c": Color("ffdf85"), "s": "bash"})
				if perk("riposte"):
					melee.stun(0.6)
					melee.take(20.0, pid, to.normalized() * 3.0)
				if perfect:
					_hurt_fx.rpc_id(pid, true, 0.0)
					return
	if ward > 0.0:
		var eaten := minf(ward, amount)
		amount -= eaten
		_set_ward.rpc(ward - eaten)
		if amount <= 0.0:
			_hurt_fx.rpc_id(pid, true, 0.0)
			return
	if amount >= hp and perk("unbroken") and _saved_night != Game.inst.night:
		_saved_night = Game.inst.night
		immune_t = 3.0
		_vitals.rpc(1.0, false)
		Game.inst.fx.play.rpc("ring", global_position, {"r": 3.0, "c": Color("cfe0ff"), "s": "warcry"})
		Game.inst.toast_all("%s nie daje się powalić!" % nick)
		return
	if amount >= hp and inv.box.take("phoenix", 1) > 0:
		inv.push()
		_vitals.rpc(max_hp * 0.5, false)
		Game.inst.fx.play.rpc("ring", global_position, {"r": 6.0, "c": Color("ffb35a"), "s": "awaken"})
		for e: Enemy in Game.inst.raid.within(global_position, 6.0):
			e.stun(2.0)
		Game.inst.toast_all("%s powstaje z popiołów!" % nick)
		return
	hp = maxf(0.0, hp - amount)
	_vitals.rpc(hp, hp <= 0.0)
	_hurt_fx.rpc_id(pid, blocked)
	if downed:
		Game.inst.toast_all("%s pada na ziemię!" % nick)
		Game.inst.check_wipe()


## Host: this player killed a monster.
func on_kill(e: Enemy) -> void:
	if perk("leech"):
		heal(10.0)
	if perk("slaughter"):
		if frenzy_t > 0.0 and not local:
			frenzy_t += 1.0
		if not offline:
			_slaughter.rpc_id(pid)
	if perk("combust") and e.burning():
		var at := e.global_position
		await get_tree().create_timer(0.15, false).timeout
		if not is_inside_tree():
			return
		Game.inst.fx.play.rpc("ring", at, {"r": 3.0, "c": Color("ff7a2e"), "s": "explosion"})
		for o: Enemy in Game.inst.raid.within(at, 3.0):
			o.burn(6.0, 3.0, pid)
			o.take(20.0, pid, (o.global_position - at).normalized() * 3.0)


@rpc("authority", "call_local", "reliable")
func _slaughter() -> void:
	act.cds.erase("charge")
	if frenzy_t > 0.0:
		frenzy_t += 1.0


## Host.
func give_ward(amount: float, seconds: float) -> void:
	ward_t = seconds
	_set_ward.rpc(amount)


@rpc("authority", "call_local", "reliable")
func _set_ward(amount: float) -> void:
	ward = amount


## Host -> owner, who keeps count of mana and stamina.
func refill(new_mana: float, new_stamina: float) -> void:
	if not offline:
		_refill.rpc_id(pid, new_mana, new_stamina)


@rpc("authority", "call_local", "reliable")
func _refill(new_mana: float, new_stamina: float) -> void:
	mana = minf(max_mana, mana + new_mana)
	stamina = minf(100.0, stamina + new_stamina)


func heal(amount: float) -> void:
	if not downed and hp < max_hp:
		_vitals.rpc(minf(max_hp, hp + amount), false)


## Also lifts a downed player.
func restore(to_hp: float) -> void:
	_vitals.rpc(to_hp, false)


@rpc("authority", "call_local", "reliable")
func _vitals(new_hp: float, is_down: bool) -> void:
	hp = new_hp
	if is_down != downed:
		downed = is_down
		if downed and local:
			Sfx.play("down")
		elif downed:
			Sfx.at("down", global_position)
		else:
			Sfx.at("heal", global_position)
		blocking = false
		if view:
			view.visible = not downed


@rpc("authority", "call_local", "reliable")
func _hurt_fx(blocked: bool, cost := -1.0) -> void:
	if blocked:
		Sfx.play("block", 0.0, 1.24 if cost == 0.0 else 0.94)
		if view:
			view.guard_recoil = 1.0 if cost == 0.0 else 0.55
		if cost < 0.0:
			cost = float(info().get("block", 9.0)) * (1.0 if inv.has_shield() else Items.PARRY_COST)
			_sta_wait = 0.8
		stamina = maxf(0.0, stamina - cost)
		if stamina <= 0.0:
			blocking = false
	else:
		hurt_flash = 1.0
		Sfx.play("hurt")


# --- Reviving ---------------------------------------------------------------------

func prompt(_p: Player) -> String:
	return "[E]  Przytrzymaj, aby podnieść: " + nick if downed and not offline else ""


func interact(_p: Player) -> void:
	pass  # Held interaction, see PlayerActions.


@rpc("any_peer", "call_local", "reliable")
func req_revive() -> void:
	if not multiplayer.is_server() or not downed:
		return
	var p := Game.inst.sender_player()
	if p and p != self and not p.downed and p.global_position.distance_to(global_position) < 4.5:
		restore(max_hp * 0.4)
		Game.inst.toast_all("%s podnosi: %s" % [p.nick, nick])


# --- Aim helpers --------------------------------------------------------------------

func eye() -> Vector3:
	return global_position + Vector3(0, EYE, 0)


func aim_dir() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD


## Local raycast from the camera.
func aim_ray(dist: float, mask: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(eye(), eye() + aim_dir() * dist, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)
