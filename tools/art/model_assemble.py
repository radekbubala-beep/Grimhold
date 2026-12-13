"""Step 2 of a class model: the rigged body from Tripo, its animations and the props in its hands, as one GLB for Godot.

blender -b --factory-startup -P tools/art/model_assemble.py -- tools/art/classes/<class>.json [preview_dir]
The work folder (from the class file) holds rigged.glb (Tripo rig), clips/<name>.glb (Tripo retargets, skeleton only)
and prep/body.glb plus one GLB per prop (from model_prep.py). The skin weights of Tripo's rigged body move over to the
clean prep body, so a fixed body needs no new rig. The model is scaled to the class height, faces -Y in Blender (+Z in
Godot) and stands on z = 0. Animations keep the clip names of the class file; the props go where its "hold" list says.
With preview_dir it also renders a few frames of every animation there, to check the grip.
"""
import bpy, bmesh, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree

a = sys.argv[sys.argv.index("--") + 1:]
CFG = json.load(open(a[0], encoding="utf-8"))
WORK, OUT = CFG["work"], CFG["model"]
PREVIEW = a[1] if len(a) > 1 else ""
HEIGHT = CFG.get("height", 1.8)
CLIPS = CFG.get("clips", ["idle", "walk", "run", "attack", "block", "down", "show"])
LOOPS = CFG.get("loops", ["idle", "walk", "run", "block"])  # Cycles: stay in place, so the game moves the body.
SOURCE = CFG.get("clip_source", {})  # Clip name -> file in clips/ when they differ.

bpy.ops.wm.read_factory_settings(use_empty=True)


def imported(path):
	before = set(bpy.data.objects)
	bpy.ops.import_scene.gltf(filepath=path)
	return [o for o in bpy.data.objects if o not in before]


# --- Body ----------------------------------------------------------------------------
# Tripo's rig gives the skeleton and the skin weights. The mesh it was rigged on is replaced with the closed body from
# model_prep.py (prep/body.glb), which takes the weights of the nearest point of Tripo's mesh, so it needs no new rig.
objs = imported(os.path.join(WORK, "rigged.glb"))
arm = next(o for o in objs if o.type == "ARMATURE")
for o in objs:
	if o.type == "MESH" and o.parent != arm:
		bpy.data.objects.remove(o)  # Tripo adds a stray sphere next to the model.
rigged = [o for o in arm.children if o.type == "MESH"]
root = arm.parent
bpy.context.view_layer.update()
zs = [(o.matrix_world @ v.co).z for o in rigged for v in o.data.vertices]
k = HEIGHT / (max(zs) - min(zs))
root.scale = (k, k, k)
root.location.z -= min(zs) * k
bpy.context.view_layer.update()
print("SCALE", round(k, 3))
arm.data.pose_position = "REST"
bpy.context.view_layer.update()

# One copy of Tripo's mesh in world space, the source of the weights.
src = bpy.data.objects.new("weights_src", bpy.data.meshes.new("weights_src"))
bpy.context.scene.collection.objects.link(src)
bm = bmesh.new()
for o in rigged:
	part = bmesh.new()
	part.from_mesh(o.data)
	part.transform(o.matrix_world)
	groups = {g.index: g.name for g in o.vertex_groups}
	dl = part.verts.layers.deform.verify()
	tmp = bpy.data.meshes.new("tmp")
	part.to_mesh(tmp)
	part.free()
	for name in groups.values():
		if name not in src.vertex_groups:
			src.vertex_groups.new(name=name)
	base = len(bm.verts)
	bm.from_mesh(tmp)
	bm.verts.ensure_lookup_table()
	dl2 = bm.verts.layers.deform.verify()
	for v in tmp.vertices:
		bv = bm.verts[base + v.index]
		bv[dl2].clear()
		for g in v.groups:
			bv[dl2][src.vertex_groups[groups[g.group]].index] = g.weight
	bpy.data.meshes.remove(tmp)
bm.to_mesh(src.data)
bm.free()

