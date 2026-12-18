class_name ClassBody
extends Node3D
## A class seen from outside: by the other players in the world and on the start screen.
## A class listed in MODELS gets its animated model; the others keep a greybox until they have one, with the same calls.
## A model needs the animations idle (standing at ease, in the game), ready (the fighting stance the start screen keeps
## after its show), walk, run, attack, block, down and show (start screen), the hand poses for
## HandGrip and the grip frames grip_L / grip_R on its hands (see tools/art/stylized_warrior.py). It holds nothing of
## its own: weapons, the shield and tools are props (ToolProps) put into a hand's grip, and the fingers close round
## them. Its colours come from the skin (Skins). Models face +Z, the body turns them to -Z.

const MODELS := {
	"warrior": "res://models/warrior/warrior.glb",
	"archer": "res://models/archer/archer.glb",
	"mage": "res://models/mage/mage.glb",
}
## The script that builds each model, so it can be made again (Blender, see its header).
const SOURCES := {
	"warrior": "res://tools/art/stylized_warrior.py",
	"archer": "res://tools/art/stylized_archer.py",
	"mage": "res://tools/art/stylized_mage.py",
}
## Speed of the feet in each moving animation, so that they do not slide (m/s, measured when the model was made).
const PACE := {"walk": 1.16, "run": 4.21}
const LOOPS: Array[String] = ["idle", "ready", "walk", "run", "block"]
const BLEND := 0.2

var cls := ""
var model: Node3D  ## null for a greybox
var anim: AnimationPlayer
var hands: HandGrip  ## The model's fingers; null for a greybox.
var guard: PropGuard  ## Turns the wrists so what the hands hold stays out of the body; null for a greybox.
var state := ""  ## Animation running now (or greybox pose).
var stance := "idle"  ## Loop while standing still: idle in the game, ready (fighting stance) on the start screen.
var _gear: Array[Node3D] = []  ## Greybox weapons, hidden while the hands are empty.
var _offhand: Array[Node3D] = []  ## Greybox: part of _gear that stays when a tool is in the hand (the shield).
var _blades: Array[Node3D] = []  ## Greybox: what a tool replaces in the weapon hand.
var _grip: Node3D  ## Right hand: where a prop goes, handle along +Y, head to -Z (see ToolProps).
var _left_grip: Node3D  ## The same in the left hand (a greybox makes it when first needed).
var _in_grip := ""  ## What ToolProps built in _grip.
const Avatar := preload("res://scripts/player/avatar.gd")
var profile: Array = Avatar.current
var outfit := {}
var held := "weapon"  ## weapon, axe, pick or hammer.
## Weapon lines in the hands (Items.LINES), "" for an empty hand.
var main_line := ""
var off_line := ""
var skin := "default"  ## Skins id.
var _arm: Node3D  ## Greybox: the arm that swings.
var _busy := 0.0  ## Seconds left of a one-off animation (attack, show).
var _armed := true
var _blocking := false
const BowRig = preload("res://scripts/player/bow_rig.gd")
const Focus = preload("res://scripts/player/staff_focus.gd")
const Trail = preload("res://scripts/world/combat_trail.gd")
var draw_target := 0.0
var _draw := 0.0
var _loose := 0.0
var _release_yaw := 0.0
var _bow: BowRig
var _focus: Focus
var _cast := 1.0
var _fire := false
var _trail: Trail
var _duration := 0.0


static func make(c: String) -> ClassBody:
	var b := ClassBody.new()
	b.cls = c
	b.name = "Body"
	# What the class holds on the start screen and on the test range mannequin: its first weapon (and a shield).
	b.main_line = Items.weapon_line(c)
	b.off_line = "shield" if "shield" in Items.hands_of(c).off else ""
	b._build()
	return b


static func has_model(c: String) -> bool:
	return MODELS.has(c) and ResourceLoader.exists(MODELS[c])


func _build() -> void:
	if has_model(cls):
		_build_model()
	else:
		_build_grey()
	_show_gear()
	play_state(false, false, false)


