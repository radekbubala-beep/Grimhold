class_name ViewModel
extends Node3D
## First-person hands. Pure presentation. A class with a model uses the model's own arms and mitten hands (FPHand),
## which close round each prop and reach from the shoulders; the other classes keep hands of primitives. Props hang in
## _rp / _lp, which move with the hands: their origin is the centre of the handle the hand grips.
## Everything here is drawn SHRINK times smaller and that much nearer the camera: the picture is the same, but no
## weapon or hand reaches further than a few centimetres from the eye, so it never goes into another character, a
## monster or a wall (the bodies keep the camera further away than that). Its own lamp lights it as the camera's lamp
## lights the world (the near hands would be over-lit by it), and it casts no shadows.

var player: Player
var _right := Node3D.new()
var _left := Node3D.new()
const BowRig = preload("res://scripts/player/bow_rig.gd")
const Focus = preload("res://scripts/player/staff_focus.gd")
const Trail = preload("res://scripts/world/combat_trail.gd")
var _arrow: Node3D
var _bow: BowRig
var _focus: Focus
var _trail := Trail.new(Color("d4e4ee", 0.26), 0.085)
var _pending := ""
var _lower := 0.0
var _look := Vector2.ZERO
var _lag := Vector2.ZERO
var _drift := Vector3.ZERO
var _breath := 0.0
var _stride := 0.0
const READY_AFTER_SHOT := 2.2
var _ready_time := 0.0
var _present := 0.0
var _active_time := 0.0
var _raised := 0.0
var _tension := 0.0
var _release := 0.0
var _fire := false
var launch_origin := Vector3.ZERO
var _roll := 0.0
var _impact := 0.0
const WORK_TIME := 0.60
const WORK_CONTACT := 0.22
var _struck := false
var _work_ready := 0.0
var _carry_start := 1.0
const CONTACT := 0.39
var guard_recoil := 0.0
var _guard := 0.0
var _cut_duration := 0.38
var _freeze := 0.0
var _reverse := false
var _chain := 0.0
var _swing := 1.0  ## 0..1 progress, 1 = idle
var _swing_left := false  ## Two weapons: this swing is the left hand's.
var iron := false
var sleeves := []
var built_for := []  ## The hands the weapons were built for (main, off), so a change in the bag rebuilds them.
var _raise := 0.0  ## 0..1 equip animation
var _tool := "weapon"
var _bob := 0.0
var _rh := Node3D.new()  ## Right model hand and its prop, turned together (a blade shows its flat).
var _lh := Node3D.new()  ## The same for the left hand.
var _rp := Node3D.new()  ## Props of the right hand.
var _lp := Node3D.new()  ## Props of the left hand.
var hands := {}  ## "R" / "L" -> FPHand, for a class with a model.
var skin := "default"  ## Skins id of your own hands.
var _hands_cls := "-"  ## Class the model hands were made for.
## Model hands: how the hand and its prop lean in the view (radians, right hand; the left mirrors it).
const HAND_TILT := Vector3(0.6, 0.0, 0.5)
const HAND_LIFT := 0.08  ## Model hands sit this much higher in their holder than the primitive ones did (m).
const SHRINK := 0.1
const LAYER := 1 << 19  ## Visual layer of the view model: only its own lamp lights it.
## Model arms: where the shoulders are (camera axes, m before SHRINK) and which way the elbows point.
const SHOULDER := Vector3(0.2, -0.3, 0.08)
const ELBOW_OUT := Vector3(0.72, -1.0, 0.68)


func _ready() -> void:
	scale = Vector3.ONE * SHRINK
	var lamp := OmniLight3D.new()  # As the camera's lamp (energy 0.5, range 9 m) at SHRINK distances: falloff is 1/d.
	lamp.light_color = Color("ffd9a8")
	lamp.light_energy = 0.5 * SHRINK
	lamp.omni_range = 9.0
	lamp.light_cull_mask = LAYER
	add_child(lamp)
	add_child(_trail)
	add_child(_right)
	add_child(_left)
	_right.scale = Vector3.ONE * 0.90
	_left.scale = Vector3.ONE * 0.90
	_right.add_child(_rh)
	_left.add_child(_lh)
	_rh.add_child(_rp)
	_lh.add_child(_lp)
	show_tool("weapon")