body = next(o for o in imported(os.path.join(WORK, "prep", "body.glb")) if o.type == "MESH")
body.name = CFG["name"]
body.matrix_world = Matrix.Identity(4)
# Line the body up with Tripo's mesh: the median offset to its nearest points (Tripo may move the model a little).
tree = KDTree(len(src.data.vertices))
for i, v in enumerate(src.data.vertices):
	tree.insert(v.co, i)
tree.balance()
# The prep body may be mirrored (model_prep.py): then one half is Tripo's own geometry and the other a copy. Only the
# kept half lines up with Tripo's mesh and takes weights from it.
MIRROR = CFG.get("mirror")
xs = [v.co.x for v in body.data.vertices]
mid_x = (min(xs) + max(xs)) / 2
SIDE = -1 if MIRROR == "-X" else 1  # Sign of x on the kept side.


def is_kept(x):
	return not MIRROR or (x - mid_x) * SIDE >= 0


kept = [v for v in body.data.vertices if is_kept(v.co.x)]
for _ in range(3):
	offs = np.array([tree.find(body.matrix_world @ v.co)[0] - body.matrix_world @ v.co for v in kept[::7]])
	body.matrix_world.translation += Vector(np.median(offs, axis=0))
	bpy.context.view_layer.update()
gaps = np.array([tree.find(body.matrix_world @ v.co)[2] for v in body.data.vertices])
print("BODY offset", [round(x, 4) for x in body.matrix_world.translation], "gap to Tripo mesh mm: median",
	round(float(np.median(gaps)) * 1000, 2), "p99", round(float(np.percentile(gaps, 99)) * 1000, 1))

for g in src.vertex_groups:
	body.vertex_groups.new(name=g.name)
dt = body.modifiers.new("weights", "DATA_TRANSFER")
dt.object = src
dt.use_vert_data = True
dt.data_types_verts = {"VGROUP_WEIGHTS"}
dt.vert_mapping = "POLYINTERP_NEAREST"
dt.layers_vgroup_select_src = "ALL"
dt.layers_vgroup_select_dst = "NAME"
with bpy.context.temp_override(object=body, active_object=body):
	bpy.ops.object.modifier_apply(modifier="weights")
	bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
	bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def swap_side(name):
	return "R_" + name[2:] if name.startswith("L_") else "L_" + name[2:] if name.startswith("R_") else name


# Mirror the weights: each +X vertex takes the weights of its twin on the kept side, left and right bones swapped, so
# both sides bend alike.
names = {g.index: g.name for g in body.vertex_groups}
index = {g.name: g.index for g in body.vertex_groups}
# Plain copies first: editing vertex groups invalidates references to the mesh's vertices.
pos = [v.co.copy() for v in body.data.vertices]
weights = [{names[g.group]: g.weight for g in v.groups if g.weight > 0} for v in body.data.vertices]
kept = [i for i, p in enumerate(pos) if is_kept(p.x)]
twins = KDTree(len(kept))
for n, i in enumerate(kept):
	twins.insert(pos[i], n)
twins.balance()
for i, p in enumerate(pos):
	if MIRROR and (p.x - mid_x) * SIDE < -1e-5:
		_, n, _ = twins.find(Vector((2 * mid_x - p.x, p.y, p.z)))
		weights[i] = {swap_side(k): w for k, w in weights[kept[n]].items()}
# Cloth held by both legs at once (the tails of the tabard between them) stretches into a web when the legs part: the
# share both legs pull alike goes to the pelvis instead, so it hangs from the hips.
LEGS = ("Thigh", "Calf", "Foot", "ToeBase", "KneeShareBone")
moved = 0
for ws in weights:
	left = sum(w for k, w in ws.items() if k.startswith("L_") and any(x in k for x in LEGS))
	right = sum(w for k, w in ws.items() if k.startswith("R_") and any(x in k for x in LEGS))
	shared = min(left, right)
	if shared > 0.02:
		for bone in list(ws):
			if bone[:2] in ("L_", "R_") and any(x in bone for x in LEGS):
				ws[bone] *= 1 - shared / (left if bone.startswith("L_") else right)
		ws["Pelvis"] = ws.get("Pelvis", 0) + 2 * shared
		moved += 1