func _build_model() -> void:
	var scene: PackedScene = load(MODELS[cls])
	model = scene.instantiate()
	model.rotation.y = PI
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false)
	for n: String in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	hands = HandGrip.attach(model)
	guard = PropGuard.attach(model, MODELS[cls])
	if cls == "archer" and guard:
		(guard.get_parent() as Skeleton3D).skeleton_updated.connect(_align_arrow)
	_grip = _grip_in(model, "R")
	_left_grip = _grip_in(model, "L")
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	anim.animation_finished.connect(func(_n: StringName) -> void: _busy = 0.0)
	Avatar.attach(model)
	apply_skin(skin)


## A node for props under the model's grip frame of one hand (null when the model has none).
static func _grip_in(m: Node, side: String) -> Node3D:
	var frame := m.find_child("grip_" + side, true, false) as Node3D
	if frame == null:
		return null
	var g := Node3D.new()
	g.name = "Grip" if side == "R" else "LeftGrip"
	frame.add_child(g)
	return g


## Puts `prop` into a grip (emptying it first), its handle's centre the handle's radius towards the palm.
static func fill(g: Node3D, prop: String, side: String, green := false) -> void:
	for c in g.get_children():
		c.hide()
		c.queue_free()
	g.set_meta("prop", prop)
	if prop != "":
		ToolProps.build(g, prop, green)
		g.position = Vector3(HandGrip.palm_side(side) * ToolProps.grip(prop), 0, 0)


## New colours (and hidden slots) for the model.
func apply_skin(id: String) -> void:
	skin = id
	if model:
		Skins.paint(model, cls, id)
		preload("res://scripts/player/outfit.gd").apply(model, cls, outfit, profile[0] == 1)
		Avatar.dress(model, profile, outfit)


func dress(look: Dictionary) -> void:
	outfit = look
	if model:
		for mi: MeshInstance3D in Skins.parts(model):
			if not mi.has_meta("undressed"):
				mi.set_meta("undressed", mi.mesh)
			mi.mesh = mi.get_meta("undressed")
		apply_skin(skin)
		_show_model_gear()


func _build_grey() -> void:
	var c: Color = Classes.DB[cls].color
	Grey.capsule(self, 0.34, 1.5, Vector3(0, 0.75, 0), Grey.flat(c.darkened(0.25)))
	Grey.ball(self, 0.24, Vector3(0, 1.62, 0), Grey.flat(Color("c9a98a")))
	Grey.box(self, Vector3(0.5, 0.75, 0.06), Vector3(0, 0.95, -0.33), Grey.flat(c))
	_arm = Node3D.new()
	_arm.position = Vector3(0.42, 1.2, -0.1)
	add_child(_arm)
	match cls:
		"warrior":
			_gear.append(Grey.box(_arm, Vector3(0.07, 0.9, 0.04), Vector3(0, 0.35, -0.25), Grey.flat(Color("aab0b6"))))
			_gear.append(Grey.box(self, Vector3(0.08, 0.7, 0.55), Vector3(-0.45, 1.0, -0.2), Grey.flat(c.darkened(0.4))))
			_offhand.append(_gear[-1])
		"archer":
			_gear.append(Grey.box(_arm, Vector3(0.05, 1.3, 0.05), Vector3(0, 0.0, -0.3), Grey.flat(Color("6e5a42"))))
		"mage":
			_gear.append(Grey.cyl(_arm, 0.04, 0.04, 1.7, Vector3(0, 0.1, -0.25), Grey.flat(Color("6e5a42"))))
			_gear.append(Grey.ball(_arm, 0.13, Vector3(0, 1.0, -0.25), Grey.flat(c, 2.0)))
			Grey.cyl(self, 0.0, 0.42, 0.6, Vector3(0, 2.0, 0), Grey.flat(c.darkened(0.3)))
	for g in _gear:
		if g not in _offhand:
			_blades.append(g)
	_grip = Node3D.new()
	_grip.name = "Grip"
	_grip.position = Vector3(0, 0.1, -0.25)
	_arm.add_child(_grip)


