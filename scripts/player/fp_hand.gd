class_name FPHand
extends Node3D
## One arm in the first-person view, made from the class model itself, so it has the same sleeve, glove, bracer and
## skin as the model the others see: only the slots arm_<side>, forearm_<side> and hand_<side> are shown and the
## fingers close with HandGrip. The hand hangs under a prop holder (ViewModel's hands) and is placed so that the
## holder's origin is the centre of the handle it grips: handle along +Y, head to -Z, as ToolProps builds them.
## The shoulder follows the torso and stride below the view. Two-bone IK bends the elbow
## between it and the hand while preserving the grip. A hand further out
## than the arm reaches (in a swing) takes the shoulder with it, but never into the picture (shoulder_point); a hand too
## high for that comes down just enough (pull, which ViewModel applies to the hand and its prop together).

var side := "R"
var cls := ""
var model: Node3D
var fingers: HandGrip
var radius := HandGrip.RELAX
var _rel := Transform3D.IDENTITY  ## Model root to its grip frame, at rest.
var view: Node3D  ## The camera's view node the shoulder is fixed to (ViewModel); without it the arm stays at rest.
var shoulder := Vector3.ZERO  ## Where the shoulder is in `view` (m, camera axes).
var elbow_out := Vector3.ZERO  ## Which way the elbow points in `view`.
var _skel: Skeleton3D
var _bones := PackedInt32Array()  ## Clavicle, upper arm, forearm, hand.
const SLOTS := ["arm_", "forearm_", "hand_"]
const REACH := 0.97  ## The top of the arm goes no further from the hand than this part of the arm's length (elbow a bit bent).


## A hand for a class with a model that has grips and hand poses; null otherwise.
static func make(c: String, s: String, skin_id: String) -> FPHand:
	if not ClassBody.has_model(c):
		return null
	var m := (load(ClassBody.MODELS[c]) as PackedScene).instantiate() as Node3D
	var frame := m.find_child("grip_" + s, true, false) as Node3D
	var g := HandGrip.attach(m)
	if frame == null or g == null:
		m.free()
		return null
	var h := FPHand.new()
	h.name = "Hand" + s
	h.side = s
	h.cls = c
	h.model = m
	h.fingers = g
	h._rel = rest_frame(m, frame)
	h._skel = m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for b: String in ["_Clavicle", "_Upperarm", "_Forearm", "_Hand"]:
		h._bones.append(h._skel.find_bone(s + b))
	ClassBody.Avatar.attach(m, s)
	h.add_child(m)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.paint(skin_id)
	h.set_hold(HandGrip.RELAX)
	return h


## Where `frame` is relative to `root` with the skeleton at rest (works before the model is in the tree).
static func rest_frame(root: Node, frame: Node3D) -> Transform3D:
	var t := frame.transform
	var n := frame.get_parent()
	if n is BoneAttachment3D:
		var skel := n.get_parent() as Skeleton3D
		var b := skel.find_bone((n as BoneAttachment3D).bone_name)
		t = skel.get_bone_global_rest(b) * t
		n = skel
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func paint(skin_id: String) -> void:
	var only: Array = []
	for slot: String in SLOTS:
		only.append(slot + side)
	for mi: MeshInstance3D in Skins.parts(model):
		if not mi.has_meta("undressed"):
			mi.set_meta("undressed", mi.mesh)
		mi.mesh = mi.get_meta("undressed")
	Skins.paint(model, cls, skin_id, only)


func _process(_delta: float) -> void:
	if view == null or not is_visible_in_tree() or -1 in _bones:
		return
	reach(_skel.global_transform.affine_inverse() * view.to_global(shoulder_point()),
		(_skel.global_basis.inverse() * view.global_basis * elbow_out).normalized())


