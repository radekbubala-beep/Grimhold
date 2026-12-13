"""Stylised warrior: smooth, flat-coloured parts on the Tripo rig, made for skins, with working mitten hands.

blender -b --factory-startup -P tools/art/stylized_warrior.py -- <out.glb> [preview folder]

Every part is a closed loft, subdivided twice and shaded smooth, so nothing reads angular. Colours are flat: each
material is one palette role (skin, steel, mail, cloth, trim, leather, glove, trousers, boot, brass, hair, eye), so a
skin in the game is a new colour per role (Skins in Godot) or, later, a new mesh for one slot.
Slots are separate meshes on one skeleton: body, helmet, torso, shoulders, belt, legs, boots, and per side arm_*,
forearm_*, hand_* (the first-person view shows only forearm_* and hand_*).
No weapon and no shield: everything held is a separate prop put into the grip (grip_L / grip_R on the hand bones).

Hands: a palm with the four fingers joined into one mitten (on the Mid1-3 bones) and a thumb (Thumb1-3). The finger
poses are computed here, not drawn: the mitten wraps a handle of a given radius as far as it can without going into
it, then the thumb is turned round the other side of the handle, over the fingers. They are exported as one-frame
clips: hand_relax, hand_fist and hand_grip_16 / _24 / _32 (handle radius in mm). Godot blends them (HandGrip).
The grip frame (empty grip_<side>, Godot axes): +Y along the handle towards the thumb, -Z towards the knuckles (where
a tool's head points), origin on the palm; the handle's centre lies `radius` further towards the palm, which is -X on
the right hand and +X on the left.
"""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
PREVIEW = ARGS[1] if len(ARGS) > 1 else ""
WORK = "art/warrior_src"
HEIGHT = 1.8
CLIPS = ["ready", "walk", "run", "attack", "block", "down", "show"]  # Imported from art/warrior_src/clips.
LOOPS = ["idle", "ready", "walk", "run", "block"]
SOURCE = {"walk": "walk_plain", "ready": "idle"}  # Clip file of each animation, where the names differ.
IDLE_ARM_DROP = 78  # Degrees the arms come down from the T-pose in the calm idle.
GRIPS = [16, 24, 32]
FIST_THUMB_CURL = -65  ## Degrees the two outer thumb joints bend in a fist.
LEVEL = 1  # Subdivision levels at most (2 is smoother, four times the triangles).  # Handle radii (mm) with a pose of their own.
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def arm_hang(sg, drop=IDLE_ARM_DROP):
	"""World rotation that brings an arm from the T-pose down to the side (about the front axis) and then a little
	forward, so the hands clear the skirt: the calm idle's arm. sg = 1 for the left arm, -1 for the right."""
	return Matrix.Rotation(-math.radians(8) * sg, 3, Z) @ Matrix.Rotation(math.radians(drop) * sg, 3, Y)

# sRGB colour, metallic, roughness. The names are the skin roles.
PALETTE = {
	"skin": ((0.80, 0.60, 0.47), 0.0, 0.7),
	"hair": ((0.27, 0.18, 0.11), 0.0, 0.9),
	"eye": ((0.06, 0.05, 0.05), 0.0, 0.4),
	"steel": ((0.70, 0.72, 0.76), 0.75, 0.38),
	"mail": ((0.50, 0.53, 0.58), 0.6, 0.55),
	"cloth": ((0.56, 0.15, 0.13), 0.0, 0.85),
	"trim": ((0.34, 0.08, 0.07), 0.0, 0.85),
	"leather": ((0.46, 0.30, 0.18), 0.0, 0.75),
	"glove": ((0.58, 0.43, 0.29), 0.0, 0.8),
	"trousers": ((0.31, 0.25, 0.19), 0.0, 0.9),
	"boot": ((0.24, 0.16, 0.11), 0.0, 0.75),
	"brass": ((0.78, 0.60, 0.27), 0.8, 0.35),
}

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def imported(path):
	before = set(bpy.data.objects)
	bpy.ops.import_scene.gltf(filepath=path)
	return [o for o in bpy.data.objects if o not in before]


def smooth(t):
	t = min(1.0, max(0.0, t))
	return t * t * (3 - 2 * t)


# --- Rig -------------------------------------------------------------------------------
objs = imported(os.path.join(WORK, "rigged.glb"))
arm = next(o for o in objs if o.type == "ARMATURE")
rigged = [o for o in arm.children if o.type == "MESH"]
root = arm.parent
bpy.context.view_layer.update()
zs = [(o.matrix_world @ v.co).z for o in rigged for v in o.data.vertices]
k = HEIGHT / (max(zs) - min(zs))
root.scale = (k, k, k)
root.location.z -= min(zs) * k
for o in objs:
	if o.type == "MESH":
		bpy.data.objects.remove(o)
arm.animation_data_clear()  # The rig comes with an action that would overwrite the hand poses.
arm.data.pose_position = "REST"
bpy.context.view_layer.update()
J = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
pairs = [n[2:] for n in J if n.startswith("L_") and "R_" + n[2:] in J]
MID = sum((J["L_" + n][0].x + J["R_" + n][0].x) / 2 for n in pairs) / len(pairs)


def j(name, tail=False):
	"""Joint position made symmetric about MID."""
	i = 1 if tail else 0
	if name.startswith("L_") or name.startswith("R_"):
		l, r = J["L_" + name[2:]][i], J["R_" + name[2:]][i]
		p = Vector((MID + (l.x - r.x) / 2, (l.y + r.y) / 2, (l.z + r.z) / 2))
		if name.startswith("R_"):
			p.x = 2 * MID - p.x
		return p
	p = J[name][i].copy()
	p.x = MID
	return p


def jr(name, tail=False):
	"""Joint position as the rig has it. The arms and hands use these: the rig's right hand sits about 2 cm off the
	mirror of the left, and a mesh built on the mirrored joints would bend about the wrong points."""
	return J[name][1 if tail else 0].copy()


# --- Materials -------------------------------------------------------------------------
MAT = {}
for role, (col, metal, rough) in PALETTE.items():
	m = bpy.data.materials.new(role)
	m.use_nodes = True
	bsdf = m.node_tree.nodes["Principled BSDF"]
	lin = [c ** 2.2 for c in col]
	bsdf.inputs["Base Color"].default_value = (*lin, 1)
	bsdf.inputs["Metallic"].default_value = metal
	bsdf.inputs["Roughness"].default_value = rough
	m.diffuse_color = (*lin, 1)
	m.metallic = metal
	m.roughness = rough
	MAT[role] = m

# --- Geometry helpers ------------------------------------------------------------------
PARTS = []  # dicts: o, w (bone name or function(world co) -> {bone: w}), slot


def frame_of(d, hint):
	d = d.normalized()
	u = (hint - d * hint.dot(d)).normalized()
	return d, u, d.cross(u)


def mesh_object(name, bm, mat, weights, slot, level):
	level = min(level, LEVEL)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	o = bpy.data.objects.new(name, me)
	sc.collection.objects.link(o)
	me.materials.append(MAT[mat])
	if level:
		m = o.modifiers.new("subsurf", "SUBSURF")
		m.levels = level
		m.render_levels = level
	PARTS.append({"o": o, "w": weights, "slot": slot})
	return o


def loft(name, rings, mat, weights, slot, level=2, loop=False):
	"""rings: lists of points (same length), or a single point for a rounded end. Open ends are capped; loop joins the
	last ring back to the first (a ring-shaped solid, such as a belt)."""
	bm = bmesh.new()
	vs = [[bm.verts.new(p) for p in r] for r in rings]
	seq = list(zip(vs, vs[1:])) + ([(vs[-1], vs[0])] if loop else [])
	for a, b in seq:
		if len(a) == 1 or len(b) == 1:
			tip, ring = (a[0], b) if len(a) == 1 else (b[0], a)
			for i in range(len(ring)):
				bm.faces.new((ring[i], ring[(i + 1) % len(ring)], tip))
		else:
			n = len(a)
			for i in range(n):
				bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
	if not loop:
		for end in (vs[0], vs[-1]):
			if len(end) > 2:
				bm.faces.new(end)
	return mesh_object(name, bm, mat, weights, slot, level)