func _process(delta: float) -> void:
	_busy = maxf(0.0, _busy - delta)
	if guard:
		guard.equip = move_toward(guard.equip, 0.0, delta * 5.0)
		guard.recoil = move_toward(guard.recoil, 0.0, delta * 5.5)
	if _bow:
		_draw_bow(delta)
	if _focus:
		_cast = minf(1.0, _cast + delta / (0.62 if _fire else 0.47))
		_focus.pulse(delta, _cast, _fire)
	if _trail:
		var t := 1.0 - _busy / maxf(_duration, 0.001)
		# The baked sword reaches maximum extension at 30% of its clip.
		if state == "attack" and _duration > 0 and t < 1.0 and main_line == "sword" and held == "weapon":
			var rate := 0.30 / ViewModel.CONTACT if t < ViewModel.CONTACT else 0.70 / (1.0 - ViewModel.CONTACT)
			anim.speed_scale = anim.get_animation("attack").length * rate / _duration
		_trail.sample(delta, state == "attack" and t > 0.25 and t < 0.55 and main_line == "sword" and held == "weapon",
			to_local(_grip.to_global(Vector3.UP * 0.32)), to_local(_grip.to_global(Vector3.UP * 0.79)))


func time_attack(duration: float) -> void:
	if not anim or state != "attack":
		return
	_duration = duration
	_busy = duration
	anim.speed_scale = anim.get_animation("attack").length / duration


func projectile(kind: String) -> void:
	if state == "down" or held != "weapon":
		return
	if _bow and kind in ["arrow", "piercer"]:
		draw_target = 0.0
		_release_yaw = _bow.rotation.y
		_loose = 0.25
		_busy = _loose
		_draw = 0.0
		_bow.flash = 0.0
		hands.set_hold("R", HandGrip.RELAX)
	elif _focus and kind in ["bolt", "fireball"]:
		_cast = 0.0
		_fire = kind == "fireball"
		attack()
		time_attack(0.62 if _fire else 0.47)


func _draw_bow(delta: float) -> void:
	# The authored 32-frame clip nocks at 5, anchors at 12 and releases at 15.
	# Hold that frame for as long as the owner holds the input.
	if state == "down":
		if _draw > 0.0 or _loose > 0.0:
			_bow.rotation.y = 1.15
			_bow.pose(0.0, false, 0.0)
			hands.set_hold("R", HandGrip.RELAX)
		draw_target = 0.0
		_loose = 0.0
		_draw = 0.0
	var old := _draw
	if _loose > 0.0:
		_loose = maxf(0.0, _loose - delta)
		var u := 1.0 - _loose / 0.25
		_seek_draw(15.0 + 17.0 * u)
		_bow.pose(0.06 * exp(-u * 6.0) * sin(18.0 * u), false, delta)
		_bow.rotation.y = lerp_angle(_release_yaw, 1.15, smoothstep(0.12, 0.7, u))
		return
	_draw = move_toward(_draw, draw_target, delta * (1.8 if draw_target > 0 else 6.0))
	if _draw == 0.0:
		if old > 0.0:
			_bow.rotation.y = 1.15
			_bow.pose(0.0, false, delta)
			hands.set_hold("R", HandGrip.RELAX)
		return
	if old < 1 and _draw >= 1:
		_bow.flash = 0.14
	_busy = 0.08
	_seek_draw(5.0 * smoothstep(0.0, 0.18, _draw) + 7.0 * smoothstep(0.18, 1.0, _draw))
	hands.set_hold("R", 0.006)
	_bow.flash = maxf(0.0, _bow.flash - delta)