# Loose cloth hanging away from the leg (the side tails and the back of the tabard) followed the thigh and flared out
# sideways when the legs part. Past the leg's own surface its leg weight fades out into the pelvis: 0 at LOOSE_NEAR from
# the bone, all of it at LOOSE_FAR, so the cloth hangs from the hips like a skirt.
LOOSE_NEAR, LOOSE_FAR = CFG.get("loose_cloth", [0.15, 0.21])
# Plates around the knee lie as far from the bone as the cloth does: only what hangs well above the knee is cloth.
LOOSE_ABOVE_KNEE = CFG.get("loose_above_knee", 0.12)
bm_w = body.matrix_world
thighs = [(arm.matrix_world @ arm.data.bones[s + "_Thigh"].head_local, arm.matrix_world @ arm.data.bones[s + "_Calf"].head_local)
	for s in ("L", "R")]


def off_leg(p):
	d = 9.0
	for a, b in thighs:
		t = max(0.0, min(1.0, (p - a).dot(b - a) / (b - a).length_squared))
		d = min(d, (p - a.lerp(b, t)).length)
	return d


loosened = 0
loose = set()  # Cloth that fades from the leg into the pelvis: sharpening below must keep that fade.
for i, ws in enumerate(weights):
	p = bm_w @ pos[i]
	f = (off_leg(p) - LOOSE_NEAR) / (LOOSE_FAR - LOOSE_NEAR)
	if f <= 0 or p.z < thighs[0][1].z + LOOSE_ABOVE_KNEE:
		continue
	f = min(1.0, f)
	leg = sum(w for b, w in ws.items() if any(x in b for x in LEGS))
	if leg < 0.02:
		continue
	for b in list(ws):
		if any(x in b for x in LEGS):
			ws[b] *= 1 - f
	ws["Pelvis"] = ws.get("Pelvis", 0) + leg * f
	loosened += 1
	loose.add(i)
print("WEIGHTS loose cloth hung from the pelvis", loosened)
# The back of the tabard lies right in that fade band (0.16-0.19 from the thigh bones), so each of its vertices took a
# different mix of thigh and pelvis and the panel buckled into kinks and bellies when the legs moved. Cloth behind the
# legs gets the weights of a skirt instead: from the pelvis at the hips, the share of the thigh on its own side growing
# smoothly towards the hem (SKIRT_MAX there), the two sides blending across the middle. It eases in from the legs' own
# weights at the back of the thigh, so the seat and the panel do not part.
SKIRT = CFG.get("skirt", {})
skirted = 0
skirt_f = {}
mid_legs = (thighs[0][0].x + thighs[1][0].x) / 2
left_side = 1.0 if thighs[0][0].x > mid_legs else -1.0  # thighs[0] is L_.
top = (thighs[0][0].z + thighs[1][0].z) / 2
if SKIRT:
	mid_legs = (thighs[0][0].x + thighs[1][0].x) / 2
	left_side = 1.0 if thighs[0][0].x > mid_legs else -1.0  # thighs[0] is L_.
	top = (thighs[0][0].z + thighs[1][0].z) / 2
	hem, most, behind = SKIRT["hem"], SKIRT.get("max", 0.5), SKIRT.get("behind", 0.1)
	near, far = SKIRT.get("off_leg", [0.12, 0.15])
	back = 1.0 if SKIRT.get("back", "+Y") == "+Y" else -1.0
	for i, ws in enumerate(weights):
		p = bm_w @ pos[i]
		if (p.y - thighs[0][0].y) * back < behind or p.z > top or p.z < hem - 0.05:
			continue
		f = max(0.0, min(1.0, (off_leg(p) - near) / (far - near)))
		f *= max(0.0, min(1.0, ((p.y - thighs[0][0].y) * back - behind) / 0.03))
		if f <= 0:
			continue
		h = max(0.0, min(1.0, (top - p.z) / (top - hem)))
		leg = most * h * h * (3 - 2 * h)
		u = max(0.0, min(1.0, ((p.x - mid_legs) * left_side + 0.1) / 0.2))
		u = u * u * (3 - 2 * u)
		skirt = {"Pelvis": 1 - leg, "L_Thigh": leg * u, "R_Thigh": leg * (1 - u)}
		new = {b: w * (1 - f) for b, w in ws.items()}
		for b, w in skirt.items():
			new[b] = new.get(b, 0) + w * f
		weights[i] = {b: w for b, w in new.items() if w > 1e-4}
		loose.add(i)
		skirt_f[i] = 1.0
		skirted += 1
