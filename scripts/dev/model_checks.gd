class_name ModelChecks

const BELT_LOW := 0.995  ## Bottom of the belt at rest (m): above it the belt hides the cloth and the trousers.
## Measurements of a class model in its animations, for the test range and the tests. The body is skinned on the CPU
## (the same bones and weights as the graphics card), at one frame of a clip.


## Every vertex of the model's own slots posed at `at` (0..1) of `clip`, in skeleton space: slot -> {"rest", "posed",
## "index", "material"} with one surface per entry of the arrays.
static func posed(body: ClassBody, clip: String, at: float, guarded := false) -> Dictionary:
	var out := {}
	if body.anim == null or not body.anim.has_animation(clip):
		return out
	body.anim.play(clip)
	body.anim.seek(body.anim.current_animation_length * at, true)
	body.anim.pause()
	if guarded and body.guard:
		body.guard.apply_now()
	for mi: MeshInstance3D in Skins.parts(body.model):
		var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if skel == null or mi.skin == null:
			continue
		var mats: Array[Transform3D] = []
		for b in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(b)
			if bone < 0:
				bone = skel.find_bone(mi.skin.get_bind_name(b))
			mats.append(skel.get_bone_global_pose(bone) * mi.skin.get_bind_pose(b))
		var entry := {"rest": [], "posed": [], "index": [], "material": []}
		for i in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var p := PackedVector3Array()
			p.resize(verts.size())
			var per := bones.size() / maxi(1, verts.size())
			for k in verts.size():
				var q := Vector3.ZERO
				for j in per:
					var w := weights[k * per + j]
					if w > 0.0:
						q += (mats[bones[k * per + j]] * verts[k]) * w
				p[k] = q
			var mat := mi.mesh.surface_get_material(i)
			entry.rest.append(verts)
			entry.posed.append(p)
			entry.index.append(arr[Mesh.ARRAY_INDEX])
			entry.material.append(mat.resource_name if mat else "")
		out[Skins.slot_of(mi)] = entry
	return out


## How many points of the trousers stick out through the skirt at `at` of `clip`. The skirt (cloth and hem of the
## torso slot below the belt at rest) is sampled every 1.5 cm over its triangles; round the pelvis each 2 cm x 5° cell
## keeps the skirt's nearest distance, and a trouser point inside a panel (skirt in its cell and the cells either side)
## that lies further out than that by more than 5 mm pokes through. Angles in skeleton space: +90° is the front.
static func skirt_clip(body: ClassBody, clip: String, at: float, where: Dictionary = {}) -> int:
	var p := posed(body, clip, at)
	if not p.has("torso") or not p.has("legs"):
		return -1
	var skel := body.hands.get_skeleton() if body.hands else body.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var pelvis := skel.find_bone("Pelvis")
	var axis := skel.get_bone_global_pose(pelvis).origin
	var rest_axis := skel.get_bone_global_rest(pelvis).origin
	var near := {}
	var t: Dictionary = p.torso
	for s in t.rest.size():
		if t.material[s] not in ["cloth", "trim"]:
			continue
		var rest: PackedVector3Array = t.rest[s]
		var pos: PackedVector3Array = t.posed[s]
		var idx: PackedInt32Array = t.index[s]
		for k in range(0, idx.size() - 2, 3):
			if maxf(rest[idx[k]].y, maxf(rest[idx[k + 1]].y, rest[idx[k + 2]].y)) > BELT_LOW:
				continue
			# Not the tunic's rounded bottom inside the body under the belt: only cloth out round the hips.
			var inside := false
			for e in 3:
				var rp := rest[idx[k + e]]
				inside = inside or Vector2(rp.x - rest_axis.x, rp.z - rest_axis.z).length() < 0.12
			if inside:
				continue
			var a := pos[idx[k]]
			var b := pos[idx[k + 1]]
			var c := pos[idx[k + 2]]
			var n := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.015))
			for u in n + 1:
				for v in n + 1 - u:
					var q := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
					var key := _cell(q, axis)
					var r := Vector2(q.x - axis.x, q.z - axis.z).length()
					near[key] = minf(near.get(key, 9.0), r)
	var pokes := 0
	var l: Dictionary = p.legs
	for s in l.rest.size():
		if l.material[s] != "trousers":
			continue
		var rest: PackedVector3Array = l.rest[s]
		var pos: PackedVector3Array = l.posed[s]
		for k in pos.size():
			if rest[k].y > BELT_LOW:
				continue
			var key := _cell(pos[k], axis)
			# Inside a panel only (skirt on both sides of the cell too): beside a panel's edge the leg is in the slit
			# between front and back, not through the cloth.
			if not (near.has(key) and near.has(key + Vector2i(0, 1)) and near.has(key + Vector2i(0, -1))):
				continue
			if Vector2(pos[k].x - axis.x, pos[k].z - axis.z).length() > near[key] + 0.005:
				pokes += 1
				var at_key := Vector2i(roundi(rest[k].y * 20.0), key.y * 5)  # Rest height (5 cm) and angle (deg) of the point.
				where[at_key] = where.get(at_key, 0) + 1
	return pokes


