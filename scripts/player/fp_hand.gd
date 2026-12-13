class_name FPHand
extends Node3D
## One hand in the first-person view, made from the class model itself, so it has the same glove, bracer and skin as
## the model the others see: only the slots forearm_<side> and hand_<side> are shown, the skeleton stays at rest and
## the fingers close with HandGrip. The hand hangs under a prop holder (ViewModel's hands) and is placed so that the
## holder's origin is the centre of the handle it grips: handle along +Y, head to -Z, as ToolProps builds them.

var side := "R"
var cls := ""
var model: Node3D
var fingers: HandGrip
var radius := HandGrip.RELAX
var _rel := Transform3D.IDENTITY  ## Model root to its grip frame, at rest.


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
	Skins.paint(model, cls, skin_id, ["forearm_" + side, "hand_" + side])


## RELAX, FIST or the radius of the handle to close round; the hand moves so the handle's centre is at our origin.
func set_hold(r: float) -> void:
	radius = r
	fingers.set_hold(side, r)
	var off := Vector3(HandGrip.palm_side(side) * maxf(r, 0.0), 0, 0)
	model.transform = Transform3D(Basis(), -off) * _rel.affine_inverse()
