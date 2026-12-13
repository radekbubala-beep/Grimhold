class_name HandGrip
extends SkeletonModifier3D
## Closes the mitten hands of a class model round what they hold. The model brings its finger poses as one-frame clips
## (made with it, see tools/art/stylized_warrior.py): hand_relax, hand_fist and hand_grip_<mm> for a few handle
## radii. Each hand blends between them on its own, after the animation has posed the rest of the body, and eases into
## a new pose instead of snapping.
## The grip frame of a hand is the node grip_L / grip_R: +Y along the handle towards the thumb, -Z where the tool's
## head points, origin on the palm; the handle's centre lies `radius` towards the palm, -X on the right hand and +X on
## the left (palm_side).

const RELAX := -1.0
const FIST := 0.0
const EASE := 14.0  ## How fast a hand moves into a new pose (1/s).
const FINGERS: Array[String] = ["Thumb", "Index", "Mid", "Ring", "Pinky"]

var _poses := {}  ## clip -> {bone index: Quaternion}
var _radii: Array[float] = []  ## Handle radii (m) with a pose, ascending; clip "hand_grip_<mm>".
var _want := {"L": RELAX, "R": RELAX}
var _now := {}  ## bone index -> Quaternion shown last frame (the skeleton keeps a modifier's pose only while drawing).
var _side_of := {}  ## bone index -> "L" / "R"


## Adds a HandGrip to the model's skeleton when the model has hand poses; null otherwise.
static func attach(model: Node) -> HandGrip:
	var skel: Skeleton3D = null
	for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if skel == null or anim == null or not anim.has_animation("hand_relax"):
		return null
	var g := HandGrip.new()
	g.name = "HandGrip"
	for clip: StringName in anim.get_animation_list():
		if not String(clip).begins_with("hand_"):
			continue
		g._poses[String(clip)] = _read_pose(anim.get_animation(clip), skel)
		if String(clip).begins_with("hand_grip_"):
			g._radii.append(String(clip).trim_prefix("hand_grip_").to_float() / 1000.0)
	g._radii.sort()
	for bones: Dictionary in g._poses.values():
		for b: int in bones:
			g._side_of[b] = "L" if skel.get_bone_name(b).begins_with("L_") else "R"
	skel.add_child(g)
	return g


## The finger bones of a hand clip (the exporter samples every bone; only the fingers are the pose).
static func _read_pose(a: Animation, skel: Skeleton3D) -> Dictionary:
	var out := {}
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var name := a.track_get_path(t).get_concatenated_subnames()
		if not FINGERS.any(func(f: String) -> bool: return name.contains(f)):
			continue
		var bone := skel.find_bone(name)
		if bone >= 0:
			out[bone] = a.rotation_track_interpolate(t, 0.0)
	return out


## Which way the palm faces in the grip frame of a hand (+1 along +X, -1 along -X).
static func palm_side(side: String) -> float:
	return -1.0 if side == "R" else 1.0


## What a hand does: RELAX, FIST or the radius (m) of the handle it closes round.
func set_hold(side: String, radius: float) -> void:
	_want[side] = radius


func holding(side: String) -> float:
	return _want[side]


## How far a hand is closed now: the turn of its middle finger's first joint away from its rest (radians).
func curl(side: String) -> float:
	var skel := get_skeleton()
	var b := skel.find_bone(side + "_Mid1")
	if b < 0 or not _now.has(b):
		return 0.0
	return skel.get_bone_rest(b).basis.get_rotation_quaternion().angle_to(_now[b])


## Pose (bone -> rotation) for one hand doing `radius`.
func target(side: String, radius: float) -> Dictionary:
	var out := {}
	if radius < 0.0:
		return _only(_poses["hand_relax"], side)
	if radius == 0.0 or _radii.is_empty():
		return _only(_poses["hand_fist"], side)
	var r := clampf(radius, _radii[0], _radii[-1])
	var i := 0
	while i < _radii.size() - 2 and r > _radii[i + 1]:
		i += 1
	var j := mini(i + 1, _radii.size() - 1)
	var t := 0.0 if j == i else (r - _radii[i]) / (_radii[j] - _radii[i])
	var a := _only(_poses["hand_grip_%d" % roundi(_radii[i] * 1000.0)], side)
	var b := _only(_poses["hand_grip_%d" % roundi(_radii[j] * 1000.0)], side)
	for bone: int in a:
		out[bone] = (a[bone] as Quaternion).slerp(b.get(bone, a[bone]), t)
	return out


func _only(pose: Dictionary, side: String) -> Dictionary:
	var out := {}
	for b: int in pose:
		if _side_of[b] == side:
			out[b] = pose[b]
	return out


func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var k := 1.0 - exp(-EASE * delta) if delta > 0.0 else 1.0
	for side: String in ["L", "R"]:
		var pose := target(side, _want[side])
		for bone: int in pose:
			var q: Quaternion = pose[bone]
			if _now.has(bone):
				q = (_now[bone] as Quaternion).slerp(q, k)
			_now[bone] = q
			skel.set_bone_pose_rotation(bone, q)