print("WEIGHTS cloth behind the legs hung as a skirt", skirted)
# Tripo blends two bones over a wide band, which suits skin but not plate: in a lunge the thigh and knee plates are
# pulled half by one bone and half by the next and crumple into each other. Raising each leg weight to a power and
# scaling them back to their sum leaves a vertex with its strongest leg bone, so a plate moves as one piece and the bend
# stays in a narrow band at the joint itself. Only the leg bones of a vertex are sharpened against each other: its
# pelvis share stays as it is, else the cloth between the legs went wholly to one thigh or the other and tore apart in
# a V when the legs parted, and the top of the inner thigh broke into shards at the crotch.
SHARPEN = CFG.get("sharpen_legs", 6.0)
SHARP_TOP = (thighs[0][0].z + thighs[1][0].z) / 2 + CFG.get("sharpen_above_hip", 0.08)
sharpened = 0
if SHARPEN > 1:
	for i, ws in enumerate(weights):
		if (bm_w @ pos[i]).z > SHARP_TOP or i in loose:
			continue
		legs = {b: w for b, w in ws.items() if any(x in b for x in LEGS)}
		if len(legs) < 2:
			continue
		total = sum(legs.values())
		raised = {b: w ** SHARPEN for b, w in legs.items()}
		s = sum(raised.values())
		for b, w in raised.items():
			if w * total / s > 1e-4:
				ws[b] = w * total / s
			else:
				del ws[b]
		sharpened += 1
print("WEIGHTS sharpened below the hips", sharpened, "power", SHARPEN)
# Tripo's weights change abruptly around the shoulder, so the armpit crumples into folds and spikes when the arm comes
# down or forward. The weights near each shoulder joint are smoothed over the surface (copies of a vertex along UV seams
# count as one), fading out towards the edge of the region, like a skin that stretches.
SHOULDER_R = CFG.get("shoulder_smooth", 0.16)
joints = [arm.matrix_world @ arm.data.bones[s + "_Upperarm"].head_local for s in ("L", "R")]
near = {}
for i, p in enumerate(pos):
	d = min((bm_w @ p - j).length for j in joints)
	if d < SHOULDER_R:
		near[i] = 1 - d / SHOULDER_R
same = {}
for i, p in enumerate(pos):
	same.setdefault((round(p.x, 5), round(p.y, 5), round(p.z, 5)), []).append(i)
edges = [tuple(e.vertices) for e in body.data.edges]


def smooth_weights(near, repeat):
	"""Averages the weights of the vertices in near ({vertex: strength 0-1}) with their neighbours over the surface,
	repeat times; copies of a vertex along UV seams count as one."""
	nbr = {i: set() for i in near}
	for a, b in edges:
		if a in nbr:
			nbr[a].add(b)
		if b in nbr:
			nbr[b].add(a)
	for i in near:
		for j in same[(round(pos[i].x, 5), round(pos[i].y, 5), round(pos[i].z, 5))]:
			nbr[i] |= {k for k in (nbr.get(j) or ())}
		nbr[i].discard(i)
	for _ in range(repeat):
		new_w = {}
		for i, f in near.items():
			ring = [weights[j] for j in nbr[i]]
			if not ring:
				continue
			avg = {}
			for ws in ring:
				for bone, w in ws.items():
					avg[bone] = avg.get(bone, 0) + w / len(ring)
			k = 0.5 * min(1.0, 2 * f)
			mixed = {bone: weights[i].get(bone, 0) * (1 - k) + avg.get(bone, 0) * k for bone in set(avg) | set(weights[i])}
			new_w[i] = {bone: w for bone, w in mixed.items() if w > 1e-4}
		for i, ws in new_w.items():
			weights[i] = ws


