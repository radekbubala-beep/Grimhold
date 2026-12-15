class_name PropGuard
extends SkeletonModifier3D
## Keeps what the hands hold out of the body that holds it. The body is a set of pieces along its bones (the hips, the
## chest, the head, the thighs, shins and feet, both upper arms and forearms), each a tube round its bone as thick as
## the model's clothes there: its outline is measured from the mesh once per model, by height along the bone and by
## direction round it (a chest is wider than deep, a skirt flares, a quiver bulges at the back). Every frame, after the
## animation and the fingers, a hand whose prop dips into a piece turns at the wrist until the prop is clear (or by
## MAX_TURN at most); what the turn cannot clear (the prop right by the hand, a shield before the face) the arm clears
## by moving the hand away (MAX_SHIFT at most, the elbow bending as needed). The animation stays as it is otherwise.
## Both let go slowly once nothing is in the way.
## The part of the prop inside the fist (NEAR of the palm) is left out: the hand holds it there. The hand's own forearm
## only keeps out what is OWN_ARM_FROM or more from the wrist (a bow's limb along it): it ends at the wrist, so turning
## the wrist cannot take a crossguard beside the fist out of it.

const NEAR := 0.1  ## Prop points this close to the palm are the handle in the fist (m).
const MARGIN := 0.015  ## Gap kept between a prop and the clothes (m).
const MAX_TURN := deg_to_rad(85.0)
const RELAX := 5.0  ## How fast the wrist straightens once nothing is in the way (1/s).
const STEPS := 24
const MAX_SHIFT := 0.25  ## How far the arm may move a hand to clear what turning cannot (m).
const OWN_ARM_FROM := 0.2  ## Only prop points this far from the wrist are kept out of the hand's own forearm (m).
const VOXEL := 0.03  ## Prop points: one per cell of this size (m).
const MAX_POINTS := 120
## The pieces: [from bone, to bone]; "+up" is a point HEAD_LEN on from the head along the neck.
const CAPSULES := [["Hip", "Spine01"], ["Spine01", "NeckTwist01"], ["Head", "+up"],
	["L_Thigh", "L_Calf"], ["L_Calf", "L_Foot"], ["L_Foot", "L_ToeBase"],
	["R_Thigh", "R_Calf"], ["R_Calf", "R_Foot"], ["R_Foot", "R_ToeBase"],
	["L_Upperarm", "L_Forearm"], ["L_Forearm", "L_Hand"], ["R_Upperarm", "R_Forearm"], ["R_Forearm", "R_Hand"]]
const HEAD_LEN := 0.22
const ROWS := 4  ## Outline: heights along a piece...
const SECTORS := 12  ## ...and directions round it.
const ENDS := 0.08  ## Vertices up to this far past a piece's ends still count for its outline (m).

static var _shapes_of := {}  ## model path -> Array of shapes (see _measure), one per piece.

## Per piece, in the rest pose: {"a", "b": the axis ends, "u", "v": across the axis, "out": PackedFloat32Array of
## ROWS x SECTORS distances from the axis, "most": the largest}.
var shapes: Array = []
var _caps: Array = []  ## [bone a, bone b (or -1 for "+up"), bone before a for "+up"]
var _hand := {}  ## "L"/"R" -> bone index
var _points := {"L": PackedVector3Array(), "R": PackedVector3Array()}  ## Prop points in the hand bone's space.
var _palm := {"L": Vector3.ZERO, "R": Vector3.ZERO}  ## The grip frame's origin in the hand bone's space.
var _gap := {"L": MARGIN, "R": MARGIN}  ## Gap kept round the clothes for each hand's prop (more for sparse points).
var _guard := {"L": Transform3D.IDENTITY, "R": Transform3D.IDENTITY}  ## What solve() gave last frame, per hand.
## Small presentation offsets before collision correction, in skeleton space (+Z forward).
var recoil := 0.0
var aim_pitch := 0.0
var equip := 0.0
var equip_side := "R"
var turned := {"L": 0.0, "R": 0.0}  ## Angle of the wrist's turn now (radians), for the checks.
var shifted := {"L": 0.0, "R": 0.0}  ## How far the arm moves the hand now (m), for the checks.