## The model hands of the player's class (none for a class without a model); made again when the class changes.
func _make_hands() -> void:
	for h: FPHand in hands.values():
		h.queue_free()
	hands.clear()
	_hands_cls = player.cls
	for s: String in ["R", "L"]:
		var h := FPHand.make(player.cls, s, skin)
		if h:
			h.view = self
			var m := 1.0 if s == "R" else -1.0
			h.shoulder = Vector3(SHOULDER.x * m, SHOULDER.y, SHOULDER.z)
			h.elbow_out = Vector3(ELBOW_OUT.x * m, ELBOW_OUT.y, ELBOW_OUT.z)
			hands[s] = h
			(_rh if s == "R" else _lh).add_child(h)
	_rh.rotation = Vector3.ZERO
	_lh.rotation = Vector3.ZERO


## Your own hands in another skin.
func set_skin(id: String) -> void:
	skin = id
	for h: FPHand in hands.values():
		h.paint(id)
		preload("res://scripts/player/outfit.gd").apply(h.model, player.cls, player.inv.gear)


func held() -> String:
	return _tool


func swing(left := false) -> void:
	if _pending != "":
		show_tool(_pending)
	_release = 0.0
	_struck = false
	_carry_start = 1.0 - smoothstep(0.0, 0.48, _work_ready)
	_cut_duration = WORK_TIME if _working() else 0.38
	_freeze = 0.0
	_swing = 0.0
	_swing_left = left


func begin_cut(duration: float) -> void:
	_cut_duration = duration
	_reverse = _chain > 0.0 and not _reverse
	_chain = duration + 0.32


func impact() -> void:
	if _tool == "weapon" and _swing < 0.64:
		_freeze = 0.033
		_impact = 1.0


func swap_to(t: String) -> void:
	if _pending == t:
		return
	_pending = t
	Sfx.play("equip")


func full_draw() -> void:
	if _bow:
		_bow.flash = 0.14


func launch(kind: String, tension: float) -> void:
	swing()
	launch_origin = Vector3.ZERO
	if _focus:
		launch_origin = player.cam.to_local(_focus.global_position) / SHRINK
	elif _arrow:
		launch_origin = player.cam.to_local(_arrow.to_global(Vector3.FORWARD * BowRig.LENGTH * 0.5)) / SHRINK
	_release = tension
	if tension > 0.0:
		_ready_time = READY_AFTER_SHOT
	_fire = kind == "fireball"
	_cut_duration = 0.25 if tension > 0 else (0.62 if _fire else 0.47)


## The edge lags the wrist on entry and leads it through the follow-through.
func _cut(hand: Node3D, side: float, sway: Vector3) -> void:
	var t := _swing
	var wind := smoothstep(0.0, 0.24, t)
	var drive := smoothstep(0.215, 0.56, t)
	var edge := smoothstep(CONTACT - 0.125, CONTACT + 0.125, t)
	var settle := smoothstep(0.555, 1.0, t)
	var dir := side * (-1.0 if _reverse else 1.0)
	var reach := sin(PI * drive)
	var weight := wind * (1.0 - settle)
	var rest := Vector3(0.36 * side, -0.36, -0.62) + sway
	var pos := Vector3((0.18 - 0.229 * reach) * side + dir * (0.26 - drive * 0.53),
		-0.18 - drive * 0.17 + reach * 0.025, -0.55 - reach * 0.29 - drive * 0.19)
	var rot := Vector3(-0.54 - 0.71 * edge - 0.22 * reach,
		-0.13 * side + dir * (edge - 0.5) * 1.65, -0.5 * side + dir * (edge - 0.5) * 2.45)
	var rebound := sin(PI * settle) * (1.0 - settle)
	hand.position = rest.lerp(pos, weight) + Vector3(dir * -0.055, -0.063, 0.028) * rebound
	hand.rotation = Vector3(-0.35, -0.15 * side, -0.12 * side).lerp(rot, weight)
	hand.rotation.x -= rebound * 0.32
	_roll = dir * weight * (0.007 - 0.020 * drive - 0.005 * _impact)