## The hand (in `view`'s space) and how far its arm reaches.
func _hand_and_arm() -> Array:
	var hand_rest := _skel.get_bone_global_rest(_bones[3]).origin
	var ru := _skel.get_bone_global_rest(_bones[1]).origin
	var rf := _skel.get_bone_global_rest(_bones[2]).origin
	var hand := view.to_local(_skel.to_global(hand_rest))
	var unit := (view.to_local(_skel.to_global(hand_rest + Vector3.RIGHT)) - hand).length()
	return [hand, (ru.distance_to(rf) + rf.distance_to(hand_rest)) * REACH * unit]


## The bottom frustum plane is continuous, even when the wrist crosses a
## screen corner. Work in metres, independent of the view model scale.
func _floor_normal() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var slope := tan(deg_to_rad(cam.fov if cam else 80.0) * 0.5)
	return Vector3(0, 1, -slope).normalized()


## Closest shoulder within reach. If the sphere crosses the bottom edge,
## project onto its intersection circle instead of stepping through angles.
func shoulder_point() -> Vector3:
	var ha := _hand_and_arm()
	var hand: Vector3 = ha[0]
	var arm: float = ha[1]
	var n := _floor_normal()
	var candidate := hand + (shoulder - hand).limit_length(arm)
	var depth := n.dot(candidate) + 0.068
	if depth <= 0.0:
		return candidate
	var height := n.dot(hand) + 0.068
	var center := hand - n * height
	var radius := sqrt(maxf(0.0, arm * arm - height * height))
	return center + (shoulder - center).slide(n).limit_length(radius)


func pull() -> Vector3:
	if view == null or -1 in _bones or not is_visible_in_tree():
		return Vector3.ZERO
	var ha := _hand_and_arm()
	var n := _floor_normal()
	# Leave a small bend at full extension. Ease into the constraint.
	var excess := n.dot(ha[0]) + 0.085 - float(ha[1])
	var blend := clampf((excess + 0.04) / 0.08, 0.0, 1.0)
	return -n * (0.04 * blend * blend + maxf(0, excess - 0.04))


## Poses the arm so the shoulder is at `target` and the hand stays where it is at rest (skeleton space); the elbow bends
## towards `pole`. Too far away, the arm points straight at the target and the shoulder stops short of it.
func reach(target: Vector3, pole: Vector3) -> void:
	var rc := _skel.get_bone_global_rest(_bones[0])
	var ru := _skel.get_bone_global_rest(_bones[1])
	var rf := _skel.get_bone_global_rest(_bones[2])
	var rh := _skel.get_bone_global_rest(_bones[3])
	var hand := rh.origin
	var l1 := ru.origin.distance_to(rf.origin)
	var l2 := rf.origin.distance_to(rh.origin)
	var d := clampf(hand.distance_to(target), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var n := (target - hand).normalized()
	var sh := hand + n * d
	# Elbow: on the circle where the two bones meet, on the pole's side.
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	var side_dir := (pole - n * pole.dot(n)).normalized()
	var el := sh - n * a + side_dir * h
	var gu := Transform3D(Basis(Quaternion((rf.origin - ru.origin).normalized(), (el - sh).normalized())) * ru.basis, sh)
	var gf := Transform3D(Basis(Quaternion((rh.origin - rf.origin).normalized(), (hand - el).normalized())) * rf.basis, el)
	var gc := Transform3D(rc.basis, rc.origin + sh - ru.origin)
	var parent := _skel.get_bone_global_pose(_skel.get_bone_parent(_bones[0]))
	_set_global(_bones[0], parent, gc)
	_set_global(_bones[1], gc, gu)
	_set_global(_bones[2], gu, gf)
	_set_global(_bones[3], gf, rh)


func _set_global(bone: int, parent: Transform3D, g: Transform3D) -> void:
	var local := parent.affine_inverse() * g
	_skel.set_bone_pose_position(bone, local.origin)
	_skel.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())


## RELAX, FIST or the radius of the handle to close round; the hand moves so the handle's centre is at our origin.
func set_hold(r: float) -> void:
	radius = r
	fingers.set_hold(side, r)
	var off := Vector3(HandGrip.palm_side(side) * maxf(r, 0.0), 0, 0)
	model.transform = Transform3D(Basis(), -off) * _rel.affine_inverse()