## Adds a PropGuard to the model's skeleton (after its HandGrip). `path` keys the measured outlines.
static func attach(model: Node, path: String) -> PropGuard:
	var skel: Skeleton3D = null
	for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	if skel == null or skel.find_bone("R_Hand") < 0:
		return null
	var g := PropGuard.new()
	g.name = "PropGuard"
	for c: Array in CAPSULES:
		var a := skel.find_bone(c[0])
		var b := -1 if c[1] == "+up" else skel.find_bone(c[1])
		g._caps.append([a, b, skel.get_bone_parent(a)])
	g._hand = {"L": skel.find_bone("L_Hand"), "R": skel.find_bone("R_Hand")}
	if not _shapes_of.has(path):
		_shapes_of[path] = _measure(skel, g._caps)
	g.shapes = _shapes_of[path]
	skel.add_child(g)
	return g


## Where along a..b the point nearest to q is (0 at a, 1 at b; unclamped).
static func along_raw(q: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	return (q - a).dot(ab) / maxf(ab.length_squared(), 1e-9)


static func along(q: Vector3, a: Vector3, b: Vector3) -> float:
	return clampf(along_raw(q, a, b), 0.0, 1.0)


## How thick a piece is at `t` along it, towards `off` (from the axis, rest pose): its outline, eased between the
## measured heights and directions.
static func reach_of(shape: Dictionary, t: float, off: Vector3) -> float:
	var out: PackedFloat32Array = shape.out
	var ang := atan2(off.dot(shape.v), off.dot(shape.u))
	var fa := fposmod(ang / TAU * SECTORS, SECTORS)
	var a0 := int(fa) % SECTORS
	var a1 := (a0 + 1) % SECTORS
	var wa := fa - floorf(fa)
	var ft := clampf(t * ROWS - 0.5, 0.0, ROWS - 1.0)
	var r0 := int(ft)
	var r1 := mini(r0 + 1, ROWS - 1)
	var wt := ft - r0
	var lo := lerpf(out[r0 * SECTORS + a0], out[r0 * SECTORS + a1], wa)
	var hi := lerpf(out[r1 * SECTORS + a0], out[r1 * SECTORS + a1], wa)
	return lerpf(lo, hi, wt)


## The outline of each piece in the rest pose: every vertex of the body (but the hands) goes to the nearest piece, and
## each cell of a piece's outline (height x direction) keeps the farthest of its vertices from the axis. Empty cells
## take the mean of their row (or of the piece).
static func _measure(skel: Skeleton3D, caps: Array) -> Array:
	var shapes: Array = []
	for c: Array in caps:
		var a := skel.get_bone_global_rest(c[0]).origin
		var b := a + (a - skel.get_bone_global_rest(c[2]).origin).normalized() * HEAD_LEN if c[1] < 0 \
			else skel.get_bone_global_rest(c[1]).origin
		var axis := (b - a).normalized()
		var u := axis.cross(Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var out := PackedFloat32Array()
		out.resize(ROWS * SECTORS)
		out.fill(-1.0)
		shapes.append({"a": a, "b": b, "u": u, "v": axis.cross(u), "out": out, "most": 0.0})
	for mi: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or Skins.slot_of(mi).begins_with("hand_"):
			continue
		var to_skel := mi.transform if mi.get_parent() == skel else Transform3D.IDENTITY
		for s in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for k in range(0, verts.size(), 2):
				var v := to_skel * verts[k]
				var best := INF
				var bi := -1
				var bt := 0.0
				for i in shapes.size():
					var t := along_raw(v, shapes[i].a, shapes[i].b)
					var d := v.distance_to((shapes[i].a as Vector3).lerp(shapes[i].b, clampf(t, 0.0, 1.0)))
					if d < best:
						best = d
						bi = i
						bt = t
				var sh: Dictionary = shapes[bi]
				if maxf(-bt, bt - 1.0) * (sh.a as Vector3).distance_to(sh.b) > ENDS:
					continue  # Far past the end of its piece (a hat's point): not round it.
				# A little past the end (a boot's toe) rounds the end off.
				var off := v - (sh.a as Vector3).lerp(sh.b, clampf(bt, 0.0, 1.0))
				var ang := atan2(off.dot(sh.v), off.dot(sh.u))
				var cell := clampi(int(clampf(bt, 0.0, 0.999) * ROWS), 0, ROWS - 1) * SECTORS \
					+ int(fposmod(ang / TAU * SECTORS + 0.5, SECTORS)) % SECTORS
				sh.out[cell] = maxf(sh.out[cell], off.length())
	for sh: Dictionary in shapes:
		var out: PackedFloat32Array = sh.out
		var all := 0.0
		var n := 0
		for x in out:
			if x >= 0.0:
				all += x
				n += 1
		var mean := all / n if n > 0 else 0.05
		for r in ROWS:
			var row := 0.0
			var m := 0
			for a in SECTORS:
				if out[r * SECTORS + a] >= 0.0:
					row += out[r * SECTORS + a]
					m += 1
			for a in SECTORS:
				if out[r * SECTORS + a] < 0.0:
					out[r * SECTORS + a] = row / m if m > 0 else mean
		sh.out = out
		var most := 0.0
		for x in out:
			most = maxf(most, x)
		sh.most = most
	return shapes


## What one hand holds: the meshes under `grip` (a node under the hand's grip frame `frame`, which hangs from the hand
## bone through a BoneAttachment3D). Empty `grip` = nothing to keep clear.
func set_prop(side: String, frame: Node3D, grip: Node3D) -> void:
	var pts := PackedVector3Array()
	_palm[side] = frame.transform.origin
	var size := VOXEL
	if grip != null and grip.visible:
		var cells := {}
		for mi: MeshInstance3D in grip.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.is_queued_for_deletion() or _hidden(mi, grip) or _dying(mi, grip):
				continue
			var t := Transform3D.IDENTITY
			var n: Node = mi
			while n != frame.get_parent():
				t = (n as Node3D).transform * t
				n = n.get_parent()
			# Over the triangles, not only at the corners: a long handle has corners only at its ends.
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx = arr[Mesh.ARRAY_INDEX]
				var tris := PackedInt32Array(idx) if idx != null else PackedInt32Array(range(verts.size()))
				for k in range(0, tris.size() - 2, 3):
					var a := t * verts[tris[k]]
					var b := t * verts[tris[k + 1]]
					var c := t * verts[tris[k + 2]]
					var cuts := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / size), 1, 60)
					for u in cuts + 1:
						for v in cuts + 1 - u:
							var p := a + (b - a) * (float(u) / cuts) + (c - a) * (float(v) / cuts)
							if p.distance_to(_palm[side]) > NEAR:
								cells[Vector3i((p / size).floor())] = p
		pts = PackedVector3Array(cells.values())
		while pts.size() > MAX_POINTS:
			size *= 1.4
			var fewer := {}
			for p in pts:
				fewer[Vector3i((p / size).floor())] = p
			pts = PackedVector3Array(fewer.values())
	_points[side] = pts
	# Between two points the prop's surface can still dip into the clothes: the sparser the points, the wider the gap.
	_gap[side] = MARGIN + size * 0.4