static func _cell(q: Vector3, axis: Vector3) -> Vector2i:
	return Vector2i(floori(q.y / 0.02), floori(rad_to_deg(atan2(q.z - axis.z, q.x - axis.x)) / 5.0))


## The worst skirt_clip over the moving clips (a few frames each): [points, "clip at"].
static func worst_skirt_clip(body: ClassBody) -> Array:
	var worst := [0, ""]
	for c: String in ["idle", "ready", "walk", "run", "attack", "block"]:
		for at: float in [0.0, 0.25, 0.5, 0.75]:
			var n := skirt_clip(body, c, at)
			if n > worst[0]:
				worst = [n, "%s %d%%" % [c, roundi(at * 100.0)]]
	return worst


## Where the pauldrons sit at `at` of `clip`: for each side the centre of its plates against that side's shoulder joint
## (the upper arm's head), in metres: [largest sideways/forward offset, lowest height above the joint].
static func pauldron_fit(body: ClassBody, clip: String, at: float) -> Vector2:
	var p := posed(body, clip, at)
	if not p.has("shoulders"):
		return Vector2(-1, -1)
	var skel := body.hands.get_skeleton()
	var joints: Array[Vector3] = []
	for b: String in ["L_Upperarm", "R_Upperarm"]:
		joints.append(skel.get_bone_global_pose(skel.find_bone(b)).origin)
	var sums: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var counts := [0, 0]
	for verts: PackedVector3Array in p.shoulders.posed:
		for q in verts:
			var i := 0 if q.distance_to(joints[0]) < q.distance_to(joints[1]) else 1
			sums[i] += q
			counts[i] += 1
	var off := 0.0
	var up := 9.0
	for i in 2:
		var c := sums[i] / maxi(1, counts[i])
		off = maxf(off, Vector2(c.x - joints[i].x, c.z - joints[i].z).length())
		up = minf(up, c.y - joints[i].y)
	return Vector2(off, up)


## How far round the upper arm the pauldron plates go at `at` of `clip`: of twelve 30° sectors round the arm, between
## 4 and 14 cm below the shoulder joint, the number holding steel (the side with fewer).
static func pauldron_wrap(body: ClassBody, clip: String, at: float) -> int:
	var p := posed(body, clip, at)
	if not p.has("shoulders"):
		return 0
	var skel := body.hands.get_skeleton()
	var fewest := 12
	for side: String in ["L", "R"]:
		var sh := skel.get_bone_global_pose(skel.find_bone(side + "_Upperarm")).origin
		var el := skel.get_bone_global_pose(skel.find_bone(side + "_Forearm")).origin
		var d := (el - sh).normalized()
		var u := d.cross(Vector3.FORWARD).normalized()
		var v := d.cross(u)
		var seen := {}
		for verts: PackedVector3Array in p.shoulders.posed:
			for q in verts:
				var along := (q - sh).dot(d)
				var off := q - sh - d * along
				if along < 0.04 or along > 0.14 or off.length() > 0.12:
					continue
				seen[posmod(floori(rad_to_deg(atan2(off.dot(v), off.dot(u))) / 30.0), 12)] = true
		fewest = mini(fewest, seen.size())
	return fewest