smooth_weights(near, CFG.get("shoulder_repeat", 10))
print("WEIGHTS smoothed around the shoulders", len(near))
# The skirt's weights are smoothed along the cloth too, so where it eases in from the legs' own weights no vertex
# lags behind its neighbours and the panel stays one smooth sheet.
if skirt_f:
	smooth_weights(skirt_f, SKIRT.get("smooth", 12))
	print("WEIGHTS skirt smoothed along the cloth", len(skirt_f))
copied = [i for i, p in enumerate(pos) if MIRROR and (p.x - mid_x) * SIDE < -1e-5]
all_ids = list(range(len(pos)))
for g in body.vertex_groups:
	g.remove(all_ids)
for i, ws in enumerate(weights):
	for bone, w in ws.items():
		body.vertex_groups[index[bone]].add([i], w, "REPLACE")
print("WEIGHTS mirrored", len(copied), "verts; cloth between the legs moved to the pelvis", moved)
with bpy.context.temp_override(object=body, active_object=body):
	bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
	bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
keep = body.matrix_world.copy()
body.parent = arm
body.matrix_world = keep
body.modifiers.new("armature", "ARMATURE").object = arm
for o in rigged + [src]:
	bpy.data.objects.remove(o)
meshes = [body]
arm.data.pose_position = "POSE"
bpy.context.view_layer.update()

# --- Animations ----------------------------------------------------------------------
if arm.animation_data is None:
	arm.animation_data_create()
for name in CLIPS:
	path = os.path.join(WORK, "clips", SOURCE.get(name, name) + ".glb")
	if not os.path.exists(path):
		continue
	new = imported(path)
	src = next((o for o in new if o.type == "ARMATURE" and o.animation_data and o.animation_data.action), None)
	if src is None:
		print("NO ACTION in", name)
	else:
		act = src.animation_data.action
		act.name = name
		act.use_fake_user = True
		print("ACTION", name, [round(x, 2) for x in act.frame_range])
	for o in new:
		bpy.data.objects.remove(o)


def channels(act):
	"""F-curves of an action (Blender 4.4+ keeps them in layered slots)."""
	if hasattr(act, "fcurves") and len(act.fcurves):
		return list(act.fcurves)
	out = []
	for layer in getattr(act, "layers", []):
		for strip in layer.strips:
			for bag in strip.channelbags:
				out.extend(bag.fcurves)
	return out


fps = bpy.context.scene.render.fps
for name in LOOPS:
	act = bpy.data.actions.get(name)
	if act is None:
		continue
	for fc in channels(act):
		if not (fc.data_path.endswith("location") and ('"Hip"' in fc.data_path or '"BoneRoot"' in fc.data_path)):
			continue
		kps = fc.keyframe_points
		if len(kps) < 2:
			continue
		# Take out the drift from the first to the last key, keep the swing around it: the loop closes and stays in place.
		x0, y0 = kps[0].co
		x1, y1 = kps[-1].co
		if fc.array_index == 2:
			print("SPEED", name, round(abs(y1 - y0) * k / ((x1 - x0) / fps), 2), "m/s")
		for kp in kps:
			d = y0 + (y1 - y0) * (kp.co.x - x0) / (x1 - x0)
			kp.co.y -= d - y0
			kp.handle_left.y -= d - y0
			kp.handle_right.y -= d - y0



# Tripo's clips let the soles sink into the ground (up to 7 cm in idle). The hips are moved up or down in every frame so
# that the lowest point of the feet is on z = 0. Clips with both feet in the air (run) get one shift for the whole clip,
# so the jumps stay. Lying down (down) puts the lowest point of the whole body on the ground.
AIRBORNE = set(CFG.get("airborne", ["run"]))
LYING = set(CFG.get("lying", ["down"]))
group_of = {g.index: g.name for g in body.vertex_groups}
feet = [v.index for v in body.data.vertices if any(group_of[g.group].endswith(("_Foot", "_ToeBase")) and g.weight > 0.3 for g in v.groups)]
hip = arm.pose.bones["Hip"]