## Skip the un-nocked arrow when measuring a carried bow, even before entering the tree.
static func _hidden(n: Node3D, grip: Node3D) -> bool:
	while n != grip:
		if not n.visible:
			return true
		n = n.get_parent_node_3d()
	return false


## Whether `n` (under `top`) is about to be freed: a prop just swapped for another stays until the frame ends.
static func _dying(n: Node, top: Node) -> bool:
	while n != null and n != top:
		if n.is_queued_for_deletion():
			return true
		n = n.get_parent()
	return false


## How piece i goes from the rest pose to now: turned with its first bone, then swung so its axis runs to where its
## end is now (a chest follows the neck when the spine bends, not only the bone at its foot).
func _move(skel: Skeleton3D, i: int) -> Transform3D:
	var sh: Dictionary = shapes[i]
	var cap: Array = _caps[i]
	var bone: int = cap[0]
	var pose := skel.get_bone_global_pose(bone)
	var turn := pose.basis * skel.get_bone_global_rest(bone).basis.inverse()
	var rest_axis: Vector3 = (sh.b - sh.a)
	var end: Vector3
	if cap[1] >= 0:
		end = skel.get_bone_global_pose(cap[1]).origin
	else:
		end = pose.origin + (pose.origin - skel.get_bone_global_pose(cap[2]).origin).normalized() * rest_axis.length()
	var now_axis := end - pose.origin
	var swing := Basis(Quaternion((turn * rest_axis).normalized(), now_axis.normalized()))
	var basis := (swing * turn).orthonormalized()
	return Transform3D(basis, pose.origin - basis * (sh.a as Vector3))