func show_tool(t: String) -> void:
	_pending = ""
	_lower = 0.0
	_ready_time = 0.0
	_present = 0.0
	_tension = 0.0
	_release = 0.0
	_fire = false
	_freeze = 0.0
	_trail.reset()
	_bow = null
	_focus = null
	_look = Vector2(player.yaw, player.pitch)
	_swing = 1.0
	_chain = 0.0
	if t == "weapon" and player.act.unarmed():
		t = "fists"
	_tool = t
	if _hands_cls != player.cls:
		_make_hands()
	built_for = [player.inv.main(), player.inv.off()]
	iron = player.inv.improved(t)
	sleeves = [player.inv.gear.chest, player.inv.gear.hands]
	set_skin(skin)
	_raise = 0.0
	_work_ready = 0.0
	_struck = false
	_own_layer.call_deferred()
	for side: Node3D in [_rp, _lp]:
		for c in side.get_children():
			c.hide()
			c.queue_free()
	_arrow = null
	if not hands.is_empty():
		_show_model_hands(t)
		return
	var wood := Grey.flat(Color("6e5a42"))
	var metal := Grey.flat(Color("aab0b6"))
	match t:
		"axe", "pick", "hammer":
			ToolProps.build(_rp, t)
		"fists":
			for side: Node3D in [_rp, _lp]:
				Grey.box(side, Vector3(0.1, 0.1, 0.3), Vector3(0, 0, 0.12), Grey.flat(player.info().color.darkened(0.35)))
				Grey.box(side, Vector3(0.12, 0.12, 0.13), Vector3(0, 0, -0.08), Grey.flat(Color("c9a98a")))
		"weapon":
			match player.cls:
				"warrior":
					_hand_weapon(_rp, Items.line_of(player.inv.main()), wood, metal)
					var off := Items.line_of(player.inv.off())
					if off == "shield":
						Grey.box(_lp, Vector3(0.38, 0.5, 0.05), Vector3.ZERO, Grey.flat(player.info().color.darkened(0.45)))
						Grey.ball(_lp, 0.07, Vector3.ZERO, metal)
					else:
						_hand_weapon(_lp, off, wood, metal)
				"archer":
					ToolProps.build(_rp, "bow")
					_bind_props()
				"mage":
					Grey.cyl(_rp, 0.02, 0.025, 1.1, Vector3(0, 0.1, 0), wood)
					Grey.ball(_rp, 0.075, Vector3(0, 0.7, 0), Grey.flat(player.info().color, 2.5))


## Model hands: each holds its prop (or makes a fist), a hand with nothing to do is put away.
func _show_model_hands(t: String) -> void:
	var want := ["", ""]
	match t:
		"fists":
			pass
		"weapon":
			want = [Items.line_of(player.inv.main()), Items.line_of(player.inv.off())]
		_:
			want = [t, ""]
	for i in 2:
		var holder: Node3D = _rp if i == 0 else _lp
		var h: FPHand = hands["R" if i == 0 else "L"]
		if want[i] in ["axe", "pick"]:
			preload("res://scripts/player/work_tool.gd").build(holder, t, iron)
		else:
			ToolProps.build(holder, want[i], iron or Items.rarity_of(built_for[i]) == 1 and t == "weapon")
		# A blade turns on its own handle so its flat faces the camera, as the primitive weapons did (the grip stays).
		holder.rotation.y = PI / 2.0 if want[i] in ["sword", "waraxe", "greatsword"] else 0.0
		# The forearm is square to the handle: a handle leaning back over the wrist and in towards the middle brings the
		# arm in from the bottom corner instead of pointing at the camera. A shield is held flat towards the enemy.
		var mirror := 1.0 if i == 0 else -1.0
		var hand_node: Node3D = _rh if i == 0 else _lh
		var flat: bool = want[i] in ["shield", "bow"]
		hand_node.rotation = Vector3.ZERO if flat else Vector3(HAND_TILT.x, HAND_TILT.y * mirror, HAND_TILT.z * mirror)
		hand_node.position = Vector3.ZERO if flat else Vector3(0, HAND_LIFT, 0)
		h.rotation = Vector3.ZERO
		h.visible = t == "fists" or want[i] != ""
		h.set_hold(HandGrip.FIST if want[i] == "" else ToolProps.grip(want[i]))
	if _working():
		# The two palm frames rotate independently around one rigid shaft.
		_rh.transform = Transform3D.IDENTITY
		_lh.transform = Transform3D.IDENTITY
		hands.L.visible = true
		hands.L.set_hold(ToolProps.grip(t))
	_bind_props()
	if _bow:
		hands.L.visible = false
		hands.L.set_hold(0.006)
		_lh.transform = Transform3D.IDENTITY