## Where `node` is in skeleton space with the bones as posed now (it hangs from a bone through a BoneAttachment3D).
static func posed_frame(skel: Skeleton3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and not (n is BoneAttachment3D):
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	if n == null:
		return t
	return skel.get_bone_global_pose(skel.find_bone((n as BoneAttachment3D).bone_name)) * t


## How many 1 cm cells of the held props are inside the body at `at` of `clip`: the props' surfaces sampled every 1.5 cm,
## each point tested against the nearest piece of the body's surface (inside if behind it by more than 3 mm). The hands
## are left out (they hold the handles), so is the prop within PropGuard.NEAR of the palm (the handle in the fist), and
## so is the body 6 cm or more under the surface (never reached).
## Returns [points, "slot of the body hit most"].
static var debug_points = null  ## Set to [] to collect the points prop_clip finds inside (for probes).


static func prop_clip(body: ClassBody, clip: String, at: float) -> Array:
	# With the arms as the PropGuard leaves them (the checks pose the skeleton without drawing it, so no modifier runs).
	var p := posed(body, clip, at, true)
	var skel := body.hands.get_skeleton()
	# The body's surface: triangle centres and normals in 3 cm cells.
	var cells := {}
	for slot: String in p:
		if slot.begins_with("hand_"):
			continue
		var e: Dictionary = p[slot]
		for s in e.posed.size():
			var pos: PackedVector3Array = e.posed[s]
			var idx: PackedInt32Array = e.index[s]
			for k in range(0, idx.size() - 2, 3):
				var a := pos[idx[k]]
				var b := pos[idx[k + 1]]
				var c := pos[idx[k + 2]]
				var nrm := (b - a).cross(c - a)
				if nrm.length_squared() < 1e-12:
					continue
				# Godot's front faces wind clockwise: the outward normal is (c - a) x (b - a).
				var mid := (a + b + c) / 3.0
				var key := Vector3i((mid / 0.03).floor())
				if not cells.has(key):
					cells[key] = []
				cells[key].append([mid, -nrm.normalized(), slot])
	var seen := {}
	var by_slot := {}
	for g: Node3D in [body._grip, body._left_grip]:
		if g == null or not g.visible:
			continue
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree() or mi.mesh == null or PropGuard._dying(mi, g):
				continue  # (A prop just swapped for another is freed at the end of the frame.)
			var to_skel := posed_frame(skel, mi)
			var palm := posed_frame(skel, g.get_parent() as Node3D).origin
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx = arr[Mesh.ARRAY_INDEX]
				var tris := PackedInt32Array(idx) if idx != null else PackedInt32Array(range(verts.size()))
				for k in range(0, tris.size() - 2, 3):
					var a := to_skel * verts[tris[k]]
					var b := to_skel * verts[tris[k + 1]]
					var c := to_skel * verts[tris[k + 2]]
					var n := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.015))
					for u in n + 1:
						for v in n + 1 - u:
							var q := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
							if q.distance_to(palm) < PropGuard.NEAR:
								continue  # The handle in the fist.
							var best := 0.06
							var hit: Array = []
							var key := Vector3i((q / 0.03).floor())
							for dx in range(-2, 3):
								for dy in range(-2, 3):
									for dz in range(-2, 3):
										for f: Array in cells.get(key + Vector3i(dx, dy, dz), []):
											var d := q.distance_to(f[0])
											if d < best:
												best = d
												hit = f
							var cell := Vector3i((q / 0.01).floor())
							if not seen.has(cell) and not hit.is_empty() and (q - hit[0]).dot(hit[1]) < -0.003:
								seen[cell] = true
								by_slot[hit[2]] = by_slot.get(hit[2], 0) + 1
								if debug_points is Array:
									debug_points.append(q)
	var most := ""
	for s: String in by_slot:
		if most == "" or by_slot[s] > by_slot[most]:
			most = s
	return [seen.size(), most]


## The worst prop_clip over `clips` ([clip, fraction] pairs): [cells, "clip fraction%", body slot].
static func worst_prop_clip(body: ClassBody, clips: Array) -> Array:
	var worst := [0, "", ""]
	for c: Array in clips:
		var r := prop_clip(body, c[0], c[1])
		if r[0] > worst[0] or worst[1] == "":
			worst = [r[0], "%s %d%%" % [c[0], roundi(c[1] * 100.0)], r[1]]
	return worst


## How high a slot's surface (of one material, or all for "") reaches standing, in metres.
static func top_of(body: ClassBody, slot: String, mat := "") -> float:
	var p := posed(body, "idle", 0.0)
	var top := -INF
	if not p.has(slot):
		return top
	var e: Dictionary = p[slot]
	for s in e.posed.size():
		if mat != "" and e.material[s] != mat:
			continue
		for v: Vector3 in e.posed[s]:
			top = maxf(top, v.y)
	return top


## How wide the hole in the top of a slot is standing (a hood or a cap; 0 = closed): among its points within 1.5 cm
## of its top, the nearest one to their middle seen from above. A closed top has a point there; a ring round a hole
## does not.
static func top_gap(body: ClassBody, slot: String) -> float:
	var p := posed(body, "idle", 0.0)
	if not p.has(slot):
		return INF
	var e: Dictionary = p[slot]
	var pts: Array[Vector3] = []
	var top := top_of(body, slot)
	for s in e.posed.size():
		for v: Vector3 in e.posed[s]:
			if v.y > top - 0.015:
				pts.append(v)
	var mid := Vector2.ZERO
	for v in pts:
		mid += Vector2(v.x, v.z)
	mid /= maxi(1, pts.size())
	var gap := INF
	for v in pts:
		gap = minf(gap, Vector2(v.x, v.z).distance_to(mid))
	return gap