def lowest(ids):
	ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
	me = ev.to_mesh()
	co = np.empty(len(me.vertices) * 3)
	me.vertices.foreach_get("co", co)
	ev.to_mesh_clear()
	z = (np.array(ev.matrix_world) @ np.c_[co.reshape(-1, 3), np.ones(len(co) // 3)].T)[2]
	return float(z[ids].min() if ids is not None else z.min())


def hip_to_world():
	"""World movement per unit of the hip's location channels in the current frame."""
	par = hip.parent
	rest = hip.bone.matrix_local if par is None else par.matrix @ par.bone.matrix_local.inverted() @ hip.bone.matrix_local
	return (arm.matrix_world @ rest).to_3x3()


scene = bpy.context.scene
for act in list(bpy.data.actions):
	if act.name not in CLIPS:
		continue
	arm.animation_data.action = act
	if getattr(act, "slots", None):
		arm.animation_data.action_slot = act.slots[0]
	f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
	ids = None if act.name in LYING else feet
	low, loc, conv = {}, {}, {}
	for f in range(f0, f1 + 1):
		scene.frame_set(f)
		low[f] = lowest(ids)
		loc[f] = hip.location.copy()
		conv[f] = hip_to_world().inverted()
	if act.name in AIRBORNE:
		shift = {f: -min(low.values()) for f in low}
	else:
		shift = {f: -low[f] for f in low}
	for fc in [c for c in channels(act) if c.data_path == 'pose.bones["Hip"].location']:
		fc.keyframe_points.clear()
	for f in low:
		hip.location = loc[f] + conv[f] @ Vector((0, 0, shift[f]))
		hip.keyframe_insert("location", frame=f)
	print("GROUND", act.name, "soles were %.3f .. %.3f m" % (min(low.values()), max(low.values())))
scene.frame_set(0)

# --- Props in the hands ---------------------------------------------------------------
arm.data.pose_position = "REST"
bpy.context.view_layer.update()


def bone_world(name):
	b = arm.data.bones[name]
	return arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local


def axes(obj):
	"""Centre and principal axes (longest first) of a mesh in world space."""
	pts = np.array([obj.matrix_world @ v.co for v in obj.data.vertices])
	c = pts.mean(axis=0)
	_, _, vt = np.linalg.svd(pts - c, full_matrices=False)
	return Vector(c), [Vector(vt[i]) for i in range(3)], pts


def attach(obj, bone, world):
	obj.matrix_world = world
	bpy.context.view_layer.update()
	keep = obj.matrix_world.copy()
	obj.parent = arm
	obj.parent_type = "BONE"
	obj.parent_bone = bone
	bpy.context.view_layer.update()
	obj.matrix_world = keep


def frame(x, y, z, origin):
	m = Matrix((x, y, z)).transposed().to_4x4()
	m.translation = origin
	return m


def hold_blade(obj, side, tilt, roll):
	"""A bladed weapon from model_prep.py (along +X, pommel at x = 0, crossguard along Y) in the fist: the hand closes
	just under the guard. In a fist the grip runs from the little finger to the index finger, slanting across the palm,
	so the blade leaves on the index side, tilted towards the knuckles (tilt) and the back of the hand (roll); its edges
	point where the knuckles point. For the warrior's sword 40/8 degrees were picked by measuring, over every frame of
	every animation, how much of the blade comes within 3 cm of the body: 11 samples out of ~1600, a grip straight
	across the fist 129."""
	pts = np.array([v.co for v in obj.data.vertices])
	xs = pts[:, 0]
	bins = np.linspace(0, xs.max(), 61)
	reach = [np.abs(pts[(xs >= bins[i]) & (xs <= bins[i + 1]), 1]).max(initial=0) for i in range(60)]
	guard = float(bins[int(np.argmax(reach))])
	grip = Vector((guard * 0.55, 0, 0))
	print("BLADE", obj.name, "guard at", round(guard, 3), "grip at", round(grip.x, 3))
	hand = bone_world(side + "_Hand")[0]
	mid = bone_world(side + "_Mid1")[0]
	across = (bone_world(side + "_Index1")[0] - bone_world(side + "_Pinky1")[0]).normalized()  # Little finger -> index.
	knuckle = mid - hand
	knuckle = (knuckle - across * knuckle.dot(across)).normalized()
	palm_n = across.cross(knuckle)  # Out of the palm.
	if palm_n.dot(bone_world(side + "_Thumb1")[0] - hand) < 0:
		palm_n = -palm_n
	t, r = math.radians(tilt), math.radians(roll)
	blade_dir = (across * math.cos(t) + knuckle * math.sin(t)).normalized()
	blade_dir = (blade_dir * math.cos(r) - palm_n * math.sin(r)).normalized()
	edge = (knuckle - blade_dir * knuckle.dot(blade_dir)).normalized()
	palm = hand.lerp(mid, 0.55) + palm_n * 0.015
	src = frame(Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)), grip)
	dst = frame(blade_dir, edge, blade_dir.cross(edge), palm)
	attach(obj, side + "_Hand", dst @ src.inverted() @ obj.matrix_world)


def hold_arm_shield(obj, side):
	"""A shield strapped to the outer side of the forearm, the boss facing out."""
	c, (s1, s2, normal), pts = axes(obj)
	depth = (pts - np.array(c)) @ np.array(normal)
	if abs(depth.max()) < abs(depth.min()):
		normal = -normal  # Point to the boss side.
	fore, _ = bone_world(side + "_Forearm")
	wrist = bone_world(side + "_Hand")[0]
	along_arm = (wrist - fore).normalized()
	lmid = bone_world(side + "_Mid1")[0]
	lthumb = bone_world(side + "_Thumb1")[0]
	palm_n = (lmid - wrist).cross(lthumb - wrist).normalized()  # Out of the back of the hand.
	if palm_n.z < 0:
		palm_n = -palm_n
	out = (palm_n - along_arm * palm_n.dot(along_arm)).normalized()
	centre = fore.lerp(wrist, 0.45)
	src = frame(s1, normal.cross(s1), normal, c)
	dst = frame(along_arm, out.cross(along_arm), out, centre + out * 0.05)
	attach(obj, side + "_Forearm", dst @ src.inverted() @ obj.matrix_world)


props = []
for h in CFG.get("hold", []):
	obj = next(o for o in imported(os.path.join(WORK, "prep", h["prop"] + ".glb")) if o.type == "MESH")
	obj.name = h["prop"]
	if h["kind"] == "blade":
		hold_blade(obj, h.get("side", "R"), h.get("tilt", 40), h.get("roll", 8))
	elif h["kind"] == "arm_shield":
		hold_arm_shield(obj, h.get("side", "L"))
	else:
		raise SystemExit("unknown hold kind " + h["kind"])
	props.append(obj)

arm.data.pose_position = "POSE"
bpy.context.view_layer.update()

# --- Export --------------------------------------------------------------------------
bpy.ops.object.select_all(action="DESELECT")
for o in [root, arm] + props + meshes:
	o.select_set(True)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=True,
	export_animation_mode="ACTIONS", export_force_sampling=True, export_optimize_animation_size=True)