func _bind_props() -> void:
	for child in _rp.get_children():
		if not child.is_queued_for_deletion():
			if child is BowRig:
				_bow = child
				_arrow = _bow.arrow
			elif child is Focus:
				_focus = child


## Everything drawn here on the view model's layer, without shadows (props are made after the hands).
func _own_layer() -> void:
	for gi: Node in find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).layers = LAYER
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A warrior weapon in one first-person hand: the sword of primitives, the others as in ToolProps.
func _hand_weapon(side: Node3D, line: String, wood: StandardMaterial3D, metal: StandardMaterial3D) -> void:
	match line:
		"sword":
			Grey.box(side, Vector3(0.05, 0.75, 0.02), Vector3(0, 0.5, 0), metal)
			Grey.box(side, Vector3(0.22, 0.04, 0.05), Vector3(0, 0.12, 0), wood)
			Grey.cyl(side, 0.025, 0.025, 0.2, Vector3.ZERO, wood)
		"waraxe", "greatsword":
			var holder := Node3D.new()
			holder.rotation.y = PI * 0.5  # The edge to the side, as the sword's.
			side.add_child(holder)
			ToolProps.build(holder, line)


func _process(delta: float) -> void:
	var right_before := _right.transform
	var left_before := _left.transform
	_pose(delta)
	if not _bow and not _working():
		_relax(delta)
		# Bound abrupt pose changes (guard, interrupted attacks and reversal
		# of the shortest quaternion path) without damping authored swings.
		if _raise >= 1.0:
			_limit_step(_right, right_before, delta)
			_limit_step(_left, left_before, delta)
	# Keep both hands and the bow in one frame even when IK has to lower the shoulder.
	var pull := Vector3.ZERO
	for side: String in hands:
		var offset := (hands[side] as FPHand).pull()
		if _bow or _working():
			if offset.length_squared() > pull.length_squared():
				pull = offset
		else:
			(_right if side == "R" else _left).position += offset
	_right.position += pull
	_left.position += pull
	var edge := _lp if _swing_left else _rp
	if _tool == "weapon" and player.cls == "warrior" and Items.line_of(built_for[0]) == "sword" and not _swing_left:
		_trail.sample(delta, _swing > 0.26 and _swing < 0.56,
			to_local(edge.to_global(Vector3.UP * 0.32)), to_local(edge.to_global(Vector3.UP * 0.79)))
	# Roll about the sight axis only. Never change the ray used for hits.
	player.cam.rotation.z = lerpf(player.cam.rotation.z, _roll, 1.0 - exp(-32.0 * delta))


func _limit_step(arm: Node3D, old: Transform3D, delta: float) -> void:
	var q := old.basis.get_rotation_quaternion()
	var arc := q.angle_to(arm.quaternion)
	if arc > delta * 24.0:
		arm.quaternion = q.slerp(arm.quaternion, delta * 24.0 / arc)
	arm.position = old.origin.move_toward(arm.position, 6.8 * delta)


# Cancel camera pitch at rest so looking down reveals the hands at hip level.
func _carry_frame() -> Basis:
	return Basis(Vector3.RIGHT, maxf(0.0, -player.pitch))


