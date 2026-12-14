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
var _arrow: Node3D
const CONTACT := 0.39
var guard_recoil := 0.0
var _guard := 0.0
var _cut_duration := 0.38
var _freeze := 0.0
var _reverse := false
var _chain := 0.0
var _swing := 1.0  ## 0..1 progress, 1 = idle
var _swing_left := false  ## Two weapons: this swing is the left hand's.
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
const ELBOW_OUT := Vector3(1.0, -1.2, 0.4)
const ARROW_ON_FIST := 0.075  ## With model hands the arrow lies this high on the bow, over the fist and the wrist (m).


func _ready() -> void:
	scale = Vector3.ONE * SHRINK
	var lamp := OmniLight3D.new()  # As the camera's lamp (energy 0.5, range 9 m) at SHRINK distances: falloff is 1/d.
	lamp.light_color = Color("ffd9a8")
	lamp.light_energy = 0.5 * SHRINK
	lamp.omni_range = 9.0
	lamp.light_cull_mask = LAYER
	add_child(lamp)
	add_child(_right)
	add_child(_left)
	_right.scale = Vector3.ONE * 0.8
	_left.scale = Vector3.ONE * 0.8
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


func held() -> String:
	return _tool


func swing(left := false) -> void:
	_cut_duration = 0.38
	_freeze = 0.0
	_swing = 0.0
	_swing_left = left


func begin_cut(duration: float) -> void:
	_cut_duration = duration
	_reverse = _chain > 0.0 and not _reverse
	_chain = duration + 0.32


func impact() -> void:
	if _tool == "weapon" and _swing < 0.64:
		_freeze = 0.05


## Draw back, accelerate through the reticle, follow through and settle.
func _cut(hand: Node3D, side: float, sway: Vector3) -> void:
	var t := _swing
	var load_up := smoothstep(0.0, CONTACT - 0.13, t)
	var slash := smoothstep(CONTACT - 0.13, CONTACT + 0.13, t)
	var recover := smoothstep(0.57, 1.0, t)
	var cross := (1.0 - 2.0 * slash) * (-1.0 if _reverse else 1.0)
	var extend := sin(PI * slash)
	var weight := load_up * (1.0 - recover)
	var rest := Vector3(0.36 * side, -0.36, -0.62) + sway
	var pos := Vector3(side * (0.18 + cross * 0.31), -0.14 - slash * 0.20, -0.48 - 0.37 * extend - 0.17 * slash)
	var rot := Vector3(0.28 - 1.65 * slash - 0.48 * extend, -0.15 * side - side * cross * 0.65, -side * cross * 0.86)
	hand.position = rest.lerp(pos, weight)
	hand.rotation = Vector3(-0.35, -0.15 * side, -0.12 * side).lerp(rot, weight)


func show_tool(t: String) -> void:
	_swing = 1.0
	_chain = 0.0
	if t == "weapon" and player.act.unarmed():
		t = "fists"
	_tool = t
	if _hands_cls != player.cls:
		_make_hands()
	built_for = [player.inv.main(), player.inv.off()]
	_raise = 0.0
	_own_layer.call_deferred()
	for side: Node3D in [_rp, _lp]:
		for c in side.get_children():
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
					for i in 7:
						var a := (i - 3) * 0.3
						var seg := Grey.box(_lp, Vector3(0.024, 0.19, 0.03), Vector3(0, sin(a) * 0.62, -cos(a) * 0.3 + 0.3), wood)
						seg.rotation.x = a
					_arrow = _make_arrow(_lp)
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
			if want[0] in ToolProps.LEFT_HAND:  # The bow in the left hand, an arrow laid on it.
				want = ["", want[0]]
		_:
			want = [t, ""]
	for i in 2:
		var holder: Node3D = _rp if i == 0 else _lp
		var h: FPHand = hands["R" if i == 0 else "L"]
		ToolProps.build(holder, want[i])
		# A blade turns on its own handle so its flat faces the camera, as the primitive weapons did (the grip stays).
		holder.rotation.y = PI / 2.0 if want[i] in ["sword", "waraxe", "greatsword"] else 0.0
		# The forearm is square to the handle: a handle leaning back over the wrist and in towards the middle brings the
		# arm in from the bottom corner instead of pointing at the camera. A shield is held flat towards the enemy.
		var mirror := 1.0 if i == 0 else -1.0
		var hand_node: Node3D = _rh if i == 0 else _lh
		var flat: bool = want[i] in ["shield", "bow"]
		hand_node.rotation = Vector3.ZERO if flat else Vector3(HAND_TILT.x, HAND_TILT.y * mirror, HAND_TILT.z * mirror)
		hand_node.position = Vector3.ZERO if flat else Vector3(0, HAND_LIFT, 0)
		h.visible = t == "fists" or want[i] != ""
		h.set_hold(HandGrip.FIST if want[i] == "" else ToolProps.grip(want[i]))
	if want[1] == "bow":
		_arrow = _make_arrow(_lp)


