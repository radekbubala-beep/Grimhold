class_name ModelChecks

const BELT_LOW := 0.995  ## Bottom of the belt at rest (m): above it the belt hides the cloth and the trousers.
## Measurements of a class model in its animations, for the test range and the tests. The body is skinned on the CPU
## (the same bones and weights as the graphics card), at one frame of a clip.


## Every vertex of the model's own slots posed at `at` (0..1) of `clip`, in skeleton space: slot -> {"rest", "posed",
## "index", "material"} with one surface per entry of the arrays.
static func posed(body: ClassBody, clip: String, at: float) -> Dictionary:
	var out := {}
	if body.anim == null or not body.anim.has_animation(clip):
		return out
	body.anim.play(clip)
	body.anim.seek(body.anim.current_animation_length * at, true)
	body.anim.pause()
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