## How one hand gets its prop out of the body: basis = the turn at the wrist (global, on top of the animation), origin
## = how far the hand moves (the arm reaching there). The turn comes first; only what it cannot clear (the prop right
## by the hand, a shield before the face) moves the hand, by MAX_SHIFT at most. `hand` is the hand's global pose
## (skeleton space), the pieces as posed now; `from` is where to start (the last frame's answer, eased off).
func solve(side: String, hand: Transform3D, from := Transform3D.IDENTITY) -> Transform3D:
	var pts: PackedVector3Array = _points[side]
	if pts.is_empty():
		return Transform3D.IDENTITY
	var turn := from.basis
	var shift := from.origin
	var skel := get_skeleton()
	var reach := 0.0
	for p in pts:
		reach = maxf(reach, p.length())
	# The pieces in reach, each with its move from the rest pose to now.
	var near: Array = []
	for i in _caps.size():
		var sh: Dictionary = shapes[i]
		var move := _move(skel, i)
		var wrist := move.affine_inverse() * hand.origin
		var gap := wrist.distance_to((sh.a as Vector3).lerp(sh.b, along(wrist, sh.a, sh.b)))
		if gap < reach + float(sh.most) + _gap[side] + MAX_SHIFT:
			near.append([sh, move, move.affine_inverse(), OWN_ARM_FROM if i == own_forearm(side) else 0.0])
	if near.is_empty():
		return from
	var world := PackedVector3Array()
	world.resize(pts.size())
	for k in pts.size():
		world[k] = hand.basis * pts[k]
	var pad: float = _gap[side]
	var stuck := false
	for step in STEPS:
		var torque := Vector3.ZERO
		var weight := 0.0
		var force := Vector3.ZERO
		var count := 0
		var wrist := hand.origin + shift
		for c: Array in near:
			# The points inside this piece all go out one way (pushing each straight out of the nearest axis point
			# cancels out when the prop runs through the middle, and two legs then push it back and forth): towards the
			# hand's side of the piece, leaning to where most of them already are when that is the same side; past the
			# end of the own arm (no side to tell) only to where most of them are. Worked out in the rest pose.
			var sh: Dictionary = c[0]
			var back: Transform3D = c[2]
			var a: Vector3 = sh.a
			var b: Vector3 = sh.b
			var axis := (b - a).normalized()
			var inside: Array = []
			var sum := Vector3.ZERO
			for k in world.size():
				var arm := turn * world[k]
				if arm.length() < c[3]:
					continue
				var q := back * (wrist + arm)
				var t := along(q, a, b)
				var off := q - a.lerp(b, t)
				var r := reach_of(sh, t, off) + pad
				if off.length() < r:
					inside.append([arm, off, r])
					sum += off
			if inside.is_empty():
				continue
			var most := sum - axis * sum.dot(axis)
			var wr := back * wrist
			var away := wr - a.lerp(b, along(wr, a, b))
			away -= axis * away.dot(axis)
			var dir := most
			if away.length() > 0.02:
				dir = away.normalized()
				if most.dot(dir) > 0.0:
					dir += most.normalized()
			if dir.length_squared() < 1e-10:
				dir = sh.u
			dir = dir.normalized()
			var dir_now: Vector3 = (c[1] as Transform3D).basis * dir
			for e: Array in inside:
				var depth: float = e[2] - (e[1] as Vector3).dot(dir)
				torque += (e[0] as Vector3).cross(dir_now * depth)
				weight += (e[0] as Vector3).length_squared()
				force += dir_now * depth
				count += 1
		if count == 0:
			break
		var w := torque / weight * 1.2
		var ang := minf(w.length(), 0.3)
		if not stuck and ang > 2e-3:
			turn = Basis(w.normalized(), ang) * turn
			if turn.get_rotation_quaternion().get_angle() > MAX_TURN:
				var q := turn.get_rotation_quaternion()
				turn = Basis(q.get_axis().normalized(), MAX_TURN)
				stuck = true
		else:
			stuck = true
		if stuck or step >= STEPS / 2:
			shift = (shift + force / count).limit_length(MAX_SHIFT)
	return Transform3D(turn.orthonormalized(), shift)