func _hip(side: float) -> Vector3:
	var hip := _carry_frame() * Vector3(side * 0.30, -0.71, -0.28)
	# Keep long silhouettes outside even the widest field of view.
	hip.y -= (0.32 + maxf(0.0, player.cam.fov - 80.0) * 0.014) * (1.0 - smoothstep(0.1, 0.62, -player.pitch))
	return hip


func _relax(delta: float) -> void:
	if _swing < 1.0 or player.blocking:
		_active_time = READY_AFTER_SHOT
	else:
		_active_time = maxf(0.0, _active_time - delta)
	var active := _active_time > 0.0
	var rise := 0.105 if _focus else 0.155
	_raised = move_toward(_raised, float(active), delta / (rise if active else 0.42))
	if _raised >= 1.0:
		return
	var down := 1.0 - smoothstep(0.0, 1.0, _raised)
	for arm: Node3D in [_right, _left]:
		var side := 1.0 if arm == _right else -1.0
		var wrist := _rh if arm == _right else _lh
		var shield := arm == _left and _tool == "weapon" and Items.line_of(built_for[1]) == "shield"
		var angle := Vector3(-0.15, 1.1, 0) if shield else Vector3(-1.83, -0.34 * side, 0.10 * side)
		var step := side * _stride
		angle.x += step * 0.10
		var rest := _carry_frame() * Basis.from_euler(angle) * wrist.basis.inverse()
		arm.quaternion = arm.quaternion.slerp(rest.get_rotation_quaternion(), down)
		var pendulum := _carry_frame() * Vector3(0, step * step * 0.013, step * 0.059)
		arm.position = arm.position.lerp(_hip(side) - arm.basis * wrist.position + _drift + pendulum, down)


func _motion(delta: float) -> Vector3:
	var now := Vector2(player.yaw, player.pitch)
	var turn := Vector2(angle_difference(_look.x, now.x), now.y - _look.y)
	_look = now
	var mass := 10.0 if player.cls == "warrior" else (14.0 if _bow else 8.5)
	_lag = (_lag * exp(-mass * delta) + turn).limit_length(0.26)
	var velocity := player.global_basis.inverse() * player.velocity
	var speed := Vector2(velocity.x, velocity.z).length()
	_bob += delta * speed * 1.7
	_breath += delta * 2.25
	_stride = lerpf(_stride, sin(_bob) * minf(speed / 5.5, 1.0), 1.0 - exp(-12.0 * delta))
	var gait := Vector3(sin(_bob), -absf(cos(_bob)), 0.25 * sin(2 * _bob)) * minf(speed * 0.0036, 0.019)
	var dip := Vector3(-velocity.x, -velocity.y, -velocity.z).limit_length(7.0) * 0.004
	_drift = _drift.lerp(dip + gait, 1.0 - exp(-mass * delta))
	# The torso follows the gaze only partially, including at the limits of pitch.
	for h: FPHand in hands.values():
		var side := 1.0 if h.side == "R" else -1.0
		h.shoulder = Basis(Vector3.RIGHT, -player.pitch * 0.22) * Vector3(side * SHOULDER.x, SHOULDER.y, SHOULDER.z) + 0.42 * _drift
	var motion := _drift + Vector3(_lag.x, -_lag.y, 0) * 0.13
	motion.y += sin(_breath) * 0.004
	return motion * (1.0 - _tension * 0.75)