def sring(c, u, v, ru, rv, n=16, p=2.0):
	"""Superellipse ring round c in the u-v plane: p = 2 is an ellipse, higher is boxier with round corners."""
	pts = []
	for i in range(n):
		a = 2 * math.pi * i / n + math.pi / n
		ca, sa = math.cos(a), math.sin(a)
		x = math.copysign(abs(ca) ** (2 / p), ca)
		y = math.copysign(abs(sa) ** (2 / p), sa)
		pts.append(c + u * (ru * x) + v * (rv * y))
	return pts


def egg(c, rx, ry_front, ry_back, z, n=20):
	"""Horizontal ring round c at height z, fuller at the front (-Y) or the back."""
	pts = []
	for i in range(n):
		a = math.pi / n + 2 * math.pi * i / n
		ry = ry_front if math.sin(a) < 0 else ry_back
		pts.append(Vector((c.x + rx * math.cos(a), c.y + ry * math.sin(a), z)))
	return pts


def column(name, c, prof, mat, weights, slot, n=20, top=None, bottom=None, level=2):
	"""Stack of egg rings (z, rx, ry_front, ry_back[, dy]) with rounded ends at the heights top / bottom (or flat)."""
	rings = [egg(c + Vector((0, p[4] if len(p) > 4 else 0, 0)), p[1], p[2], p[3], p[0], n) for p in prof]
	if bottom is not None:
		rings.insert(0, [Vector((c.x, c.y, bottom))])
	if top is not None:
		rings.append([Vector((c.x, c.y, top))])
	return loft(name, rings, mat, weights, slot, level)


def sweep(name, path, radii, mat, weights, slot, hint=Z, n=16, p=2.0, cap=True, level=2, u_dirs=None):
	"""Tube along the points of path with radii (ru along hint, rv across) at each point; rounded ends."""
	rings = []
	frames = []
	for i, c in enumerate(path):
		t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
		h = u_dirs[i] if u_dirs else hint
		_, u, v = frame_of(t, h)
		frames.append((t, u, v))
		ru, rv = radii[i]
		rings.append(sring(c, u, v, ru, rv, n, p))
	if cap:
		for end, sgn in ((0, -1), (len(path) - 1, 1)):
			t, u, v = frames[end]
			ru, rv = radii[end]
			c = path[end]
			r = min(ru, rv)
			mid = sring(c + t * (sgn * r * 0.55), u, v, ru * 0.78, rv * 0.78, n, p)
			tip = [c + t * (sgn * r * 0.85)]
			if sgn < 0:
				rings = [tip, mid] + rings
			else:
				rings = rings + [mid, tip]
	return loft(name, rings, mat, weights, slot, level)


def band(name, c, axis, r_top, r_bot, length, thick, mat, weights, slot, n=24, level=2, hint=Y):
	"""Hollow ring round `axis` (pointing down the ring), from c to c + axis * length, radius r_top to r_bot, `thick`
	thick, with rounded edges: a plate round an arm."""
	a, u, v = frame_of(axis, hint)
	e = thick * 0.5
	rings = [sring(c - a * e * 0.6, u, v, r_top + e, r_top + e, n), sring(c, u, v, r_top + thick, r_top + thick, n),
		sring(c + a * length, u, v, r_bot + thick, r_bot + thick, n), sring(c + a * (length + e * 0.6), u, v, r_bot + e, r_bot + e, n),
		sring(c + a * length, u, v, r_bot, r_bot, n), sring(c, u, v, r_top, r_top, n)]
	return loft(name, rings, mat, weights, slot, level, loop=True)


def dome(name, c, axis, prof, thick, mat, weights, slot, n=20, level=2, squash=1.0, hint=Y):
	"""Shell cap round axis: prof = (height along axis, radius) from the top down; a closed solid `thick` thick."""
	a, u, v = frame_of(axis, hint)
	outer = []
	inner = []
	for h, r in prof:
		if r == 0:
			outer.append([c + a * h])
			inner.append([c + a * (h - thick)])
		else:
			outer.append(sring(c + a * h, u, v, r, r * squash, n))
			inner.append(sring(c + a * (h - thick * 0.6), u, v, max(0.002, r - thick), max(0.002, (r - thick) * squash), n))
	return loft(name, outer + inner[::-1], mat, weights, slot, level)


def arc_shell(name, c, prof, a0, a1, thick, mat, weights, slot, segs=14, level=2, lift=None):
	"""Part of a column: the arc a0..a1 (degrees, 0 = +X, -90 = front) of egg rings (z, rx, ry_front, ry_back), `thick`
	thick outward. Used for skirt panels and the hair. lift(degrees along the arc, z) -> metres raises points (a hem
	that curves up at the panel's sides)."""
	rings = []
	for i in range(segs + 1):
		deg = a0 + (a1 - a0) * i / segs
		ang = math.radians(deg)
		ring = []
		for z, rx, rf, rb in prof:
			if lift:
				z = z + lift(min(deg - a0, a1 - deg), z)
			ry = rf if math.sin(ang) < 0 else rb
			d = Vector((rx * math.cos(ang), ry * math.sin(ang), 0))
			nrm = Vector((math.cos(ang) / rx, math.sin(ang) / ry, 0)).normalized()
			ring.append((Vector((c.x, c.y, z)) + d, nrm))
		outer = [p + nn * thick for p, nn in ring]
		inner = [p for p, nn in ring]
		rings.append(outer + inner[::-1])
	return loft(name, rings, mat, weights, slot, level)


# --- Weights ---------------------------------------------------------------------------
def chain(bones, zone=0.03, tail=None, raw=False):
	"""Weights along a chain of bones: each vertex goes to the bone nearest along the chain, blended over `zone` metres
	either side of each joint, so the limb bends at the joint and stays rigid between."""
	at = jr if raw else j
	pts = [at(b) for b in bones] + [tail if tail is not None else at(bones[-1], True)]

	def w(p):
		best = None
		acc = 0.0
		S = [0.0]
		for i in range(len(pts) - 1):
			a, b = pts[i], pts[i + 1]
			L = (b - a).length
			t = max(0.0, min(1.0, (p - a).dot(b - a) / (L * L)))
			d = (a + (b - a) * t - p).length
			if best is None or d < best[0]:
				best = (d, acc + t * L)
			acc += L
			S.append(acc)
		s = best[1]
		ws = {}
		for i, b in enumerate(bones):
			m = 1.0
			if i > 0:
				m *= smooth((s - S[i]) / zone * 0.5 + 0.5)
			if i < len(bones) - 1:
				m *= 1 - smooth((s - S[i + 1]) / zone * 0.5 + 0.5)
			if m > 1e-4:
				ws[b] = m
		tot = sum(ws.values())
		return {b: v / tot for b, v in ws.items()}
	return w


def zchain(levels, zone=0.05):
	"""Weights by height: levels = [(bone, top z), ..., (bone, None)] from the bottom up."""
	def w(p):
		ws = {}
		for i, (b, top) in enumerate(levels):
			m = 1.0
			if i > 0:
				m *= smooth((p.z - levels[i - 1][1]) / zone * 0.5 + 0.5)
			if top is not None:
				m *= 1 - smooth((p.z - top) / zone * 0.5 + 0.5)
			if m > 1e-4:
				ws[b] = m
		tot = sum(ws.values())
		return {b: v / tot for b, v in ws.items()}
	return w


def skirt_weights(p, z_top=1.0, z_full=0.84):
	"""Cloth round both legs: the top on the pelvis; lower down each thigh by the cosine of the angle round the body, so
	each side goes with its own leg and the front and back halfway with both, smoothly (no rigid panels)."""
	t = smooth((z_top - p.z) / (z_top - z_full))
	ang = math.atan2(p.y - cy, p.x - MID)
	u = 0.5 + 0.5 * math.cos(ang)
	w = {"Pelvis": 1 - t, "L_Thigh": t * u, "R_Thigh": t * (1 - u)}
	return {b: v for b, v in w.items() if v > 1e-4}


