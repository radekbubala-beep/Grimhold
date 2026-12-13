class_name ClassBody
extends Node3D
## A class seen from outside: by the other players in the world and on the start screen.
## A class listed in MODELS gets its animated model; the others keep a greybox until they have one, with the same calls.
## A model needs the animations idle, walk, run, attack, block, down and show (start screen), and its weapons under
## bone attachments named after the bone (see tools/art/model_assemble.py). Models face +Z, the body turns them to -Z.

const MODELS := {
	"warrior": "res://models/warrior/warrior.glb",
}
## Speed of the feet in each moving animation, so that they do not slide (m/s, measured when the model was made).
const PACE := {"walk": 1.16, "run": 4.21}
const LOOPS: Array[String] = ["idle", "walk", "run", "block", "show_loop"]
const BLEND := 0.2

var cls := ""
var model: Node3D  ## null for a greybox
var anim: AnimationPlayer
var state := ""  ## Animation running now (or greybox pose).
var _gear: Array[Node3D] = []  ## Weapons, hidden while the hands are empty.
var _offhand: Array[Node3D] = []  ## Part of _gear that stays when a tool is in the hand (the shield on the arm).
var _blades: Array[Node3D] = []  ## What a tool replaces in the weapon hand.
var _grip: Node3D  ## Where a tool goes: the weapon hand, handle along +Y, head to -Z (see ToolProps).
var _left_grip: Node3D  ## The same in the left hand, for a second weapon (made when first needed).
var _in_grip := ""  ## What ToolProps built in _grip.
var held := "weapon"  ## weapon, axe, pick or hammer.
## Weapon lines in the hands (Items.LINES). The class's own weapon is part of the model; other weapons are props.
var main_line := ""
var off_line := ""
var _arm: Node3D  ## Greybox: the arm that swings.
var _busy := 0.0  ## Seconds left of a one-off animation (attack, show).
var _armed := true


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
	for a: BoneAttachment3D in model.find_children("*", "BoneAttachment3D", true, false):
		_gear.append(a)
		if a.bone_name.contains("Forearm"):
			_offhand.append(a)
		else:
			_grip_from_blade(a)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	anim.animation_finished.connect(func(_n: StringName) -> void: _busy = 0.0)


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


## The tool grip copies the weapon's: a blade from model_prep.py lies along +X of its mesh, pommel at x = 0, edges
## along Y, and the hand closes at 0.55 of the way to the crossguard (the widest point), as model_assemble.py holds it.
func _grip_from_blade(a: BoneAttachment3D) -> void:
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", false, false):
		var pts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var far := 0.0
		for q in pts:
			far = maxf(far, q.x)
		var bins := 60
		var reach := PackedFloat32Array()
		reach.resize(bins)
		for q in pts:
			var i := clampi(int(q.x / far * bins), 0, bins - 1)
			reach[i] = maxf(reach[i], Vector2(q.y, q.z).length())
		var guard := 0.0
		var best := -1.0
		for i in bins:
			if reach[i] > best:
				best = reach[i]
				guard = far * (i + 0.5) / bins
		# Tool +Y along the blade (+X), tool -Z along the edge (+Y), so the head leads the swing.
		var frame := Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), Vector3(guard * 0.55, 0, 0))
		_grip = Node3D.new()
		_grip.name = "Grip"
		_grip.transform = mi.transform * frame
		a.add_child(_grip)
		_blades.append(mi)
		return


func _process(delta: float) -> void:
	_busy = maxf(0.0, _busy - delta)


## Weapons shown or put away.
func set_armed(on: bool) -> void:
	_armed = on
	_show_gear()


## What the weapon hand holds: the weapons ("weapon") or a tool (axe, pick, hammer). With a tool the weapon is
## put away and the shield stays on the arm.
func hold(t: String) -> void:
	if t == held:
		return
	held = t
	_show_gear()


## The weapons in both hands, "" for an empty hand. The class's own weapon (the warrior's sword) is the one in the model;
## a battle axe or a greatsword is a prop in the grip, the shield shows only when worn.
func set_hands(main: String, off: String) -> void:
	main_line = main
	off_line = off
	_show_gear()


func _show_gear() -> void:
	var tool := held != "weapon"
	var own := Items.weapon_line(cls)
	var own_out := not tool and main_line == own
	for g in _gear:
		var shown := own_out if g in _blades else (off_line == "shield" if g in _offhand else main_line == own)
		g.visible = _armed and shown
	for b in _blades:
		if b not in _gear:
			b.visible = own_out
	# The right-hand grip: a tool, or a weapon that is not the model's own.
	var want := held if tool else (main_line if main_line not in ["", own] else "")
	if _grip:
		if want != _in_grip:
			_in_grip = want
			for c in _grip.get_children():
				c.queue_free()
			ToolProps.build(_grip, want)
		_grip.visible = want != "" and (_armed or tool)  # A tool shows even on an unarmed body.
		var hand := _grip.get_parent() as Node3D
		if _grip.visible and hand in _gear:
			hand.visible = true  # Tools and props work without the model's own weapon too.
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


## The left grip mirrors the right one across the body: under the left hand bone of a model, or on the other side of a
## greybox.
func _make_left_grip() -> void:
	if _grip == null:
		return
	var flip := Basis.from_scale(Vector3(-1, 1, 1))
	var right := _grip.get_parent() as Node3D
	var parent: Node3D = null
	if right is BoneAttachment3D:
		var bone := (right as BoneAttachment3D).bone_name.replace("R_", "L_")
		var skel := right.get_parent() as Skeleton3D
		if skel == null or skel.find_bone(bone) < 0:
			return
		var a := BoneAttachment3D.new()
		a.name = "LeftGrip_" + bone
		a.bone_name = bone
		skel.add_child(a)
		parent = a
	else:
		parent = Node3D.new()
		parent.position = right.position * Vector3(-1, 1, 1)
		right.get_parent().add_child(parent)
	_left_grip = Node3D.new()
	_left_grip.name = "LeftGrip"
	# The right grip relative to its hand, mirrored: flip * t * flip keeps it a rotation. The rig's hands mirror each
	# other the same way.
	var t := _grip.transform
	_left_grip.transform = Transform3D(flip * t.basis * flip, flip * t.origin)
	parent.add_child(_left_grip)


## Called every frame with what the player does; picks the matching loop. speed in m/s on the ground.
func play_state(moving: bool, blocking: bool, downed: bool, speed := 0.0) -> void:
	var want := "idle"
	if downed:
		want = "down"
	elif blocking:
		want = "block"
	elif moving:
		want = "run" if speed > 2.6 else "walk"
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
	state = "attack"
	anim.speed_scale = 1.6  # The game's swing is quicker than the clip.
	anim.play("attack", 0.08)
	_busy = anim.get_animation("attack").length / 1.6


## Start screen: the class presents itself, then stays in its ready stance.
func show_off() -> void:
	if model == null:
		attack()
		return
	state = "show"
	anim.speed_scale = 1.0
	anim.play("show", BLEND)
	anim.queue("idle")
	_busy = anim.get_animation("show").length


func _grey_pose(want: String) -> void:
	if want == state:
		return
	state = want
	rotation.x = -1.4 if want == "down" else 0.0
	position.y = 0.3 if want == "down" else 0.0