## Which capsule is the forearm of one side's hand.
static func own_forearm(side: String) -> int:
	for i in CAPSULES.size():
		if CAPSULES[i] == [side + "_Forearm", side + "_Hand"]:
			return i
	return -1


## Poses the arms now as the guard would from scratch (for the checks, which pose the skeleton without drawing it, so
## no modifier runs).
func apply_now() -> void:
	_guard = {"L": Transform3D.IDENTITY, "R": Transform3D.IDENTITY}
	_process_modification_with_delta(0.0)


## Bends one arm so its wrist is at `target` (skeleton space), the elbow staying in the plane it is in, and turns the
## hand to `basis` (global).
func _reach(skel: Skeleton3D, hand_bone: int, target: Vector3, basis: Basis) -> void:
	var fb := skel.get_bone_parent(hand_bone)
	var ub := skel.get_bone_parent(fb)
	var u := skel.get_bone_global_pose(ub)
	var f := skel.get_bone_global_pose(fb)
	var s := u.origin
	var e := f.origin
	var w := skel.get_bone_global_pose(hand_bone).origin
	var l1 := s.distance_to(e)
	var l2 := e.distance_to(w)
	var d := clampf(s.distance_to(target), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var n := (target - s).normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var bend := (e - s) - n * (e - s).dot(n)
	if bend.length_squared() < 1e-8:
		bend = n.cross(Vector3.UP)
	var e2 := s + n * a + bend.normalized() * sqrt(maxf(0.0, l1 * l1 - a * a))
	var w2 := s + n * d
	var r1 := Basis(Quaternion((e - s).normalized(), (e2 - s).normalized()))
	var u2 := r1 * u.basis
	var r2 := Basis(Quaternion((r1 * (w - e)).normalized(), (w2 - e2).normalized()))
	var f2 := r2 * r1 * f.basis
	var c := skel.get_bone_global_pose(skel.get_bone_parent(ub)).basis
	skel.set_bone_pose_rotation(ub, (c.inverse() * u2).get_rotation_quaternion())
	skel.set_bone_pose_rotation(fb, (u2.inverse() * f2).get_rotation_quaternion())
	skel.set_bone_pose_rotation(hand_bone, (f2.inverse() * basis).get_rotation_quaternion())


func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	if not is_zero_approx(aim_pitch):
		var spine := skel.find_bone("Spine02")
		if spine >= 0:
			var chest := skel.get_bone_global_pose(spine)
			var pitch := clampf(-aim_pitch, -0.72, 0.72)
			chest.basis = Basis(Vector3.RIGHT, pitch) * chest.basis
			skel.set_bone_global_pose(spine, chest)
	var k := 1.0 - exp(-RELAX * delta) if delta > 0.0 else 1.0
	for side: String in ["L", "R"]:
		var bone: int = _hand[side]
		if bone < 0 or (_points[side] as PackedVector3Array).is_empty():
			_guard[side] = Transform3D.IDENTITY
			turned[side] = 0.0
			shifted[side] = 0.0
			continue
		var hand := skel.get_bone_global_pose(bone)
		var dip := equip if side == equip_side else 0.0
		var kick := recoil if side == "L" else 0.0
		if dip + kick > 0.001:
			var offset := Vector3(0, -0.12 * dip, -0.075 * kick)
			_reach(skel, bone, hand.origin + offset, Basis(Vector3.RIGHT, 0.21 * dip - 0.13 * kick) * hand.basis)
			hand = skel.get_bone_global_pose(bone)
		var last: Transform3D = _guard[side]
		var start := Transform3D(Basis(Quaternion.IDENTITY.slerp(last.basis.get_rotation_quaternion(), 1.0 - k)),
			last.origin * (1.0 - k))
		var g := solve(side, hand, start)
		_guard[side] = g
		turned[side] = g.basis.get_rotation_quaternion().get_angle()
		shifted[side] = g.origin.length()
		if shifted[side] > 0.001:
			_reach(skel, bone, hand.origin + g.origin, g.basis * hand.basis)
		elif turned[side] > 1e-4:
			var parent := skel.get_bone_global_pose(skel.get_bone_parent(bone))
			skel.set_bone_pose_rotation(bone, (parent.basis.inverse() * (g.basis * hand.basis)).get_rotation_quaternion())