func _pose(delta: float) -> void:
	_chain -= delta
	_roll = 0.0
	_impact = move_toward(_impact, 0.0, delta * 9.0)
	_guard = move_toward(_guard, float(player.blocking), delta * (9.0 if player.blocking else 5.5))
	guard_recoil = move_toward(guard_recoil, 0.0, delta * 5.5)
	if _pending != "":
		_lower += delta / 0.085
		if _lower >= 1.0:
			show_tool(_pending)
	var advance := maxf(0.0, delta - _freeze)
	_freeze = maxf(0.0, _freeze - delta)
	_swing = minf(1.0, _swing + advance / _cut_duration)
	_raise = minf(1.0, _raise + delta / 0.165)
	var stow := 1.0 - smoothstep(0.0, 1.0, _raise) + smoothstep(0, 1, _lower)
	var sway := _motion(delta)
	position = Vector3(0, -0.15, 0.016) * stow
	rotation = Vector3(-0.35 * stow, -_lag.x * 0.095, _lag.x * 0.085 - 0.16 * stow)
	if _working():
		_work_ready = maxf(0.0, _work_ready - delta) if _swing >= 1.0 else 1.1
		_work_pose(sway)
		return
	var s := sin(_swing * PI)  # out and back
	var r := 0.0 if _swing_left else s
	_right.position = Vector3(0.36, -0.36, -0.62) + sway + Vector3(-0.22, 0.12, -0.15) * r
	_right.rotation = Vector3(-0.35 - r * 1.35, -0.15, -0.12 + r * 0.5)
	_left.position = Vector3(-0.4, -0.4, -0.65) + sway
	_left.rotation = Vector3(0, 0.25, 0)
	if _tool == "fists":
		_right.position = Vector3(0.36, -0.36, -0.62) + sway + Vector3(-0.24, 0.14, -0.3) * s
		_right.rotation = Vector3(0.25 - s * 0.2, 0.25, 0)
		_left.rotation = Vector3(0.25, -0.25, 0)
		return
	if player.cls == "warrior":
		_left.position += Vector3(-0.14, -0.1, 0)
	if _tool != "weapon":
		return
	match player.cls:
		"warrior":
			var off := Items.line_of(built_for[1])
			var two := Items.line_of(player.inv.main()) == "greatsword"
			if off == "waraxe" and _swing_left:
				# The left axe swings mirrored.
				_left.position += Vector3(0.22, 0.12, -0.15) * s
				_left.rotation = Vector3(-0.35 - s * 1.35, 0.15, 0.12 - s * 0.5)
			elif off == "waraxe":
				_left.rotation = Vector3(-0.35, 0.15, 0.12)
			if two:
				# Both hands on the long grip: the left one follows the right.
				_right.position += Vector3(-0.08, -0.04, 0)
			if _swing < 1.0:
				_cut(_left if _swing_left else _right, -1.0 if _swing_left else 1.0, sway)
			if off == "shield":
				var brace := smoothstep(0.0, 1.0, _guard)
				var kick := guard_recoil * guard_recoil
				_left.position = _left.position.lerp(Vector3(-0.235, -0.225, -0.565) + sway * 0.4, brace)
				_left.position += Vector3(-0.05, -0.024, 0.092) * kick + Vector3.LEFT * s * 0.06
				_left.rotation = Vector3(-0.13 * brace - 0.20 * kick, 0.31 - 0.23 * brace, 0.13 * brace + 0.19 * kick)
				_right.position += Vector3(0.047, -0.052, 0.078) * brace
				_roll += kick * 0.009
			elif _guard > 0.0:
				_right.position = _right.position.lerp(Vector3(0.19, -0.23, -0.57) + sway, _guard)
				_right.rotation = _right.rotation.lerp(Vector3(-0.46, 0.0, 0.91 + guard_recoil * 0.18), _guard)
		"archer":
			if _bow:
				_archer(delta, sway)
		"mage":
			_mage(delta, sway)


func _working() -> bool:
	return _tool in ["axe", "pick"]


func work_impact(id: String) -> void:
	if _tool != id or not _working() or _swing >= 1.0:
		return
	_struck = true
	_freeze = 0.032 if id == "axe" else 0.025