TORSO_W = zchain([("Pelvis", 1.05), ("Waist", 1.15), ("Spine01", 1.26), ("Spine02", None)], 0.06)
NECK_W = zchain([("Spine02", 1.53), ("NeckTwist01", 1.6), ("Head", None)], 0.04)

# --- Head ----------------------------------------------------------------------------------
hc = Vector((MID, -0.035, 1.70))
HEAD = [(1.578, 0.042, 0.05, 0.042, -0.012), (1.6, 0.07, 0.085, 0.07, -0.008), (1.635, 0.086, 0.1, 0.086, -0.004),
	(1.685, 0.095, 0.106, 0.098), (1.735, 0.096, 0.103, 0.1), (1.78, 0.084, 0.088, 0.089), (1.812, 0.055, 0.057, 0.06)]
column("head", hc, HEAD, "skin", "Head", "body", top=1.83, bottom=1.568)


def head_point(z, ang, out=0.0):
	"""A point on the head's surface at height z and angle ang (radians, 0 = +X, -pi/2 = front), `out` metres outside it."""
	z = max(HEAD[0][0], min(HEAD[-1][0], z))
	for lo, hi in zip(HEAD, HEAD[1:]):
		if lo[0] <= z <= hi[0]:
			t = (z - lo[0]) / (hi[0] - lo[0])
			r = [lo[k] + (hi[k] - lo[k]) * t for k in (1, 2, 3)]
			dy = (lo[4] if len(lo) > 4 else 0) * (1 - t) + (hi[4] if len(hi) > 4 else 0) * t
			break
	ry = r[1] if math.sin(ang) < 0 else r[2]
	nrm = Vector((math.cos(ang) / r[0], math.sin(ang) / ry, 0)).normalized()
	return Vector((hc.x + r[0] * math.cos(ang), hc.y + dy + ry * math.sin(ang), z)) + nrm * out


def beard(a0=-174, a1=-6, segs=28, rows=7):
	"""A full beard grown on the face: thickest at the chin, thinning to nothing at its top edge and at its ends, where
	it sinks 3 mm under the skin, so it has no rim. The edge runs under the mouth at the front and rises along the cheeks
	into sideburns that meet the hair in front of the ears."""
	rings = []
	for i in range(segs + 1):
		a = a0 + (a1 - a0) * i / segs
		ang = math.radians(a)
		s = abs(math.sin(ang))  # 1 at the front, 0 at the sides.
		end = smooth(min(a - a0, a1 - a) / 14.0)
		z_top = 1.643 + (1 - s) * 0.068
		z_bot = 1.566 + (1 - s) * 0.05
		outer, inner = [], []
		for k in range(rows + 1):
			t = k / rows
			z = z_bot + (z_top - z_bot) * t
			th = (0.006 + 0.013 * s * s) * (1 - t) ** 0.8 * end
			outer.append(head_point(z, ang, th - 0.003 + 0.004 * (1 - t) * end))
			inner.append(head_point(z, ang, -0.003))
		# Under the chin the beard closes on itself a little below the jaw.
		chin = head_point(z_bot - 0.01 * s, ang, -0.01) + Vector((0, 0, -0.006 * s * end))
		rings.append([chin] + outer + inner[::-1])
	return loft("beard", rings, "hair", "Head", "body")


beard()
sweep("nose", [Vector((MID, hc.y - 0.094, 1.69)), Vector((MID, hc.y - 0.118, 1.672))], [(0.017, 0.014), (0.015, 0.012)],
	"skin", "Head", "body", hint=Y, n=12)
for s in (-1, 1):
	e = Vector((MID + s * 0.037, hc.y - 0.093, 1.705))
	sweep("eye", [e + Y * 0.004, e - Y * 0.006], [(0.011, 0.013), (0.011, 0.013)], "eye", "Head", "body", hint=Z, n=12)
	sweep("ear", [Vector((MID + s * 0.094, hc.y + 0.005, 1.7)), Vector((MID + s * 0.104, hc.y + 0.008, 1.7))],
		[(0.03, 0.02), (0.026, 0.017)], "skin", "Head", "body", hint=Z, n=12)
# A moustache over the beard.
sweep("moustache", [Vector((MID + 0.04, hc.y - 0.096, 1.645)), Vector((MID + 0.018, hc.y - 0.108, 1.657)), Vector((MID, hc.y - 0.11, 1.655)),
	Vector((MID - 0.018, hc.y - 0.108, 1.657)), Vector((MID - 0.04, hc.y - 0.096, 1.645))], [(0.009, 0.008), (0.011, 0.009), (0.01, 0.008),
	(0.011, 0.009), (0.009, 0.008)], "hair", "Head", "body", hint=Z, n=12)
arc_shell("hair", hc + Vector((0, 0.004, 0)), [(1.625, 0.07, 0.07, 0.085), (1.66, 0.092, 0.1, 0.098), (1.7, 0.097, 0.105, 0.104),
	(1.74, 0.097, 0.104, 0.103)], -20, 200, 0.01, "hair", "Head", "body", segs=22)
sweep("neck", [Vector((MID, -0.012, 1.49)), Vector((MID, -0.022, 1.6))], [(0.05, 0.048), (0.048, 0.046)], "skin", NECK_W, "body", hint=Y)

# --- Helmet: a round cap with a flared brim (longer at the back) and a ridge over the top --------------------
column("helmet", hc + Vector((0, 0.004, 0)), [(1.712, 0.094, 0.104, 0.098), (1.728, 0.108, 0.118, 0.113), (1.765, 0.105, 0.113, 0.11),
	(1.80, 0.09, 0.095, 0.094), (1.828, 0.062, 0.064, 0.064)], "steel", "Head", "helmet", top=1.848)


def brim_ring(z, rx, rf, rb, drop_back=0.0, n=24):
	pts = egg(hc + Vector((0, 0.004, 0)), rx, rf, rb, z, n)
	return [p - Z * (drop_back * max(0.0, (p.y - hc.y) / rb)) for p in pts]


loft("helmet_brim", [brim_ring(1.737, 0.108, 0.118, 0.113), brim_ring(1.724, 0.132, 0.14, 0.155, 0.02),
	brim_ring(1.712, 0.136, 0.144, 0.16, 0.026), brim_ring(1.718, 0.106, 0.116, 0.111)], "steel", "Head", "helmet", loop=True)
ridge = []
for ang in range(-70, 75, 10):
	a = math.radians(ang)
	ridge.append(hc + Vector((0, 0.004, 0)) + Vector((0, -math.sin(a) * 0.118 * (0.9 if ang < 0 else 0.95), 1.712 - hc.z + 0.137 * math.cos(a))))
sweep("helmet_ridge", ridge, [(0.008, 0.01)] * len(ridge), "steel", "Head", "helmet", hint=X, n=10)

# --- Torso: a sleeveless tunic (the main colour) over mail, a mail collar --------------------------------
cy = -0.02
C = Vector((MID, cy, 0))
TUNIC = [(0.985, 0.166, 0.126, 0.13), (1.06, 0.158, 0.118, 0.122), (1.16, 0.168, 0.13, 0.12), (1.27, 0.19, 0.145, 0.124),
	(1.37, 0.2, 0.148, 0.128), (1.44, 0.192, 0.136, 0.126), (1.49, 0.166, 0.116, 0.112), (1.522, 0.118, 0.092, 0.092),
	(1.54, 0.07, 0.066, 0.07)]
column("tunic", C, TUNIC, "cloth", TORSO_W, "torso", bottom=0.97)
loft("collar", [egg(Vector((MID, -0.015, 0)), rx, ry, ry, z, 20) for z, rx, ry in ((1.5, 0.062, 0.062), (1.52, 0.084, 0.082),
	(1.555, 0.078, 0.076), (1.57, 0.058, 0.058))], "mail", NECK_W, "torso")
# Skirt: one round piece all the way round the legs, flaring to a dark hem. It blends smoothly between the thighs
# (skirt_weights), so it swings with the legs and has no flat panels or corners.
SKIRT = [(1.03, 0.176, 0.135, 0.139), (0.9, 0.214, 0.16, 0.164), (0.76, 0.238, 0.178, 0.183), (0.54, 0.258, 0.195, 0.2)]
SKIRT_T = 0.012  # Cloth thickness.