## Resolve the nock after the final wrist corrections and bone attachments for this frame.
func _align_arrow() -> void:
	if not _bow or _draw <= 0.0:
		return
	var anchor := _left_grip.to_local(_grip.global_position)
	var loaded := _draw >= 0.16
	_bow.rotation.y = lerp_angle(1.15, atan2(anchor.x, anchor.z), smoothstep(0.0, 0.18, _draw))
	var point := _bow.to_local(_grip.global_position)
	point.y += 0.024
	_bow.pose(_draw, loaded, 0.0, point if loaded else Vector3.ZERO)


func _seek_draw(frame: float) -> void:
	if state != "draw":
		state = "draw"
		anim.play("attack", 0.0)
		anim.speed_scale = 0.0
	anim.seek(anim.get_animation("attack").length * frame / 32.0, true)


## Weapons shown or put away.
func set_armed(on: bool) -> void:
	_armed = on
	_show_gear()


## What the weapon hand holds: the weapons ("weapon") or a tool (axe, pick, hammer). With a tool the weapon is
## put away and the shield (or a second weapon) stays in the left hand.
func hold(t: String) -> void:
	if t == held:
		return
	if _bow and state == "draw":
		_busy = 0.0
	held = t
	_show_gear()
	if guard:
		guard.equip = 1.0
		guard.equip_side = "L" if _bow else "R"


## The weapons in both hands, "" for an empty hand.
func set_hands(main: String, off: String) -> void:
	main_line = main
	off_line = off
	_show_gear()


## What each hand shows now: [right, left], "" for an empty or hidden hand. A greybox's own weapon counts as its
## weapon line (the warrior's sword), its shield as "shield".
func in_hands() -> Array[String]:
	var out: Array[String] = ["", ""]
	if _grip and _grip.visible:
		out[0] = _grip.get_meta("prop", _in_grip)
	elif model == null and _blades.any(func(b: Node3D) -> bool: return b.visible):
		out[0] = Items.weapon_line(cls)
	if _left_grip and _left_grip.visible:
		out[1] = _left_grip.get_meta("prop", _left_grip.get_meta("line", ""))
	elif model == null and _offhand.any(func(b: Node3D) -> bool: return b.visible):
		out[1] = "shield"
	return out


## Prop wanted in each hand now: [right, left]. A bow is held in the left hand.
func props() -> Array[String]:
	var tool := held != "weapon"
	var right := held if tool else (main_line if _armed else "")
	var left := off_line if _armed else ""
	if not tool and right in ToolProps.LEFT_HAND:
		left = right
		right = ""
	return [right, left]


func _show_gear() -> void:
	if model:
		_show_model_gear()
		return
	var tool := held != "weapon"
	var own := Items.weapon_line(cls)
	var own_out := not tool and main_line == own
	for g in _gear:
		var shown := own_out if g in _blades else (off_line == "shield" if g in _offhand else main_line == own)
		g.visible = _armed and shown
	for b in _blades:
		if b not in _gear:
			b.visible = own_out
	# The right-hand grip: a tool, or a weapon that is not the greybox's own.
	var want := held if tool else (main_line if main_line not in ["", own] else "")
	if _grip:
		if want != _in_grip:
			_in_grip = want
			for c in _grip.get_children():
				c.queue_free()
			ToolProps.build(_grip, want)
		_grip.visible = want != "" and (_armed or tool)  # A tool shows even on an unarmed body.
	# A second weapon in the left hand.
	var second := off_line != "" and off_line != "shield"
	if second and _left_grip == null:
		_make_left_grip()
	if _left_grip:
		if _left_grip.get_meta("line", "") != off_line and second:
			for c in _left_grip.get_children():
				c.queue_free()
			ToolProps.build(_left_grip, off_line)
			_left_grip.set_meta("line", off_line)
		_left_grip.visible = second and _armed