print("WROTE", OUT, os.path.getsize(OUT))

# --- Preview -------------------------------------------------------------------------
if PREVIEW:
	os.makedirs(PREVIEW, exist_ok=True)
	sc = bpy.context.scene
	sc.render.engine = "BLENDER_WORKBENCH"
	sc.display.shading.color_type = "TEXTURE"
	sc.display.shading.light = "STUDIO"
	sc.render.resolution_x, sc.render.resolution_y = 480, 600
	cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
	sc.collection.objects.link(cam)
	sc.camera = cam
	cam.location = (1.9, -3.6, 1.3)
	t = bpy.data.objects.new("t", None)
	sc.collection.objects.link(t)
	t.location = (0, 0, 0.9)
	tr = cam.constraints.new("TRACK_TO")
	tr.target = t
	cam.data.lens = 50
	for name in CLIPS:
		act = bpy.data.actions.get(name)
		if act is None:
			continue
		arm.animation_data.action = act
		if hasattr(arm.animation_data, "action_slot") and act.slots:
			arm.animation_data.action_slot = act.slots[0]
		f0, f1 = act.frame_range
		for i, f in enumerate((f0, f0 + (f1 - f0) * 0.35, f0 + (f1 - f0) * 0.7)):
			sc.frame_set(int(f))
			sc.render.filepath = os.path.join(PREVIEW, f"{name}_{i}.png")
			bpy.ops.render.render(write_still=True)