def skirt_ring(z, grow, n=40):
	"""Ring of the skirt at height z (interpolated in SKIRT), `grow` metres outside its outer surface."""
	for (z0, *r0), (z1, *r1) in zip(SKIRT, SKIRT[1:]):
		if z1 <= z <= z0:
			t = (z0 - z) / (z0 - z1)
			rx, rf, rb = [a + (b - a) * t for a, b in zip(r0, r1)]
			return egg(C, rx + grow, rf + grow, rb + grow, z, n)
	raise ValueError(z)


HEM_TOP, HEM_LOW = 0.6, 0.555
outer = [skirt_ring(z, 0.0) for z, *_ in SKIRT[:-1]] + [skirt_ring(HEM_LOW, 0.0)]
inner = [skirt_ring(z, -SKIRT_T) for z, *_ in SKIRT[:-1]] + [skirt_ring(HEM_LOW, -SKIRT_T)]
loft("skirt", outer + inner[::-1], "cloth", skirt_weights, "torso", loop=True)
loft("skirt_hem", [skirt_ring(HEM_TOP + 0.006, 0.002), skirt_ring(HEM_TOP, 0.007), skirt_ring(HEM_LOW + 0.004, 0.007),
	skirt_ring(HEM_LOW - 0.004, -SKIRT_T * 0.5), skirt_ring(HEM_LOW + 0.004, -SKIRT_T - 0.003), skirt_ring(HEM_TOP, -SKIRT_T - 0.003)],
	"trim", skirt_weights, "torso", loop=True)

# --- Belt with a buckle ----------------------------------------------------------------------
BELT_W = zchain([("Pelvis", 1.06), ("Waist", None)], 0.04)
loft("belt", [egg(C, 0.17, 0.132, 0.136, 0.995), egg(C, 0.181, 0.143, 0.147, 1.0), egg(C, 0.179, 0.141, 0.145, 1.052),
	egg(C, 0.168, 0.13, 0.134, 1.056)], "leather", BELT_W, "belt", loop=True)
bk = Vector((MID, cy - 0.147, 1.026))
sweep("buckle", [bk + Y * 0.004, bk - Y * 0.01], [(0.028, 0.036), (0.026, 0.034)], "brass", BELT_W, "belt", hint=Z, n=16, p=3.0)
sweep("hips", [Vector((MID, cy, 1.0)), Vector((MID, cy - 0.005, 0.86))], [(0.15, 0.11), (0.135, 0.095)], "trousers", "Pelvis", "legs",
	hint=X, n=20)


# --- Hands -----------------------------------------------------------------------------------------
def hand_frame(side):
	w = jr(side + "_Hand")
	kn = jr(side + "_Mid1")
	knuckle = (kn - w).normalized()
	across = jr(side + "_Index1") - jr(side + "_Pinky1")
	across = (across - knuckle * across.dot(knuckle)).normalized()
	palm = across.cross(knuckle)
	if palm.dot(jr(side + "_Thumb3", True) - w) < 0:
		palm = -palm
	return w, kn, knuckle, across, palm


PALM_HALF = 0.02  # Half the palm's thickness.
FING_HALF = 0.0135  # Half the mitten fingers' thickness.
THUMB_R = 0.0155
MITT_HALF = 0.046  # Half the mitten's width.
GRIP_U = -0.028
SINK = 0.006  # Where the handle crosses the palm, from the knuckles towards the wrist.


def build_hand(side):
	w, kn, knuckle, across, palm = hand_frame(side)
	slot = "hand_" + side
	m2, m3, tip = jr(side + "_Mid2"), jr(side + "_Mid3"), jr(side + "_Mid3", True) + knuckle * 0.006
	path = [w - knuckle * 0.012, w + knuckle * 0.02, kn.lerp(w, 0.35), kn, m2, m3, tip]
	radii = [(MITT_HALF - 0.008, PALM_HALF), (MITT_HALF - 0.003, PALM_HALF), (MITT_HALF, PALM_HALF), (MITT_HALF, FING_HALF + 0.001),
		(MITT_HALF - 0.001, FING_HALF), (MITT_HALF - 0.003, FING_HALF - 0.001), (MITT_HALF - 0.007, FING_HALF - 0.002)]
	sweep("mitten", path, radii, "glove", chain([side + "_Hand", side + "_Mid1", side + "_Mid2", side + "_Mid3"], zone=0.014,
		tail=tip, raw=True), slot, n=20, p=2.8, u_dirs=[across] * len(path))
	t1, t2, t3, tt = jr(side + "_Thumb1"), jr(side + "_Thumb2"), jr(side + "_Thumb3"), jr(side + "_Thumb3", True)
	td = (t2 - t1).normalized()
	tt = tt + (tt - t3).normalized() * 0.004
	start = t1 - td * 0.012 - palm * 0.004
	sweep("thumb", [start, t1, t2, t3, tt], [(THUMB_R + 0.002, THUMB_R)] + [(THUMB_R, THUMB_R)] * 2 + [(THUMB_R - 0.001, THUMB_R - 0.0015),
		(THUMB_R - 0.003, THUMB_R - 0.004)], "glove", chain([side + "_Hand", side + "_Thumb1", side + "_Thumb2", side + "_Thumb3"],
		zone=0.012, tail=tt, raw=True), slot, hint=palm, n=14)


# --- One side (the other is mirrored) ----------------------------------------------------------------
def build_arm(side):
	"""Pauldron, sleeve, bracer and hand of one side, on that side's own joints."""
	sg = 1 if side == "L" else -1
	sh, el, wr = jr(side + "_Upperarm"), jr(side + "_Forearm"), jr(side + "_Hand")
	ad = (el - sh).normalized()
	ub, fb = side + "_Upperarm", side + "_Forearm"
	# Pauldron: a round cap over the shoulder and lames round the whole arm below it. All are drawn for the arm
	# hanging at the side (the idle) and bound in that pose (bind_idle), so standing in the game they sit exactly as
	# drawn; the rig's T-pose rest would otherwise bend them between collarbone and arm. In moves they follow the arm
	# part of the way.
	cb = side + "_Clavicle"
	hang = arm_hang(sg) @ ad
	out = Vector((sg, 0, 0))
	dome("pauldron", sh + Vector((0.006 * sg, 0.004, 0.012)), Vector((0.42 * sg, 0, 1)),
		[(0.056, 0), (0.053, 0.035), (0.044, 0.062), (0.026, 0.082), (0.0, 0.093), (-0.03, 0.097), (-0.05, 0.096)],
		0.01, "steel", lambda p: {cb: 0.55, ub: 0.45}, "shoulders", squash=0.86)
	# Three lames round the whole arm below the cap, each a little wider at its lower edge and overlapping the next.
	# They go wholly with the upper arm, like a stiff cuff (shared with the collarbone they twisted when the arm rose).
	for i, (d, r) in enumerate(((0.05, 0.082), (0.088, 0.079), (0.124, 0.076))):
		band("pauldron_lame%d" % i, sh + hang * d + out * 0.006, hang, r, r + 0.007, 0.042, 0.007, "steel", ub, "shoulders")
	# Mail over the shoulder from the neck to the arm, so the torso and the sleeve are one piece of mail at any angle.
	cl = jr(cb)
	sweep("shoulder_mail", [cl + Vector((0, -0.008, 0.0)), cl.lerp(sh, 0.55) + Vector((0, -0.004, 0.004)), sh + Vector((0.01 * sg, 0, 0))],
		[(0.05, 0.062), (0.062, 0.07), (0.066, 0.066)], "mail", chain([cb, ub], zone=0.09, raw=True), "torso", hint=Z)
	# Mail sleeve from inside the shoulder mail to below the elbow; its top bends with the collarbone.
	sweep("sleeve", [sh - ad * 0.07, sh, sh.lerp(el, 0.5), el, el + (wr - el).normalized() * 0.06],
		[(0.066, 0.066), (0.065, 0.065), (0.058, 0.058), (0.054, 0.054), (0.051, 0.051)], "mail",
		chain([cb, ub, fb], zone=0.08, raw=True), "arm_" + side, hint=Y)
	# Forearm: mail to the wrist, a leather bracer flaring at the cuff.
	fd = (wr - el).normalized()
	sweep("forearm_mail", [el + fd * 0.02, wr - fd * 0.01], [(0.05, 0.05), (0.042, 0.042)], "mail", fb, "forearm_" + side, hint=Y)
	sweep("bracer", [el.lerp(wr, 0.32), el.lerp(wr, 0.55), wr - fd * 0.03, wr + fd * 0.008],
		[(0.05, 0.048), (0.049, 0.047), (0.049, 0.047), (0.056, 0.053)], "leather", fb, "forearm_" + side, hint=Y, n=18)
	for t in (0.42, 0.78):
		c = el.lerp(wr, t)
		sweep("bracer_strap", [c - fd * 0.008, c + fd * 0.008], [(0.053, 0.051), (0.053, 0.051)], "trim", fb, "forearm_" + side,
			hint=Y, n=18, level=1)
	build_hand(side)