func _work_pose(sway: Vector3) -> void:
	var pick := _tool == "pick"
	var t := _swing * WORK_TIME
	# Lead with the arms. The head trails them at reversal and catches
	# up just before contact, with no change to the gameplay clock.
	var apex := 0.115 if pick else 0.105
	var wind := smoothstep(0.0, apex, t)
	var drive := clampf((t - apex) / (WORK_CONTACT - apex), 0.0, 1.0)
	var hands_in := smoothstep(0.0, 1.0, drive)
	var edge_in := drive * drive * (1.55 - 0.55 * drive)
	var release := smoothstep(0.285 if pick else 0.32, WORK_TIME, t)
	var load_up := wind * (1.0 - hands_in)
	var bite := hands_in * (1.0 - release)
	var arc := 4.0 * hands_in * (1.0 - hands_in)
	var age := maxf(0.0, t - WORK_CONTACT)
	var spring := sin(age * 27.0) * exp(-age * 13.0) * bite
	var buzz := sin(age * (108.0 if pick else 78.0)) * exp(-age * 25.0) if _struck else 0.0
	var relax := 1.0 - smoothstep(0.0, 0.48, _work_ready)
	# On the first stroke, lift from the carried position with the wind-up.
	if t < 0.18:
		relax = _carry_start * (1.0 - smoothstep(0.09, 0.18, t))
	var idle := Vector3(0.085, -0.254, -0.57)
	idle += Vector3(0.025, -0.33, 0.04) * relax * (1.0 - smoothstep(0.08, 0.85, -player.pitch))
	var ready := Vector3(0.11, 0.188, -0.39) if pick else Vector3(0.343, -0.015, -0.355)
	var rest := Vector3(-0.49, 0.30, -1.14 - 0.18 * relax)
	var top := Vector3(0.255, 0.17, -0.48) if pick else Vector3(0.17, -1.19, -1.19)
	var end := Vector3(-0.70, 0.74, -0.80) if pick else Vector3(-0.44, 1.12, -1.025)
	# Solve backwards from the working edge to put the strike on the sight line.
	var tip := Vector3(0, 0.455, -0.288) if pick else Vector3(0, 0.49, -0.226)
	var contact := Vector3(0, 0, -1.045) - Basis.from_euler(end) * (tip * _right.scale.x)
	var grip := idle + (ready - idle) * load_up + (contact - idle) * bite
	var head_up := smoothstep(0.012, apex + 0.014, t) * (1.0 - edge_in)
	var head_down := edge_in * (1.0 - smoothstep(0.335 if pick else 0.365, WORK_TIME, t))
	var angle := rest + (top - rest) * head_up + (end - rest) * head_down
	grip += (Vector3(-0.038, 0.024, -0.092) if pick else Vector3(0.055, 0.025, -0.105)) * arc
	# Pry the axe free sideways. Let the pick sink and lift it out vertically.
	var extract := sin(PI * release)
	grip += (Vector3(0.015, 0.072, 0.055) if pick else Vector3(-0.083, -0.042, 0.088)) * extract
	angle.z += (0.075 if pick else -0.19) * extract
	if _struck:
		grip.z += spring * 0.056
		angle.x += spring * 0.14 + buzz * 0.034
		angle.z += buzz * 0.023
	else:
		angle.x -= 0.28 * smoothstep(WORK_CONTACT, 0.32, t) * bite
		grip.y -= 0.075 * smoothstep(WORK_CONTACT, 0.32, t) * bite
	_roll = 0.009 * load_up - (0.017 if _struck else 0.004) * bite + 0.009 * spring
	_right.rotation = angle
	_right.position = grip + sway * (1.0 - bite)
	_left.transform = _right.transform.translated_local(Vector3.DOWN * 0.26)
	if not hands.is_empty():
		# Counter-rotate the palms as the head cuts across the body.
		hands.R.rotation.y = 0.50 - angle.y * 0.72
		hands.L.rotation.y = -0.69 - angle.y * 0.57