## Model: every prop is in a grip, and each hand closes round its prop (or hangs relaxed, or makes a fist to guard).
func _show_model_gear() -> void:
	var want := props()
	# Reflect the authored archery stance and both hands together. The original L bone
	# becomes the visible right hand. Tools still use the standard unreflected rig.
	model.basis = Basis(Vector3.UP, PI).scaled_local(Vector3(-1, 1, 1) if want[1] == "bow" else Vector3.ONE)
	if want[1] != "bow":
		draw_target = 0.0
		_bow = null
		_draw = 0.0
		_loose = 0.0
	if want[0] != "staff":
		_focus = null
	if want[0] == "sword" and not _trail:
		_trail = Trail.new(Color("cedeec", 0.22), 0.09)
		add_child(_trail)
	for i in 2:
		var g: Node3D = _grip if i == 0 else _left_grip
		var side := "R" if i == 0 else "L"
		if g == null:
			continue
		var green := ToolProps.upgraded(want[i], outfit)
		if g.get_meta("prop", "-") != want[i] or g.get_meta("green", false) != green:
			g.set_meta("green", green)
			fill(g, want[i], side, green)
			for prop in g.get_children():
				if prop.is_queued_for_deletion():
					continue
				if prop is BowRig:
					_bow = prop
					_bow.rotation.y = 1.15
				elif prop is Focus:
					_focus = prop
		g.visible = want[i] != ""
		if guard:
			guard.set_prop(side, g.get_parent(), g)
		if hands:
			var rest := HandGrip.FIST if (_blocking and side == "L") else HandGrip.RELAX
			hands.set_hold(side, ToolProps.grip(want[i]) if want[i] != "" else rest)


## Greybox: the left grip mirrors the right one across the body.
func _make_left_grip() -> void:
	if _grip == null:
		return
	var flip := Basis.from_scale(Vector3(-1, 1, 1))
	var right := _grip.get_parent() as Node3D
	var parent := Node3D.new()
	parent.position = right.position * Vector3(-1, 1, 1)
	right.get_parent().add_child(parent)
	_left_grip = Node3D.new()
	_left_grip.name = "LeftGrip"
	var t := _grip.transform
	_left_grip.transform = Transform3D(flip * t.basis * flip, flip * t.origin)
	parent.add_child(_left_grip)


## Called every frame with what the player does; picks the matching loop. speed in m/s on the ground.
func play_state(moving: bool, blocking: bool, downed: bool, speed := 0.0) -> void:
	var want := stance if model == null or anim.has_animation(stance) else "idle"
	if downed:
		_busy = 0.0
		want = "down"
	elif blocking:
		want = "block"
	elif moving:
		want = "run" if speed > 2.6 else "walk"
	if blocking != _blocking:
		_blocking = blocking
		if model:
			_show_model_gear()
	if model == null:
		_grey_pose(want)
		return
	if _busy > 0.0 and want != "down":
		return
	if want in PACE:
		anim.speed_scale = clampf(speed / PACE[want], 0.6, 1.6) if speed > 0.0 else 1.0
	else:
		anim.speed_scale = 1.0
	if want != state:
		state = want
		anim.play(want, BLEND)


## One swing of the weapon, then back to the loop.
func attack() -> void:
	if model == null:
		var t := create_tween()
		t.tween_property(_arm, "rotation:x", -1.6, 0.12)
		t.tween_property(_arm, "rotation:x", 0.0, 0.25)
		return
	if state == "down":
		return
	_duration = 0.0
	state = "attack"
	anim.speed_scale = 1.6  # The game's swing is quicker than the clip.
	anim.play("attack", 0.08)
	anim.seek(0.0)
	_busy = anim.get_animation("attack").length / 1.6


## Start screen: the class presents itself, then stays in its ready stance.
func show_off() -> void:
	if model == null:
		attack()
		return
	state = "show"
	if anim.has_animation("ready"):
		stance = "ready"  # The start screen: after the show the class stays ready to fight.
	anim.speed_scale = 1.0
	anim.play("show", BLEND)
	anim.queue(stance)
	_busy = anim.get_animation("show").length


func _grey_pose(want: String) -> void:
	if want == state:
		return
	state = want
	rotation.x = -1.4 if want == "down" else 0.0
	position.y = 0.3 if want == "down" else 0.0