def build_left():
	# Leg: trousers from the hip to the boot.
	hp, kn, an = j("L_Thigh"), j("L_Calf"), j("L_Foot")
	leg_chain = chain(["L_Thigh", "L_Calf"], zone=0.07)

	def leg_w(p):
		w = leg_chain(p)
		t = smooth((p.z - 0.9) / 0.1) * 0.7
		if t <= 0:
			return w
		w = {b: v * (1 - t) for b, v in w.items()}
		w["Pelvis"] = w.get("Pelvis", 0) + t
		return w
	sweep("trouser", [hp + Vector((-0.012, 0, 0.07)), hp, hp.lerp(kn, 0.5), kn, kn.lerp(an, 0.5), an + Z * 0.07],
		[(0.084, 0.084), (0.082, 0.082), (0.075, 0.077), (0.064, 0.066), (0.06, 0.062), (0.052, 0.054)], "trousers", leg_w, "legs", hint=X)
	# Boot: a shaft to mid-calf with a turned-down cuff, a rounded foot.
	sd = (kn - an).normalized()
	top = an + sd * 0.22
	sweep("boot_shaft", [an - sd * 0.02, an + sd * 0.12, top], [(0.064, 0.066), (0.066, 0.068), (0.068, 0.07)], "boot", "L_Calf", "boots",
		hint=X, cap=True)
	sweep("boot_cuff", [top - sd * 0.035, top + sd * 0.012], [(0.073, 0.075), (0.074, 0.076)], "leather", "L_Calf", "boots", hint=X, n=18)
	# Foot: one piece from the heel to a rounded toe along the foot's own bones (they point out from the body), a flat
	# sole under it, bending at the ball.
	ball, toe_end = j("L_ToeBase"), j("L_ToeBase", True)
	fwd = Vector((toe_end.x - an.x, toe_end.y - an.y, 0)).normalized()
	side_v = Vector((-fwd.y, fwd.x, 0))
	base = Vector((an.x, an.y, 0))
	foot_w = chain(["L_Foot", "L_ToeBase"], zone=0.035)
	# (distance along the foot from the ankle, half width, height of the top, roundness of the top)
	FOOT = [(-0.085, 0.0, 0.045, 0), (-0.078, 0.034, 0.08, 1), (-0.055, 0.045, 0.12, 1), (-0.01, 0.05, 0.15, 1), (0.04, 0.052, 0.115, 1),
		(0.095, 0.056, 0.082, 1), (0.14, 0.055, 0.068, 1), (0.175, 0.048, 0.058, 1), (0.198, 0.034, 0.048, 1), (0.21, 0.0, 0.035, 0)]

	def foot_ring(d, hw, h, z0, k=14):
		c = base + fwd * d
		if hw == 0.0:
			return [c + Z * (z0 + h * 0.45)]
		pts = []
		for i in range(k):
			a = 2 * math.pi * i / k
			ca, sa = math.cos(a), math.sin(a)
			x = math.copysign(abs(ca) ** 0.7, ca)
			# Flat underneath, a rounded top.
			zz = z0 + (h * 0.45 + h * 0.55 * sa if sa > 0 else h * 0.45 * (1 - abs(sa) ** 0.4))
			pts.append(c + side_v * (hw * x) + Z * zz)
		return pts
	loft("boot_foot", [foot_ring(d, hw, h, 0.016) for d, hw, h, _ in FOOT], "boot", foot_w, "boots")
	loft("boot_sole", [foot_ring(d, hw + (0.004 if hw else 0), 0.024, 0.0) for d, hw, h, _ in FOOT if True], "leather", foot_w, "boots")


n0 = len(PARTS)
build_left()
LEFT = PARTS[n0:]

# Apply transforms and modifiers so the mirror and the weights see the final shape.
for d in PARTS:
	d["o"].select_set(True)
bpy.context.view_layer.objects.active = PARTS[0]["o"]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for d in PARTS:
	o = d["o"]
	bpy.context.view_layer.objects.active = o
	for m in list(o.modifiers):
		bpy.ops.object.modifier_apply(modifier=m.name)
	o.select_set(False)


def swap(name):
	if name.startswith("L_"):
		return "R_" + name[2:]
	if name.startswith("R_"):
		return "L_" + name[2:]
	if name.endswith("_L"):
		return name[:-2] + "_R"
	return name


mirrored = []
for d in LEFT:
	o, w = d["o"], d["w"]
	c = o.copy()
	c.data = o.data.copy()
	c.name = o.name + "_R"
	sc.collection.objects.link(c)
	c.data.transform(Matrix.Translation((MID, 0, 0)) @ Matrix.Scale(-1, 4, X) @ Matrix.Translation((-MID, 0, 0)))
	c.data.flip_normals()
	if isinstance(w, str):
		w2 = swap(w)
	else:
		def w2(p, w=w):
			q = Vector((2 * MID - p.x, p.y, p.z))
			return {swap(b): v for b, v in w(q).items()}
	mirrored.append({"o": c, "w": w2, "slot": swap(d["slot"])})
PARTS.extend(mirrored)
# Arms and hands are built per side on the rig's own joints.
n1 = len(PARTS)
build_arm("L")
build_arm("R")
for d in PARTS[n1:]:
	o = d["o"]
	bpy.context.view_layer.objects.active = o
	for m in list(o.modifiers):
		bpy.ops.object.modifier_apply(modifier=m.name)

# --- Weights and slots -----------------------------------------------------------------------
for d in PARTS:
	o, w = d["o"], d["w"]
	for v in o.data.vertices:
		ws = {w: 1.0} if isinstance(w, str) else w(v.co)
		for b, val in ws.items():
			g = o.vertex_groups.get(b) or o.vertex_groups.new(name=b)
			g.add([v.index], val, "REPLACE")
	for f in o.data.polygons:
		f.use_smooth = True
SLOTS = {}
for d in PARTS:
	SLOTS.setdefault(d["slot"], []).append(d["o"])
slot_objs = []
for slot, os_ in SLOTS.items():
	bpy.ops.object.select_all(action="DESELECT")
	for o in os_:
		o.select_set(True)
	bpy.context.view_layer.objects.active = os_[0]
	if len(os_) > 1:
		bpy.ops.object.join()
	o = bpy.context.view_layer.objects.active
	o.name = slot
	o.data.name = slot
	slot_objs.append(o)


def check(o):
	bm = bmesh.new()
	bm.from_mesh(o.data)
	tris = sum(len(f.verts) - 2 for f in bm.faces)
	print("SLOT", o.name, tris, "tris; open edges", sum(e.is_boundary for e in bm.edges), "materials", [m.name for m in o.data.materials])
	bm.free()
	return tris


print("TOTAL TRIS", sum(check(o) for o in slot_objs))

# --- Skin to the rig ---------------------------------------------------------------------
for o in slot_objs:
	o.data.transform(arm.matrix_world.inverted())
	o.parent = arm
	o.matrix_world = arm.matrix_world.copy()
	mod = o.modifiers.new("arm", "ARMATURE")
	mod.object = arm
bpy.context.view_layer.update()