## Everything drawn here on the view model's layer, without shadows (props are made after the hands).
func _own_layer() -> void:
	for gi: Node in find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).layers = LAYER
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## An arrow along -Z (its head forward), laid on the bow above the fist.
func _make_arrow(parent: Node3D) -> Node3D:
	var a := Node3D.new()
	parent.add_child(a)
	Grey.box(a, Vector3(0.015, 0.015, 0.75), Vector3(0, 0, 0), Grey.flat(Color("d8ccb0")))
	Grey.box(a, Vector3(0.04, 0.04, 0.06), Vector3(0, 0, -0.38), Grey.flat(Color("aab0b6")))
	return a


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
	_pose(delta)
	# A hand too high in a swing for its arm to start off the screen comes down just enough (FPHand.pull).
	for s: String in hands:
		(_right if s == "R" else _left).position += (hands[s] as FPHand).pull()


func _pose(delta: float) -> void:
	_chain -= delta
	_guard = move_toward(_guard, float(player.blocking), delta * 12.0)
	guard_recoil = move_toward(guard_recoil, 0.0, delta * 5.5)
	var advance := maxf(0.0, delta - _freeze)
	_freeze = maxf(0.0, _freeze - delta)
	_swing = minf(1.0, _swing + advance / _cut_duration)
	_raise = minf(1.0, _raise + delta / 0.22)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_bob += delta * speed * 1.7
	var sway := Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.014, 0) * clampf(speed / 4.0, 0.0, 1.0)
	var s := sin(_swing * PI)  # out and back
	var r := 0.0 if _swing_left else s
	_right.position = Vector3(0.36, -0.36 - (1.0 - _raise) * 0.4, -0.62) + sway + Vector3(-0.22, 0.12, -0.15) * r
	_right.rotation = Vector3(-0.35 - r * 1.35, -0.15, -0.12 + r * 0.5)
	_left.position = Vector3(-0.4, -0.4 - (1.0 - _raise) * 0.4, -0.65) + sway
	_left.rotation = Vector3(0, 0.25, 0)
	if _tool == "fists":
		_right.position = Vector3(0.36, -0.36 - (1.0 - _raise) * 0.4, -0.62) + sway + Vector3(-0.24, 0.14, -0.3) * s
		_right.rotation = Vector3(0.25 - s * 0.2, 0.25, 0)
		_left.rotation = Vector3(0.25, -0.25, 0)
		return
	if player.cls == "warrior":
		_left.position += Vector3(-0.14, -0.1, 0)
	if _tool != "weapon":
		return
	match player.cls:
		"warrior":
			var off := Items.line_of(player.inv.off())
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
				_left.position = _left.position.lerp(Vector3(-0.1, -0.17, -0.5), _guard)
				_left.position.z += guard_recoil * 0.1
				_left.rotation = Vector3(-0.22 * guard_recoil, 0.25 * (1.0 - _guard), 0.08 * _guard + 0.18 * guard_recoil)
			elif player.blocking:
				# Parry: the blade across the body.
				_right.position = Vector3(0.12, -0.2, -0.55)
				_right.rotation = Vector3(0.0, 0.0, 1.35)
		"archer":
			var c := player.act.charge
			_left.position = Vector3(-0.22, -0.22 - (1.0 - _raise) * 0.4, -0.7).lerp(Vector3(-0.08, -0.14, -0.62), c) + sway
			_left.rotation = Vector3(0, 0.0, -0.25 + c * 0.15)
			if _arrow:
				_arrow.visible = _swing > 0.8
				# Over the model's fist (it holds the bow's grip), beside the bow without one.
				var on_fist := not hands.is_empty()
				_arrow.position = Vector3(0.035 if on_fist else 0.02, ARROW_ON_FIST if on_fist else 0.0, 0.02 + c * 0.28)
		"mage":
			_right.rotation = Vector3(-0.3 - s * 0.7, -0.1, -0.1)