## The body's surface for inside tests: triangle centres and outward normals of the posed slots `slots` in 3 cm cells.
static func surface_cells(p: Dictionary, slots: Array) -> Dictionary:
	var cells := {}
	for slot: String in p:
		if slot not in slots:
			continue
		var e: Dictionary = p[slot]
		for s in e.posed.size():
			var pos: PackedVector3Array = e.posed[s]
			var idx: PackedInt32Array = e.index[s]
			for k in range(0, idx.size() - 2, 3):
				var a := pos[idx[k]]
				var b := pos[idx[k + 1]]
				var c := pos[idx[k + 2]]
				var nrm := (b - a).cross(c - a)
				if nrm.length_squared() < 1e-12:
					continue
				var mid := (a + b + c) / 3.0
				var key := Vector3i((mid / 0.03).floor())
				if not cells.has(key):
					cells[key] = []
				cells[key].append([mid, -nrm.normalized(), slot])
	return cells


## Whether q lies behind the nearest piece of `cells` (within 6 cm) by more than `depth`.
static func behind(cells: Dictionary, q: Vector3, depth := 0.003) -> bool:
	var best := 0.06
	var hit: Array = []
	var key := Vector3i((q / 0.03).floor())
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			for dz in range(-2, 3):
				for f: Array in cells.get(key + Vector3i(dx, dy, dz), []):
					var d := q.distance_to(f[0])
					if d < best:
						best = d
						hit = f
	return not hit.is_empty() and (q - hit[0]).dot(hit[1]) < -depth


const SHOULDER_ZONE := 0.07  ## arm_clip counts the arm only this far down it from the shoulder joint (m).


## How many points of the arms (upper arms and forearms, sleeves included) are inside the trunk (torso and
## belt) at `at` of `clip`, by more than 5 mm; every vertex is tested, in 1 cm cells, from SHOULDER_ZONE down the
## arm from the shoulder joint and away from the collarbone. Returns [cells, arm slot hit most].
static func arm_clip(body: ClassBody, clip: String, at: float) -> Array:
	var p := posed(body, clip, at, true)
	# Not the collar or capelet: it lies over the top of the arm on purpose.
	var cells := surface_cells(p, ["torso", "belt"])
	var skel := body.hands.get_skeleton()
	var seen := {}
	var by := {}
	for slot: String in ["arm_L", "arm_R", "forearm_L", "forearm_R"]:
		if not p.has(slot):
			continue
		var joint := skel.get_bone_global_pose(skel.find_bone(slot.right(1) + "_Upperarm")).origin
		var clav := skel.get_bone_global_pose(skel.find_bone(slot.right(1) + "_Clavicle")).origin
		var down := (skel.get_bone_global_pose(skel.find_bone(slot.right(1) + "_Forearm")).origin - joint).normalized()
		var e: Dictionary = p[slot]
		for s in e.posed.size():
			for q: Vector3 in e.posed[s]:
				# The shoulder piece starts inside the body at the collarbone on purpose: neither the arm's first
				# SHOULDER_ZONE nor the cap round the collarbone counts.
				if (q - joint).dot(down) < SHOULDER_ZONE \
						or q.distance_to(Geometry3D.get_closest_point_to_segment(q, clav, joint)) < SHOULDER_ZONE + 0.02:
					continue
				var cell := Vector3i((q / 0.01).floor())
				if not seen.has(cell) and behind(cells, q, 0.005):
					seen[cell] = true
					by[slot] = by.get(slot, 0) + 1
	var most := ""
	for s: String in by:
		if most == "" or by[s] > by[most]:
			most = s
	return [seen.size(), most]


## Rays from the middle of the head (8 cm above the Head bone) forward at the elevations `ups` (degrees above level),
## each also 2° to either side; returns for each elevation how many of its three rays pass through `slot` without
## hitting it (standing). The archer's hood had a slit up the front that the top test did not see.
static func rays_through(body: ClassBody, slot: String, ups: Array) -> Array:
	var p := posed(body, "idle", 0.0)
	var skel := body.hands.get_skeleton()
	var from := skel.get_bone_global_pose(skel.find_bone("Head")).origin + Vector3(0, 0.08, 0)
	var tris := PackedVector3Array()
	if p.has(slot):
		var e: Dictionary = p[slot]
		for s in e.posed.size():
			var pos: PackedVector3Array = e.posed[s]
			for k: int in e.index[s]:
				tris.append(pos[k])
	var out := []
	for up: float in ups:
		var miss := 0
		for side: float in [-2.0, 0.0, 2.0]:
			var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -deg_to_rad(up)).rotated(Vector3.UP, deg_to_rad(side))
			var hit := false
			for k in range(0, tris.size() - 2, 3):
				if Geometry3D.ray_intersects_triangle(from, dir, tris[k], tris[k + 1], tris[k + 2]) != null:
					hit = true
					break
			if not hit:
				miss += 1
		out.append(miss)
	return out