# --- Finger poses ----------------------------------------------------------------------------
def rot2(v, a):
	c, s = math.cos(a), math.sin(a)
	return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def solve_fingers(side, r):
	"""Angles (radians) of Mid1, Mid2, Mid3 that wrap the mitten round a handle of radius r. Worked in the plane across
	the handle (u to the knuckles, v to the palm), with the handle centre GRIP_U behind the knuckles."""
	w, kn, knuckle, across, palm = hand_frame(side)
	pts = [kn, jr(side + "_Mid2"), jr(side + "_Mid3"), jr(side + "_Mid3", True) + knuckle * 0.006]
	P = [((p - kn).dot(knuckle), (p - kn).dot(palm)) for p in pts]
	if r <= 0:  # Fist: fingers into the palm.
		cen, R = (GRIP_U - 0.004, PALM_HALF + 0.005), 0.005
	else:
		cen, R = (GRIP_U, PALM_HALF + r), r
	limits = (100, 110, 85)

	def turn(cur, i, a):
		q0 = cur[i]
		return cur[:i + 1] + [tuple(q0[m] + x for m, x in enumerate(rot2((p[0] - q0[0], p[1] - q0[1]), a))) for p in cur[i + 1:]]

	def inner(cur, i):
		s0, s1 = cur[i], cur[i + 1]
		d = (s1[0] - s0[0], s1[1] - s0[1])
		L = math.hypot(*d)
		nrm = (-d[1] / L, d[0] / L)
		return [(s0[0] + d[0] * t + nrm[0] * FING_HALF, s0[1] + d[1] * t + nrm[1] * FING_HALF) for t in np.linspace(0, 1, 7)]

	def clear(cur, i):
		# The glove is soft: its inner face may press SINK into the handle (hidden inside the fist), which lets the
		# short mitten close round thick handles.
		return all(math.hypot(x - cen[0], y - cen[1]) >= R - SINK for kk in range(i, 3) for x, y in inner(cur, kk))

	# The three joints bend together in a fixed ratio until the mitten touches the handle; of the ratios tried (the
	# middle joint never bent less than half the first) the one that closes furthest is kept.
	best = None
	for r2 in (0.5, 0.65, 0.8, 1.0, 1.15):
		for r3 in (0.4, 0.55, 0.7, 0.85):
			ratio = (1.0, r2, r3)
			got = ([0.0, 0.0, 0.0], list(P))
			for step in range(0, 121):
				angles = [math.radians(step * q) for q in ratio]
				if any(a > math.radians(l) for a, l in zip(angles, limits)):
					break
				cur = list(P)
				for i in range(3):
					cur = turn(cur, i, angles[i])
				if not clear(cur, 0):
					break
				got = (angles, cur)
			if best is None or sum(got[0]) > sum(best[0]) + 1e-6:
				best = got
	# Then the middle and end joints close further on their own, till they too touch the handle.
	angles, cur = best
	angles = list(angles)
	for i in (1, 2):
		while angles[i] < math.radians(limits[i]):
			nxt = turn(cur, i, math.radians(1))
			if not clear(nxt, i):
				break
			cur = nxt
			angles[i] += math.radians(1)
	return angles, cur


def rotate_about(p, origin, axis, a):
	return origin + Matrix.Rotation(a, 3, axis) @ (p - origin)


def solve_thumb(side, r, finger_pts2):
	"""Rotation of the thumb (Thumb1 turned about the handle axis and the knuckle axis, Thumb2-3 curled) that lays it
	round the far side of the handle, over the fingers, as close as it gets without going into handle or fingers."""
	w, kn, knuckle, across, palm = hand_frame(side)
	t1, t2, t3, tt = jr(side + "_Thumb1"), jr(side + "_Thumb2"), jr(side + "_Thumb3"), jr(side + "_Thumb3", True)
	rr = max(r, 0.006)
	cen = kn + knuckle * GRIP_U + palm * (PALM_HALF + (r if r > 0 else 0.004))
	fing3 = [kn + knuckle * u + palm * v for u, v in finger_pts2]

	def dist_axis(p):
		d = p - cen
		return (d - across * d.dot(across)).length

	def near_fingers(p):
		"""Distance to the curled mitten (its centre line), counted only where the thumb is over the mitten's width."""
		off = (p - kn).dot(across)
		if abs(off) > MITT_HALF + THUMB_R:
			return 1.0
		best = 1.0
		for a, b in zip(fing3, fing3[1:]):
			ab = b - a
			pp = p - across * (p - kn).dot(across)
			t = max(0.0, min(1.0, (pp - a).dot(ab) / ab.length_squared))
			best = min(best, (a + ab * t - pp).length)
		return best
	def in_palm(p):
		d = p - kn
		return -0.085 < d.dot(knuckle) < 0.004 and abs(d.dot(palm)) < PALM_HALF + THUMB_R * 0.7 and abs(d.dot(across)) < MITT_HALF

	curl_axis0 = (t2 - t1).cross(cen - t1).normalized()
	fa = knuckle.cross(palm).normalized()
	off = max(-MITT_HALF + THUMB_R, min(MITT_HALF - THUMB_R, (t1 - kn).dot(across)))
	target = cen + palm * (rr + 2 * FING_HALF + THUMB_R) + knuckle * 0.004
	target = target - across * (target - kn).dot(across) + across * off
	if r <= 0.0:
		# Fist: no handle to wrap. The thumb is turned straight at the front of the folded mitten's middle segment, past
		# the middle of its width, and curls a little over it: the same rule for both hands, nothing to search.
		front = (fing3[1] + fing3[2]) * 0.5 + knuckle * (FING_HALF + THUMB_R)
		front = front - across * (front - kn).dot(across) - across * math.copysign(MITT_HALF * 0.25, off)
		R = (tt - t1).rotation_difference(front - t1).to_matrix()
		return R, math.radians(FIST_THUMB_CURL), curl_axis0
	best = None
	for al in range(-30, 151, 5):
		Ra = Matrix.Rotation(math.radians(al), 3, fa)
		# Round a handle the thumb only rolls a little; in a fist it swings right across the front of the fingers.
		for be in range(-15, 16, 5):
			R = Matrix.Rotation(math.radians(be), 3, knuckle) @ Ra
			p2, p3, pt = [t1 + R @ (p - t1) for p in (t2, t3, tt)]
			cax = R @ curl_axis0
			for ga in range(-90, 1, 10):
				g = math.radians(ga)
				q3 = rotate_about(p3, p2, cax, g)
				qt = rotate_about(rotate_about(pt, p2, cax, g), q3, cax, g)
				# The root of the thumb is fixed in the palm (the handle may pass through the ball of the thumb), so only
				# the thumb from its first joint on is kept clear.
				samples = [p2] + [p2.lerp(q3, s) for s in (0.5, 1.0)] + [q3.lerp(qt, s) for s in (0.5, 1.0)]
				cost = 0.0
				for s in samples:
					da = dist_axis(s)
					# Going into the handle, the fingers or the palm costs far more than lying a little off.
					cost += da + 0.2 * max(0.0, rr + THUMB_R + 0.001 - da) / 0.001
					cost += 0.2 * max(0.0, FING_HALF + THUMB_R - 0.002 - near_fingers(s)) / 0.001
					cost += 1.0 if in_palm(s) else 0.0
				# Wrap: the tip should end on the far side of the handle, lying over the fingers.
				cost += 3.0 * (qt - target).length
				# Smaller turns win between near equals, so the poses for nearby radii stay alike and blend well.
				cost += 0.03 * (abs(al) + abs(be) + abs(ga)) / 90.0
				if best is None or cost < best[0]:
					best = (cost, al, be, ga)
	_, al, be, ga = best
	R = Matrix.Rotation(math.radians(be), 3, knuckle) @ Matrix.Rotation(math.radians(al), 3, fa)
	return R, math.radians(ga), curl_axis0


def bone_rot(name):
	return (arm.matrix_world @ arm.data.bones[name].matrix_local).to_3x3().normalized()


def local_axis_rot(name, axis, a):
	return Quaternion((bone_rot(name).inverted() @ axis).normalized(), a)