func _archer(delta: float, sway: Vector3) -> void:
	var t := _swing
	var shot := _release > 0.0 and t < 1.0
	var recoil := _release * (1.0 - smoothstep(0.0, 0.84, t))
	var snap := _release * sin(t * 15.0) * exp(-t * 6.0)
	var reload := 1.0 - smoothstep(0.51, 1.0, t)
	var shove := sin(t * PI) if not shot else 0.0
	_tension = move_toward(_tension, player.act.charge, delta * (14.0 if shot else 5.0))
	var draw := _tension if not shot else _release * (1.0 - smoothstep(0.0, 0.13, t)) - snap * 0.055
	var c := maxf(_tension, recoil)
	var lift := 1.0 - pow(1.0 - c, 2.4)
	var ammo := player.act.arrows() > 0
	var zoom := 1.0 - clampf(player.cam.fov / Settings.fov, 0.62, 1.0)
	_ready_time = maxf(0.0, _ready_time - delta)
	var aiming := zoom > 0.015 or player.act.charge > 0.0
	var ready := ammo and (aiming or _ready_time > 0.0)
	# Finish bringing the arrow up before the earliest legal release (0.18 s).
	_present = move_toward(_present, float(ready), delta / (0.15 if ready else 0.36))
	var up := smoothstep(0.0, 1.0, _present)
	var carry := _hip(1.0)
	var guard := Vector3(0.120, -0.214, -0.714).lerp(Vector3(0.078, -0.133, -0.80), lift)
	_right.position = carry.lerp(guard, up) + sway
	_right.position += Vector3(0.0, -0.028 * snap + zoom * 0.053 * lift, 0.065 * snap - 0.14 * shove)
	var angle := Vector3(-0.02 - 0.11 * snap, -0.134 - 0.05 * lift, 0.16 - 0.09 * lift)
	var relaxed := _carry_frame() * Basis.from_euler(Vector3(-1.69, -0.13, 0.18)) * Basis(Vector3.UP, -1.02)
	_right.quaternion = relaxed.get_rotation_quaternion().slerp(Quaternion.from_euler(angle), up)
	var loaded := ammo and _present > 0.0 and (not shot or t >= 0.54)
	var feed := Vector3(-0.135, -0.16, 0.07) * reload if shot else Vector3.ZERO
	# Carry the arrow in with the left hand, clear of the lower limb.
	feed += _right.basis.inverse() * Vector3(-0.48, -1.02, 0.20) * (1.0 - smoothstep(0.08, 1.0, _present))
	# A little preload separates the two wrists while waiting for the next shot.
	if loaded:
		draw += 0.23 * (1.0 - draw) * up * (1.0 - reload)
	var seated := smoothstep(0.72, 1.0, _present) * (1.0 - reload if shot else 1.0)
	_bow.pose(draw * seated if loaded else draw, loaded, delta, Vector3.ZERO, feed, seated)
	var finger := _bow.finger_point()
	if shot:
		var loose := BowRig.REST + Vector3(-0.072, -0.064, BowRig.BRACE + BowRig.DRAW * _release)
		loose.x = lerpf(BowRig.REST.x, loose.x, smoothstep(0.0, 0.24, t))
		finger = finger.lerp(loose, 1.0 - smoothstep(0.16, 0.54, t))
	_left.position = to_local(_rp.to_global(finger + feed))
	var direction := (_bow.nock - _bow.lower).normalized()
	_left.basis = _right.basis * Basis(Quaternion(Vector3.UP, direction)) * Basis(Vector3.UP, 0.5 - c * 0.27)
	if hands.has("L"):
		hands.L.visible = loaded or shot
		var grip := HandGrip.RELAX if shot and t < 0.49 else 0.006
		if hands.L.radius != grip:
			hands.L.set_hold(grip)


func _mage(delta: float, sway: Vector3) -> void:
	var t := _swing
	var thrust := smoothstep(0.0, 0.24, t) * (1.0 - smoothstep(0.30, 0.93, t))
	var flick := sin(t * TAU) * (1.0 - t)
	var force := 1.24 if _fire else 1.0
	_right.position = Vector3(0.424, -0.40, -0.73) + sway
	_right.position += Vector3(-0.082, 0.03, -0.176) * thrust * force
	var arc := sin(PI * t) * (0.155 if _fire else -0.055)
	_right.position.x += arc * 0.46
	_right.rotation = Vector3(-0.87 - 0.52 * thrust * force, -0.16 + 0.19 * flick + arc, -0.31 - 0.22 * flick + arc)
	if _focus:
		_focus.pulse(delta, t, _fire)