def hand_pose(side, r, amount=1.0):
	"""Local rotations (bone name -> quaternion) for the hand closed round a handle of radius r (0 = fist)."""
	w, kn, knuckle, across, palm = hand_frame(side)
	angles, cur = solve_fingers(side, r)
	fa = knuckle.cross(palm).normalized()  # Turning +a about it bends the fingers to the palm.
	pose = {}
	for i, b in enumerate(("Mid1", "Mid2", "Mid3")):
		q = local_axis_rot(side + "_" + b, fa, angles[i] * amount)
		pose[side + "_" + b] = q
		for other in ("Index", "Ring", "Pinky"):
			pose[side + "_" + other + b[-1]] = local_axis_rot(side + "_" + other + b[-1], fa, angles[i] * amount)
	R, ga, cax = solve_thumb(side, r, cur)
	R = Quaternion().slerp(R.to_quaternion(), amount).to_matrix()
	M = bone_rot(side + "_Thumb1")
	pose[side + "_Thumb1"] = (M.inverted() @ R @ M).to_quaternion()
	for b in ("Thumb2", "Thumb3"):
		pose[side + "_" + b] = local_axis_rot(side + "_" + b, cax, ga * amount)
	print("POSE", side, r, "fingers", [round(math.degrees(a)) for a in angles], "thumb turn",
		round(math.degrees(R.to_quaternion().angle)), "curl", round(math.degrees(ga)), "x", amount)
	return pose


def idle_pose(ph=0.0):
	"""Bone rotations of the calm idle at phase ph (radians round the breathing cycle)."""
	breath = math.sin(ph)
	pose = {}
	for side, sg in (("L", 1), ("R", -1)):
		R = arm_hang(sg, IDLE_ARM_DROP + 1.2 * math.sin(ph + 0.6))
		M = bone_rot(side + "_Upperarm")
		pose[side + "_Upperarm"] = (M.inverted() @ R @ M).to_quaternion()
		pose[side + "_Forearm"] = local_axis_rot(side + "_Forearm", Z, -math.radians(14) * sg)
		pose[side + "_Thigh"] = local_axis_rot(side + "_Thigh", Y, math.radians(3) * sg)
		pose[side + "_Foot"] = local_axis_rot(side + "_Foot", Y, -math.radians(3) * sg)
	pose["Spine01"] = local_axis_rot("Spine01", X, math.radians(1.0) * breath)
	pose["Spine02"] = local_axis_rot("Spine02", X, math.radians(0.8) * breath)
	pose["Head"] = local_axis_rot("Head", X, -math.radians(1.2) * breath)
	return pose


def apply_pose(pose):
	for pb in arm.pose.bones:
		pb.rotation_mode = "QUATERNION"
		pb.rotation_quaternion = pose.get(pb.name, Quaternion())
		pb.location = (0, 0, 0)


def check_curl(pose, side):
	"""Where the mitten's tip ends up in a pose: (towards the palm, towards the knuckles) from the knuckles, in metres.
	It must agree with the solver, or the bones turn about other points than the mesh was built on."""
	arm.data.pose_position = "POSE"
	apply_pose(pose)
	bpy.context.view_layer.update()
	w, kn, knuckle, across, palm = hand_frame(side)
	tip = arm.matrix_world @ arm.pose.bones[side + "_Mid3"].tail
	apply_pose({})
	arm.data.pose_position = "REST"
	bpy.context.view_layer.update()
	return round((tip - kn).dot(palm), 3), round((tip - kn).dot(knuckle), 3)


POSES = {}
for side in ("L", "R"):
	POSES.setdefault("hand_fist", {}).update(hand_pose(side, 0.0))
	for g in GRIPS:
		POSES.setdefault("hand_grip_%d" % g, {}).update(hand_pose(side, g / 1000.0))
	POSES.setdefault("hand_relax", {}).update(hand_pose(side, 0.024, 0.3))
	print("CURL", side, check_curl(POSES["hand_grip_24"], side))


# --- Bind in the idle ---------------------------------------------------------------------------
def bind_idle(o):
	"""Moves the rest shape of a skinned object so that the idle (phase 0) poses it exactly as it was built: each vertex
	goes through the inverse of its blended bone transform in that pose."""
	arm.data.pose_position = "POSE"
	apply_pose(idle_pose(0.0))
	bpy.context.view_layer.update()
	D = {pb.name: pb.matrix @ pb.bone.matrix_local.inverted() for pb in arm.pose.bones}
	names = {g.index: g.name for g in o.vertex_groups}
	for v in o.data.vertices:
		M = Matrix(((0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0)))
		tot = 0.0
		for g in v.groups:
			if g.weight > 0:
				M = M + D[names[g.group]] * g.weight
				tot += g.weight
		v.co = (M * (1.0 / tot)).inverted() @ v.co
	apply_pose({})
	arm.data.pose_position = "REST"
	bpy.context.view_layer.update()


bind_idle(next(o for o in slot_objs if o.name == "shoulders"))

# --- Grip frames --------------------------------------------------------------------------------
grips = {}
for side in ("L", "R"):
	w, kn, knuckle, across, palm = hand_frame(side)
	origin = kn + knuckle * GRIP_U + palm * PALM_HALF
	# Blender axes of the empty: X, Y = knuckle (Godot -Z), Z = handle towards the thumb (Godot +Y).
	xb = knuckle.cross(across)
	e = bpy.data.objects.new("grip_" + side, None)
	e.empty_display_size = 0.05
	sc.collection.objects.link(e)
	m = Matrix((xb, knuckle, across)).transposed().to_4x4()
	m.translation = origin
	e.matrix_world = m
	bpy.context.view_layer.update()
	keep = e.matrix_world.copy()
	e.parent = arm
	e.parent_type = "BONE"
	e.parent_bone = side + "_Hand"
	bpy.context.view_layer.update()
	e.matrix_world = keep
	grips[side] = (e, origin, palm, across, knuckle)
	print("GRIP", side, "palm along X:", round(xb.dot(palm), 3))

# --- Previews --------------------------------------------------------------------------------
def render_previews(folder):
	os.makedirs(folder, exist_ok=True)
	sc.render.engine = "BLENDER_WORKBENCH"
	sc.display.shading.light = "STUDIO"
	sc.display.shading.color_type = "MATERIAL"
	sc.display.shading.show_cavity = False
	sc.display.shading.show_shadows = True
	sc.render.resolution_x = 900
	sc.render.resolution_y = 1100
	sc.render.film_transparent = False
	sc.world = bpy.data.worlds.new("w")
	sc.world.color = (0.22, 0.23, 0.25)
	cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
	sc.collection.objects.link(cam)
	sc.camera = cam

	def shot(name, target, direction, dist, lens=50, w=900, h=1100, ortho=0.0):
		sc.render.resolution_x, sc.render.resolution_y = w, h
		cam.data.lens = lens
		cam.data.type = "ORTHO" if ortho else "PERSP"
		cam.data.ortho_scale = ortho or 1.0
		d = Vector(direction).normalized()
		cam.location = target + d * dist
		cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
		sc.render.filepath = os.path.join(folder, name + ".png")
		bpy.ops.render.render(write_still=True)
	arm.data.pose_position = "POSE"
	apply_pose(POSES["hand_relax"])
	bpy.context.view_layer.update()
	body = Vector((MID, 0, 0.93))
	for nm, d in (("front", (0, -1, 0.1)), ("fl", (0.7, -0.75, 0.15)), ("side", (1, 0, 0.1)), ("back", (-0.3, 1, 0.15))):
		shot("t_" + nm, body, d, 4.2)
	shot("head", Vector((MID, -0.03, 1.66)), (0.5, -1, 0.15), 1.0, 60, 900, 900)
	# Standing as in the game (the idle).
	apply_pose({**idle_pose(0.0), **POSES["hand_relax"]})
	bpy.context.view_layer.update()
	for nm, d in (("front", (0, -1, 0.1)), ("fl", (0.7, -0.75, 0.15)), ("side", (1, 0, 0.1)), ("back", (-0.3, 1, 0.15))):
		shot("i_" + nm, body, d, 4.2)
	for nm, d in (("shf", (0.35, -1, 0.35)), ("shb", (-0.35, 1, 0.45)), ("shs", (1, 0.15, 0.2))):
		shot("i_" + nm, Vector((MID, 0, 1.38)), d, 1.5, 50, 900, 900)
	apply_pose(POSES["hand_relax"])
	bpy.context.view_layer.update()
	# Grip close ups: a handle of each radius in the right hand, the fist, the relaxed hand.
	for name, r in [("grip_%d" % g, g / 1000.0) for g in GRIPS] + [("fist", 0.0), ("relax", -1)]:
		apply_pose(POSES["hand_" + name] if r >= 0 and name != "fist" else POSES["hand_fist" if name == "fist" else "hand_relax"])
		bpy.context.view_layer.update()
		e, origin, palm, across, knuckle = grips["R"]
		gm = e.matrix_world
		handle = None
		if r > 0:
			bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.34, vertices=24)
			handle = bpy.context.active_object
			handle.data.materials.append(MAT["leather"])
			centre = gm.translation - gm.to_3x3().col[0].normalized() * r  # Right hand: the palm is -X.
			ax = gm.to_3x3().col[2].normalized()
			handle.matrix_world = Matrix.Translation(centre) @ ax.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Translation((0, 0, 0.08))
		hand_c = gm.translation
		pal = gm.to_3x3().col[0].normalized()
		kn = gm.to_3x3().col[1].normalized()
		for vn, d in (("a", -pal * 1.0 + Vector((0, -0.4, 0.3))), ("b", pal + Vector((0, -0.3, 0.2))), ("c", kn + Vector((0, 0, 0.4)))):
			shot("hand_%s_%s" % (name, vn), hand_c, d, 0.42, 60, 700, 700)
		# Along the handle from the thumb side (the handle cut short to a disc), and from the little finger's side.
		if handle:
			handle.scale.z = 0.2 / 0.34 * 0.5
			handle.matrix_world = Matrix.Translation(centre) @ ax.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, 0.3, 1))
		shot("hand_%s_d" % name, hand_c - kn * 0.02, gm.to_3x3().col[2].normalized(), 0.5, 60, 700, 700, ortho=0.26)
		shot("hand_%s_e" % name, hand_c - kn * 0.02, -gm.to_3x3().col[2].normalized(), 0.5, 60, 700, 700, ortho=0.26)
		if handle:
			bpy.data.objects.remove(handle)
	apply_pose({})
	arm.data.pose_position = "REST"


if PREVIEW:
	render_previews(PREVIEW)
	bpy.context.view_layer.update()

# --- Animations ---------------------------------------------------------------------------
if arm.animation_data is None:
	arm.animation_data_create()
for name in CLIPS:
	new = imported(os.path.join(WORK, "clips", SOURCE.get(name, name) + ".glb"))
	src = next((o for o in new if o.type == "ARMATURE" and o.animation_data and o.animation_data.action), None)
	act = src.animation_data.action
	act.name = name
	act.use_fake_user = True
	for o in new:
		bpy.data.objects.remove(o)


def channels(act):
	if hasattr(act, "fcurves") and len(act.fcurves):
		return list(act.fcurves)
	out = []
	for layer in getattr(act, "layers", []):
		for strip in layer.strips:
			for bag in strip.channelbags:
				out.extend(bag.fcurves)
	return out


def make_idle(frames=72):
	"""The calm idle of the game: standing at ease, arms down at the sides with the elbows a little bent, feet under the
	hips, slow breathing and a slight sway. (The Tripo idle is a fighting stance; it stays as "ready" for the start
	screen.)"""
	act = bpy.data.actions.new("idle")
	act.use_fake_user = True
	arm.animation_data.action = act
	if act.slots:
		arm.animation_data.action_slot = act.slots[0]
	for pb in arm.pose.bones:
		pb.rotation_mode = "QUATERNION"
		pb.rotation_quaternion = Quaternion()
		pb.location = (0, 0, 0)
		for f in (0, frames):
			pb.keyframe_insert("rotation_quaternion", frame=f)
			pb.keyframe_insert("location", frame=f)
	for f in range(0, frames + 1, 4):
		pose = idle_pose(2 * math.pi * f / frames)
		for bn, q in pose.items():
			pb = arm.pose.bones[bn]
			pb.rotation_quaternion = q
			pb.keyframe_insert("rotation_quaternion", frame=f)
	arm.animation_data.action = None


make_idle()
CLIPS.insert(0, "idle")
for name in LOOPS:
	act = bpy.data.actions[name]
	for fc in channels(act):
		if not (fc.data_path.endswith("location") and ('"Hip"' in fc.data_path or '"BoneRoot"' in fc.data_path)):
			continue
		kps = fc.keyframe_points
		if len(kps) < 2:
			continue
		x0, y0 = kps[0].co
		x1, y1 = kps[-1].co
		for kp in kps:
			d = y0 + (y1 - y0) * (kp.co.x - x0) / (x1 - x0)
			kp.co.y -= d - y0
			kp.handle_left.y -= d - y0
			kp.handle_right.y -= d - y0

# Ground: in every frame the hips move so the lowest sole point is on the ground; the run keeps its flight (one shift
# for the clip), "down" uses the lowest point of the whole body.
arm.data.pose_position = "POSE"
boots = next(o for o in slot_objs if o.name == "boots")
sole_groups = {boots.vertex_groups[n].index for n in ("L_Foot", "R_Foot", "L_ToeBase", "R_ToeBase")}
sole = np.array([any(g.group in sole_groups and g.weight > 0.5 for g in v.groups) for v in boots.data.vertices])
hip = arm.pose.bones["Hip"]


def lowest(objs_, mask=None):
	dg = bpy.context.evaluated_depsgraph_get()
	low = 1e9
	for o in objs_:
		ev = o.evaluated_get(dg)
		me = ev.to_mesh()
		zz = np.array([(o.matrix_world @ v.co).z for v in me.vertices])
		ev.to_mesh_clear()
		if mask is not None:
			zz = zz[mask]
		low = min(low, zz.min())
	return low


for name in CLIPS:
	act = bpy.data.actions[name]
	arm.animation_data.action = act
	if act.slots:
		arm.animation_data.action_slot = act.slots[0]
	f0, f1 = [int(round(x)) for x in act.frame_range]
	plan, lows = [], []
	for f in range(f0, f1 + 1):
		sc.frame_set(f)
		lowz = lowest(slot_objs) if name == "down" else lowest([boots], sole)
		lows.append(lowz)
		parent = hip.parent
		rest = hip.bone.matrix_local
		basis_frame = (parent.matrix @ parent.bone.matrix_local.inverted() @ rest) if parent else rest
		M = arm.matrix_world.to_3x3() @ basis_frame.to_3x3()
		plan.append((f, hip.location.copy() + M.inverted() @ Vector((0, 0, -lowz)), -lowz))
	if name == "run":
		plan = [(f, loc + M.inverted() @ Vector((0, 0, lw - min(lows))), -min(lows)) for (f, loc, _), lw in zip(plan, lows)]
	for f, loc, off in plan:
		hip.location = loc
		hip.keyframe_insert("location", frame=f)
	print("GROUND", name, "offset cm min %.1f max %.1f" % (100 * min(p[2] for p in plan), 100 * max(p[2] for p in plan)))

# Hand poses as one-frame clips with only the finger bones keyed.
arm.animation_data.action = None
for name, pose in POSES.items():
	act = bpy.data.actions.new(name)
	act.use_fake_user = True
	arm.animation_data.action = act
	for bn, q in pose.items():
		pb = arm.pose.bones[bn]
		pb.rotation_mode = "QUATERNION"
		pb.rotation_quaternion = q
		for f in (0, 1):
			pb.keyframe_insert("rotation_quaternion", frame=f)
	arm.animation_data.action = None
apply_pose({})

# --- Export ------------------------------------------------------------------------------
bpy.ops.object.select_all(action="DESELECT")
for o in [root, arm] + slot_objs + [grips["L"][0], grips["R"][0]]:
	o.select_set(True)
os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_format="GLB", export_animations=True,
	export_animation_mode="ACTIONS", export_force_sampling=True)
print("WROTE", OUT, os.path.getsize(OUT))
