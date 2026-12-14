"""Shared builder for the smooth stylised class models (Blender). A class script (stylized_mage.py, stylized_archer.py)
imports this module, calls init() with its palette, builds its outfit with the shape helpers and calls finish().
The warrior (stylized_warrior.py) was the first model made this way and still carries its own copy of these parts.

Every part is a closed loft, subdivided and shaded smooth, so nothing reads angular. Colours are flat: each material
is one palette role, so a skin in the game is a new colour per role (Skins in Godot) or, later, a new mesh for a slot.
Slots are separate meshes on one skeleton (the Tripo rig in art/warrior_src, the same for every class, so the clips
fit every model). Nothing held is part of a model: props go into the grip frames grip_L / grip_R (see HandGrip).

Hands: a palm with the four fingers joined into one mitten (on the Mid1-3 bones) and a thumb (Thumb1-3). The finger
poses are computed, not drawn, and exported as one-frame clips hand_relax, hand_fist, hand_grip_16 / _24 / _32.
The grip frame (empty grip_<side>, Godot axes): +Y along the handle towards the thumb, -Z towards the knuckles, origin
on the palm; the handle's centre lies `radius` further towards the palm (-X on the right hand, +X on the left).

Poses: arm_to() places a hand by inverse kinematics (where the handle's centre is and which way the handle points), so
a class can hold its weapon its own way in the idle, carry it through the walk and run, and get its own attack, ready
stance and show.
"""
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else ""
PREVIEW = ARGS[1] if len(ARGS) > 1 else ""
WORK = "art/warrior_src"
HEIGHT = 1.8
FPS = 24
GRIPS = [16, 24, 32]  # Handle radii (mm) with a pose of their own.
FIST_THUMB_CURL = -65  # Degrees the two outer thumb joints bend in a fist.
LEVEL = 1  # Subdivision levels at most.
IDLE_ARM_DROP = 78  # Degrees the arms come down from the T-pose in the calm idle.
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FRONT = -Y  # The models face -Y in Blender (+Z in Godot).

sc = None
arm = None
root = None
J = {}
MID = 0.0
MAT = {}
PARTS = []  # dicts: o, w (bone name or function(world co) -> {bone: w}), slot
LEFT = []


def smooth(t):
	t = min(1.0, max(0.0, t))
	return t * t * (3 - 2 * t)


def imported(path):
	before = set(bpy.data.objects)
	bpy.ops.import_scene.gltf(filepath=path)
	return [o for o in bpy.data.objects if o not in before]


def init(palette):
	"""Empty scene, the rig scaled to HEIGHT with its feet on the ground, one material per palette role
	(role -> (sRGB colour, metallic, roughness))."""
	global sc, arm, root, J, MID
	bpy.ops.wm.read_factory_settings(use_empty=True)
	sc = bpy.context.scene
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
	arm.animation_data_clear()
	arm.data.pose_position = "REST"
	bpy.context.view_layer.update()
	J = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
	pairs = [n[2:] for n in J if n.startswith("L_") and "R_" + n[2:] in J]
	MID = sum((J["L_" + n][0].x + J["R_" + n][0].x) / 2 for n in pairs) / len(pairs)
	for role, (col, metal, rough) in palette.items():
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
	for n in ("L_Upperarm", "L_Forearm", "L_Hand", "L_Thigh", "L_Calf", "L_Foot", "Spine02", "Head"):
		print("JOINT", n, tuple(round(c, 3) for c in J[n][0]))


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


# --- Shapes ------------------------------------------------------------------------------------------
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


def tube(name, path, radii, mat, weights, slot, thick, hint=Z, n=18):
	"""Open-ended tube with a wall `thick` thick (a wide sleeve, a quiver): outer and inner surface, joined at the
	ends, so its mouth shows an edge and the inside."""
	outer, inner = [], []
	for i, c in enumerate(path):
		t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
		_, u, v = frame_of(t, hint)
		ru, rv = radii[i]
		outer.append(sring(c, u, v, ru, rv, n))
		inner.append(sring(c, u, v, ru - thick, rv - thick, n))
	return loft(name, outer + inner[::-1], mat, weights, slot, loop=True)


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
	thick outward. lift(degrees along the arc from its nearer end, z) -> metres raises points."""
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


# --- Weights -----------------------------------------------------------------------------------------
def chain(bones, zone=0.03, tail=None, raw=False, pts=None):
	"""Weights along a chain of bones: each vertex goes to the bone nearest along the chain, blended over `zone` metres
	either side of each joint, so the limb bends at the joint and stays rigid between. pts: the joints (the bones'
	heads and the last one's tail) where a part is drawn in another pose than the rest (bound in that pose)."""
	at = jr if raw else j
	if pts is None:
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


def skirt_weights(z_top=1.0, z_full=0.84, cy=-0.02, calf_from=None):
	"""Cloth round both legs: the top on the pelvis; lower down each thigh by the cosine of the angle round the body, so
	each side goes with its own leg and the front and back halfway with both, smoothly (no rigid panels). calf_from:
	below this height a long hem starts to follow the calves too (a robe to the shins), fully 25 cm lower."""
	def w(p):
		t = smooth((z_top - p.z) / (z_top - z_full))
		ang = math.atan2(p.y - cy, p.x - MID)
		u = 0.5 + 0.5 * math.cos(ang)
		ws = {"Pelvis": 1 - t, "L_Thigh": t * u, "R_Thigh": t * (1 - u)}
		if calf_from is not None and p.z < calf_from:
			c = smooth((calf_from - p.z) / 0.25) * 0.5
			ws = {"Pelvis": ws["Pelvis"], "L_Thigh": ws["L_Thigh"] * (1 - c), "R_Thigh": ws["R_Thigh"] * (1 - c),
				"L_Calf": ws["L_Thigh"] * c, "R_Calf": ws["R_Thigh"] * c}
		return {b: v for b, v in ws.items() if v > 1e-4}
	return w


TORSO_W = zchain([("Pelvis", 1.05), ("Waist", 1.15), ("Spine01", 1.26), ("Spine02", None)], 0.06)
NECK_W = zchain([("Spine02", 1.53), ("NeckTwist01", 1.6), ("Head", None)], 0.04)

# --- Head --------------------------------------------------------------------------------------------
hc = Vector((0, -0.035, 1.70))  # Centre of the head; x is set to MID by head().
HEAD = [(1.578, 0.042, 0.05, 0.042, -0.012), (1.6, 0.07, 0.085, 0.07, -0.008), (1.635, 0.086, 0.1, 0.086, -0.004),
	(1.685, 0.095, 0.106, 0.098), (1.735, 0.096, 0.103, 0.1), (1.78, 0.084, 0.088, 0.089), (1.812, 0.055, 0.057, 0.06)]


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


def head(brows=False):
	"""Head, nose, eyes, ears and neck (slot body)."""
	hc.x = MID
	column("head", hc, HEAD, "skin", "Head", "body", top=1.83, bottom=1.568)
	sweep("nose", [Vector((MID, hc.y - 0.094, 1.69)), Vector((MID, hc.y - 0.118, 1.672))], [(0.017, 0.014), (0.015, 0.012)],
		"skin", "Head", "body", hint=Y, n=12)
	for s in (-1, 1):
		e = Vector((MID + s * 0.037, hc.y - 0.093, 1.705))
		sweep("eye", [e + Y * 0.004, e - Y * 0.006], [(0.011, 0.013), (0.011, 0.013)], "eye", "Head", "body", hint=Z, n=12)
		sweep("ear", [Vector((MID + s * 0.094, hc.y + 0.005, 1.7)), Vector((MID + s * 0.104, hc.y + 0.008, 1.7))],
			[(0.03, 0.02), (0.026, 0.017)], "skin", "Head", "body", hint=Z, n=12)
		if brows:
			b0 = head_point(1.728, math.radians(-90 + s * 12), 0.002)
			b1 = head_point(1.732, math.radians(-90 + s * 34), 0.001)
			sweep("brow", [b0, b1], [(0.006, 0.006), (0.005, 0.005)], "hair", "Head", "body", hint=Z, n=10)
	sweep("neck", [Vector((MID, -0.012, 1.49)), Vector((MID, -0.022, 1.6))], [(0.05, 0.048), (0.048, 0.046)], "skin", NECK_W, "body", hint=Y)


def beard(a0=-174, a1=-6, segs=28, rows=7, thick=0.013, top=1.643, point=0.0):
	"""A full beard grown on the face: thickest at the chin, thinning to nothing at its top edge and at its ends, where
	it sinks 3 mm under the skin, so it has no rim. point: metres it hangs below the chin in a rounded point."""
	rings = []
	for i in range(segs + 1):
		a = a0 + (a1 - a0) * i / segs
		ang = math.radians(a)
		s = abs(math.sin(ang))
		end = smooth(min(a - a0, a1 - a) / 14.0)
		z_top = top + (1 - s) * 0.068
		z_bot = 1.566 + (1 - s) * 0.05
		outer, inner = [], []
		for k in range(rows + 1):
			t = k / rows
			z = z_bot + (z_top - z_bot) * t
			th = (0.006 + thick * s * s) * (1 - t) ** 0.8 * end
			outer.append(head_point(z, ang, th - 0.003 + 0.004 * (1 - t) * end))
			inner.append(head_point(z, ang, -0.003))
		chin = head_point(z_bot - 0.01 * s, ang, -0.01) + Vector((0, 0, -0.006 * s * end))
		if point:
			# The front hangs lower and comes forward a little: a pointed beard.
			hang = point * s ** 6 * end
			low = head_point(z_bot, ang, thick * 0.6 * s * s * end) + Vector((0, -0.012 * hang / point, -hang))
			rings.append([chin + Vector((0, -0.01 * s ** 6, -hang * 0.9))] + [low] + outer + inner[::-1])
		else:
			rings.append([chin] + outer + inner[::-1])
	return loft("beard", rings, "hair", "Head", "body")


def hair(prof, a0=-20, a1=200, thick=0.01, mat="hair", segs=22):
	return arc_shell("hair", hc + Vector((0, 0.004, 0)), prof, a0, a1, thick, mat, "Head", "body", segs=segs)


def crown(out=0.009, mat="hair", n=28):
	"""Hair over the top of the head (with hair() round the sides it leaves no bald patch): a cap from 1.745 m up, its
	lower edge sunk into the head."""
	angs = [2 * math.pi * i / n for i in range(n)]
	rings = [[head_point(1.735, a, -0.004) for a in angs]]
	for z in (1.75, 1.775, 1.795, 1.81):
		rings.append([head_point(z, a, out) for a in angs])
	top = Vector((hc.x, hc.y + 0.004, 1.826 + out * 0.6))
	rings.append([top + Vector((0.03 * math.cos(a), 0.032 * math.sin(a), -0.006)) for a in angs])
	rings.append([top])
	return loft("crown", rings, mat, "Head", "body")


# --- Hands -------------------------------------------------------------------------------------------
PALM_HALF = 0.02
FING_HALF = 0.0135
THUMB_R = 0.0155
MITT_HALF = 0.046
GRIP_U = -0.028
SINK = 0.006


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


def build_hand(side, mat="glove"):
	w, kn, knuckle, across, palm = hand_frame(side)
	slot = "hand_" + side
	m2, m3, tip = jr(side + "_Mid2"), jr(side + "_Mid3"), jr(side + "_Mid3", True) + knuckle * 0.006
	path = [w - knuckle * 0.012, w + knuckle * 0.02, kn.lerp(w, 0.35), kn, m2, m3, tip]
	radii = [(MITT_HALF - 0.008, PALM_HALF), (MITT_HALF - 0.003, PALM_HALF), (MITT_HALF, PALM_HALF), (MITT_HALF, FING_HALF + 0.001),
		(MITT_HALF - 0.001, FING_HALF), (MITT_HALF - 0.003, FING_HALF - 0.001), (MITT_HALF - 0.007, FING_HALF - 0.002)]
	sweep("mitten", path, radii, mat, chain([side + "_Hand", side + "_Mid1", side + "_Mid2", side + "_Mid3"], zone=0.014,
		tail=tip, raw=True), slot, n=20, p=2.8, u_dirs=[across] * len(path))
	t1, t2, t3, tt = jr(side + "_Thumb1"), jr(side + "_Thumb2"), jr(side + "_Thumb3"), jr(side + "_Thumb3", True)
	td = (t2 - t1).normalized()
	tt = tt + (tt - t3).normalized() * 0.004
	start = t1 - td * 0.012 - palm * 0.004
	sweep("thumb", [start, t1, t2, t3, tt], [(THUMB_R + 0.002, THUMB_R)] + [(THUMB_R, THUMB_R)] * 2 + [(THUMB_R - 0.001, THUMB_R - 0.0015),
		(THUMB_R - 0.003, THUMB_R - 0.004)], mat, chain([side + "_Hand", side + "_Thumb1", side + "_Thumb2", side + "_Thumb3"],
		zone=0.012, tail=tt, raw=True), slot, hint=palm, n=14)


def hanging_arm(side):
	"""Shoulder, elbow and wrist of one side with the arm hanging as in the plain idle (the forearm left straight), and the
	upper arm's direction then."""
	sh, el, wr, ad, ub, fb, cb = arm_joints(side)
	hang = arm_hang(1 if side == "L" else -1) @ ad
	el_h = sh + hang * (el - sh).length
	return sh, el_h, el_h + hang * (wr - el).length, hang


def hanging_sleeve(side, mat, radii, sleeve_end=0.05):
	"""The shoulder (from the collarbone over the joint) and the sleeve to just below the elbow, drawn for the arm hanging
	at the side and meant to be bound in the plain idle (finish(bind=[..., "arm_L", "arm_R"])): standing, the cloth
	sits as drawn instead of being twisted down from the T-pose. Both in the slot arm_<side>. radii: the sleeve's
	(top, middle, elbow, end)."""
	sh, el, wr, ad, ub, fb, cb = arm_joints(side)
	sh_, el_h, wr_h, hang = hanging_arm(side)
	sg = 1 if side == "L" else -1
	cl = jr(cb)
	pts = [cl, sh, el_h, wr_h]
	sweep("shoulder", [cl + Vector((0, -0.008, 0.0)), cl.lerp(sh, 0.55) + Vector((0, -0.004, 0.006)),
		sh + Vector((0.008 * sg, 0, 0.0)), sh + hang * 0.05], [(0.05, 0.062), (0.06, 0.066), (0.064, 0.064), radii[0]], mat,
		chain([cb, ub], zone=0.09, pts=pts[:3]), "arm_" + side, hint=Y)
	sweep("sleeve", [sh + hang * 0.02, sh.lerp(el_h, 0.5), el_h, el_h + hang * sleeve_end], list(radii), mat,
		chain([cb, ub, fb], zone=0.08, pts=pts), "arm_" + side, hint=Y)


def arm_joints(side):
	"""Shoulder, elbow, wrist of one side (the rig's own), the arm's direction, its bones, the collarbone bone."""
	sh, el, wr = jr(side + "_Upperarm"), jr(side + "_Forearm"), jr(side + "_Hand")
	return sh, el, wr, (el - sh).normalized(), side + "_Upperarm", side + "_Forearm", side + "_Clavicle"


# --- Legs --------------------------------------------------------------------------------------------
def build_leg(trousers="trousers", boot="boot", cuff="leather", sole="leather", boot_top=0.22, trouser_r=None, cuff_on=True):
	"""Left leg: trousers from the hip to the boot, a boot with a turned-down cuff, a rounded foot on a flat sole."""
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
	r = trouser_r or [(0.084, 0.084), (0.082, 0.082), (0.075, 0.077), (0.064, 0.066), (0.06, 0.062), (0.052, 0.054)]
	sweep("trouser", [hp + Vector((-0.012, 0, 0.07)), hp, hp.lerp(kn, 0.5), kn, kn.lerp(an, 0.5), an + Z * 0.07], r, trousers, leg_w,
		"legs", hint=X)
	sd = (kn - an).normalized()
	top = an + sd * boot_top
	sweep("boot_shaft", [an - sd * 0.02, an + sd * min(0.12, boot_top * 0.55), top], [(0.064, 0.066), (0.066, 0.068), (0.068, 0.07)], boot,
		"L_Calf", "boots", hint=X, cap=True)
	if cuff_on:
		sweep("boot_cuff", [top - sd * 0.035, top + sd * 0.012], [(0.073, 0.075), (0.074, 0.076)], cuff, "L_Calf", "boots", hint=X, n=18)
	ball, toe_end = j("L_ToeBase"), j("L_ToeBase", True)
	fwd = Vector((toe_end.x - an.x, toe_end.y - an.y, 0)).normalized()
	side_v = Vector((-fwd.y, fwd.x, 0))
	base = Vector((an.x, an.y, 0))
	foot_w = chain(["L_Foot", "L_ToeBase"], zone=0.035)
	FOOT = [(-0.085, 0.0, 0.045), (-0.078, 0.034, 0.08), (-0.055, 0.045, 0.12), (-0.01, 0.05, 0.15), (0.04, 0.052, 0.115),
		(0.095, 0.056, 0.082), (0.14, 0.055, 0.068), (0.175, 0.048, 0.058), (0.198, 0.034, 0.048), (0.21, 0.0, 0.035)]

	def foot_ring(d, hw, h, z0, k=14):
		c = base + fwd * d
		if hw == 0.0:
			return [c + Z * (z0 + h * 0.45)]
		pts = []
		for i in range(k):
			a = 2 * math.pi * i / k
			ca, sa = math.cos(a), math.sin(a)
			x = math.copysign(abs(ca) ** 0.7, ca)
			zz = z0 + (h * 0.45 + h * 0.55 * sa if sa > 0 else h * 0.45 * (1 - abs(sa) ** 0.4))
			pts.append(c + side_v * (hw * x) + Z * zz)
		return pts
	loft("boot_foot", [foot_ring(d, hw, h, 0.016) for d, hw, h in FOOT], boot, foot_w, "boots")
	loft("boot_sole", [foot_ring(d, hw + (0.004 if hw else 0), 0.024, 0.0) for d, hw, h in FOOT], sole, foot_w, "boots")


# --- Assembly ----------------------------------------------------------------------------------------
def _apply_modifiers(parts):
	for d in parts:
		o = d["o"]
		bpy.context.view_layer.objects.active = o
		for m in list(o.modifiers):
			bpy.ops.object.modifier_apply(modifier=m.name)


def swap(name):
	if name.startswith("L_"):
		return "R_" + name[2:]
	if name.startswith("R_"):
		return "L_" + name[2:]
	if name.endswith("_L"):
		return name[:-2] + "_R"
	return name


def mirrored_left(build_left):
	"""Builds the left-side parts with build_left() and adds their mirror images for the right side."""
	n0 = len(PARTS)
	build_left()
	left = PARTS[n0:]
	for d in PARTS:
		d["o"].select_set(True)
	bpy.context.view_layer.objects.active = PARTS[0]["o"]
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	bpy.ops.object.select_all(action="DESELECT")
	_apply_modifiers(PARTS)
	out = []
	for d in left:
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
		out.append({"o": c, "w": w2, "slot": swap(d["slot"])})
	PARTS.extend(out)


def per_side(build):
	"""Parts built separately for each side on the rig's own joints (the arms and hands): build("L"), build("R")."""
	n1 = len(PARTS)
	build("L")
	build("R")
	_apply_modifiers(PARTS[n1:])


def late(build):
	"""Parts built after the mirror that belong to one side only (a quiver): build(), modifiers applied."""
	n1 = len(PARTS)
	build()
	_apply_modifiers(PARTS[n1:])


# --- Poses -------------------------------------------------------------------------------------------
def bone_rot(name):
	return (arm.matrix_world @ arm.data.bones[name].matrix_local).to_3x3().normalized()


def local_axis_rot(name, axis, a):
	return Quaternion((bone_rot(name).inverted() @ axis).normalized(), a)


def world_to_local(name, D, Dp=None):
	"""Local rotation of a bone whose world rotation (from rest) is D, its parent's being Dp."""
	M = bone_rot(name)
	P = Dp if Dp is not None else Matrix.Identity(3)
	return (M.inverted() @ P.inverted() @ D @ M).to_quaternion()


def apply_pose(pose):
	for pb in arm.pose.bones:
		pb.rotation_mode = "QUATERNION"
		pb.rotation_quaternion = pose.get(pb.name, Quaternion())
		pb.location = (0, 0, 0)


def posed(pose, bone):
	"""World rotation from rest and head position of `bone` in `pose`."""
	arm.data.pose_position = "POSE"
	apply_pose(pose)
	bpy.context.view_layer.update()
	pb = arm.pose.bones[bone]
	D = (arm.matrix_world @ pb.matrix).to_3x3().normalized() @ bone_rot(bone).inverted()
	head_ = arm.matrix_world @ pb.head
	apply_pose({})
	arm.data.pose_position = "REST"
	bpy.context.view_layer.update()
	return D, head_


def arm_hang(sg, drop=IDLE_ARM_DROP):
	"""World rotation that brings an arm from the T-pose down to the side (about the front axis) and then a little
	forward, so the hands clear a skirt: the calm idle's arm. sg = 1 for the left arm, -1 for the right."""
	return Matrix.Rotation(-math.radians(8) * sg, 3, Z) @ Matrix.Rotation(math.radians(drop) * sg, 3, Y)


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


def spine_turn(deg_z=0.0, deg_x=0.0, share=(0.3, 0.35, 0.35)):
	"""The torso turned about the vertical (deg_z, + turns the left shoulder back) and bent forward (deg_x, + leans
	forward), spread over Waist, Spine01 and Spine02; the head turns back by the same amount to keep looking ahead."""
	pose = {}
	for b, s in zip(("Waist", "Spine01", "Spine02"), share):
		R = Matrix.Rotation(math.radians(deg_z * s), 3, Z) @ Matrix.Rotation(-math.radians(deg_x * s), 3, X)
		pose[b] = (bone_rot(b).inverted() @ R @ bone_rot(b)).to_quaternion()
	D, _ = posed(pose, "Spine02")
	pose["NeckTwist01"] = world_to_local("NeckTwist01", Matrix.Identity(3), D)  # Back to looking ahead.
	return pose


def grip_offset(side, r):
	"""From the wrist to the centre of a handle of radius r in the hand, at rest."""
	w, kn, knuckle, across, palm = hand_frame(side)
	return kn + knuckle * GRIP_U + palm * (PALM_HALF + r) - w


def arm_to(side, base, grip, handle, pole=None, r=0.02, wrist=40.0, name=""):
	"""Bone rotations that put the centre of a handle of radius r in `side`'s hand at the point `grip`, the handle
	pointing along `handle` (towards the thumb), with the elbow towards `pole` (default: down and out). base is the
	rest of the pose (the torso), which moves the shoulder. The forearm rolls to bring the handle round, and the wrist
	bends up to `wrist` degrees for the rest (a handle can only lie across the forearm otherwise). Returns base with
	the arm's bones added."""
	sg = 1 if side == "L" else -1
	up, fo, ha = side + "_Upperarm", side + "_Forearm", side + "_Hand"
	Dp, S = posed({b: q for b, q in base.items() if b not in (up, fo, ha)}, up)
	Lu = (jr(fo) - jr(up)).length
	Lf = (jr(ha) - jr(fo)).length
	u0 = (jr(fo) - jr(up)).normalized()
	f0 = (jr(ha) - jr(fo)).normalized()
	h0 = u0.cross(FRONT).normalized()
	w, kn, knuckle, across, palm = hand_frame(side)
	handle = handle.normalized()
	pole = (pole if pole is not None else Vector((0.6 * sg, 0.2, -1))).normalized()
	off = grip_offset(side, r)
	Wh = Matrix.Identity(3)
	for _ in range(8):
		T = grip - Wh @ off
		d = T - S
		dist = min(d.length, Lu + Lf - 1e-4)
		n = d.normalized()
		ca = max(-1.0, min(1.0, (Lu * Lu + dist * dist - Lf * Lf) / (2 * Lu * dist)))
		p = (pole - n * pole.dot(n)).normalized()
		E = S + n * (Lu * ca) + p * (Lu * math.sqrt(max(0.0, 1 - ca * ca)))
		ud = (E - S).normalized()
		fd = (S + n * dist - E).normalized()
		h = ud.cross(fd)
		h = h.normalized() if h.length > 1e-4 else ud.cross(p).normalized()
		Wu = Matrix((ud, h, ud.cross(h))).transposed() @ Matrix((u0, h0, u0.cross(h0))).transposed().inverted()
		Wf = Matrix.Rotation(ud.angle(fd), 3, h) @ Wu
		Wf = (Wf @ f0).rotation_difference(fd).to_matrix() @ Wf
		cur = Wf @ across
		cur = (cur - fd * cur.dot(fd)).normalized()
		want = (handle - fd * handle.dot(fd))
		if want.length > 1e-4:
			want.normalize()
			ang = cur.angle(want)
			if cur.cross(want).dot(fd) < 0:
				ang = -ang
			Wf = Matrix.Rotation(ang, 3, fd) @ Wf
		Wh = Wf.copy()
		cur = Wh @ across
		rest = cur.angle(handle)
		if rest > 1e-3 and wrist > 0:
			Wh = Matrix.Rotation(min(rest, math.radians(wrist)), 3, cur.cross(handle).normalized()) @ Wf
	pose = dict(base)
	pose[up] = world_to_local(up, Wu, Dp)
	pose[fo] = world_to_local(fo, Wf, Wu)
	pose[ha] = world_to_local(ha, Wh, Wf)
	# Check: where the handle really ends up in the pose.
	D, wr = posed(pose, ha)
	got = wr + D @ off
	print("ARM %s %s grip off by %.1f cm, handle off by %.0f deg" % (name, side, (got - grip).length * 100,
		math.degrees((D @ across).angle(handle))))
	return pose


# --- Finger poses ------------------------------------------------------------------------------------
def rot2(v, a):
	c, s = math.cos(a), math.sin(a)
	return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def solve_fingers(side, r):
	"""Angles (radians) of Mid1, Mid2, Mid3 that wrap the mitten round a handle of radius r."""
	w, kn, knuckle, across, palm = hand_frame(side)
	pts = [kn, jr(side + "_Mid2"), jr(side + "_Mid3"), jr(side + "_Mid3", True) + knuckle * 0.006]
	P = [((p - kn).dot(knuckle), (p - kn).dot(palm)) for p in pts]
	if r <= 0:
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
		return all(math.hypot(x - cen[0], y - cen[1]) >= R - SINK for kk in range(i, 3) for x, y in inner(cur, kk))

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
	"""Rotation of the thumb that lays it round the far side of the handle, over the fingers."""
	w, kn, knuckle, across, palm = hand_frame(side)
	t1, t2, t3, tt = jr(side + "_Thumb1"), jr(side + "_Thumb2"), jr(side + "_Thumb3"), jr(side + "_Thumb3", True)
	rr = max(r, 0.006)
	cen = kn + knuckle * GRIP_U + palm * (PALM_HALF + (r if r > 0 else 0.004))
	fing3 = [kn + knuckle * u + palm * v for u, v in finger_pts2]

	def dist_axis(p):
		d = p - cen
		return (d - across * d.dot(across)).length

	def near_fingers(p):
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
		front = (fing3[1] + fing3[2]) * 0.5 + knuckle * (FING_HALF + THUMB_R)
		front = front - across * (front - kn).dot(across) - across * math.copysign(MITT_HALF * 0.25, off)
		R = (tt - t1).rotation_difference(front - t1).to_matrix()
		return R, math.radians(FIST_THUMB_CURL), curl_axis0
	best = None
	for al in range(-30, 151, 5):
		Ra = Matrix.Rotation(math.radians(al), 3, fa)
		for be in range(-15, 16, 5):
			R = Matrix.Rotation(math.radians(be), 3, knuckle) @ Ra
			p2, p3, pt = [t1 + R @ (p - t1) for p in (t2, t3, tt)]
			cax = R @ curl_axis0
			for ga in range(-90, 1, 10):
				g = math.radians(ga)
				q3 = rotate_about(p3, p2, cax, g)
				qt = rotate_about(rotate_about(pt, p2, cax, g), q3, cax, g)
				samples = [p2] + [p2.lerp(q3, s) for s in (0.5, 1.0)] + [q3.lerp(qt, s) for s in (0.5, 1.0)]
				cost = 0.0
				for s in samples:
					da = dist_axis(s)
					cost += da + 0.2 * max(0.0, rr + THUMB_R + 0.001 - da) / 0.001
					cost += 0.2 * max(0.0, FING_HALF + THUMB_R - 0.002 - near_fingers(s)) / 0.001
					cost += 1.0 if in_palm(s) else 0.0
				cost += 3.0 * (qt - target).length
				cost += 0.03 * (abs(al) + abs(be) + abs(ga)) / 90.0
				if best is None or cost < best[0]:
					best = (cost, al, be, ga)
	_, al, be, ga = best
	R = Matrix.Rotation(math.radians(be), 3, knuckle) @ Matrix.Rotation(math.radians(al), 3, fa)
	return R, math.radians(ga), curl_axis0


def hand_pose(side, r, amount=1.0):
	"""Local rotations (bone name -> quaternion) for the hand closed round a handle of radius r (0 = fist)."""
	w, kn, knuckle, across, palm = hand_frame(side)
	angles, cur = solve_fingers(side, r)
	fa = knuckle.cross(palm).normalized()
	pose = {}
	for i, b in enumerate(("Mid1", "Mid2", "Mid3")):
		pose[side + "_" + b] = local_axis_rot(side + "_" + b, fa, angles[i] * amount)
		for other in ("Index", "Ring", "Pinky"):
			pose[side + "_" + other + b[-1]] = local_axis_rot(side + "_" + other + b[-1], fa, angles[i] * amount)
	R, ga, cax = solve_thumb(side, r, cur)
	R = Quaternion().slerp(R.to_quaternion(), amount).to_matrix()
	M = bone_rot(side + "_Thumb1")
	pose[side + "_Thumb1"] = (M.inverted() @ R @ M).to_quaternion()
	for b in ("Thumb2", "Thumb3"):
		pose[side + "_" + b] = local_axis_rot(side + "_" + b, cax, ga * amount)
	return pose


# --- Finish ------------------------------------------------------------------------------------------
def check(o):
	bm = bmesh.new()
	bm.from_mesh(o.data)
	tris = sum(len(f.verts) - 2 for f in bm.faces)
	print("SLOT", o.name, tris, "tris; open edges", sum(e.is_boundary for e in bm.edges), "materials", [m.name for m in o.data.materials])
	bm.free()
	return tris


def bind_in(o, pose):
	"""Moves the rest shape of a skinned object so that `pose` shows it exactly as it was built."""
	arm.data.pose_position = "POSE"
	apply_pose(pose)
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


def channels(act):
	if hasattr(act, "fcurves") and len(act.fcurves):
		return list(act.fcurves)
	out = []
	for layer in getattr(act, "layers", []):
		for strip in layer.strips:
			for bag in strip.channelbags:
				out.extend(bag.fcurves)
	return out


def drop_bones(act, bones):
	"""Removes every channel of these bones from an action."""
	for layer in getattr(act, "layers", []):
		for strip in layer.strips:
			for bag in strip.channelbags:
				for fc in list(bag.fcurves):
					if any('"%s"' % b in fc.data_path for b in bones):
						bag.fcurves.remove(fc)
	if hasattr(act, "fcurves"):
		for fc in list(act.fcurves):
			if any('"%s"' % b in fc.data_path for b in bones):
				act.fcurves.remove(fc)


def key_pose(pose, f, prev=None):
	"""Keys every bone at frame f (identity for bones the pose leaves out); quaternions kept on the side of prev."""
	for pb in arm.pose.bones:
		pb.rotation_mode = "QUATERNION"
		q = pose.get(pb.name, Quaternion()).copy()
		if prev is not None and prev.get(pb.name, Quaternion()).dot(q) < 0:
			q.negate()
		pb.rotation_quaternion = q
		pb.location = (0, 0, 0)
		pb.keyframe_insert("rotation_quaternion", frame=f)
		pb.keyframe_insert("location", frame=f)


def make_clip(name, keys):
	"""An action from keyed poses: keys = [(frame, pose), ...]."""
	if bpy.data.actions.get(name):
		bpy.data.actions.remove(bpy.data.actions[name])
	act = bpy.data.actions.new(name)
	act.use_fake_user = True
	if arm.animation_data is None:
		arm.animation_data_create()
	arm.animation_data.action = act
	if act.slots:
		arm.animation_data.action_slot = act.slots[0]
	prev = None
	for f, pose in keys:
		key_pose(pose, f, prev)
		prev = {b: arm.pose.bones[b].rotation_quaternion.copy() for b in pose}
	arm.animation_data.action = None
	return act


def key_bones(act, pose, bones):
	"""Keys these bones of an action to a fixed pose over its whole length (after drop_bones)."""
	arm.animation_data.action = act
	if act.slots:
		arm.animation_data.action_slot = act.slots[0]
	f0, f1 = [int(round(x)) for x in act.frame_range]
	for b in bones:
		pb = arm.pose.bones[b]
		pb.rotation_mode = "QUATERNION"
		pb.rotation_quaternion = pose.get(b, Quaternion())
		for f in (f0, f1):
			pb.keyframe_insert("rotation_quaternion", frame=f)
	arm.animation_data.action = None


def finish(bind=(), hold=None, carry=("walk", "run"), clips=None, idle_extra=None, preview_props=None):
	"""Weights, slots, skinning, hand poses, grip frames, previews, animations, grounding and export.
	bind: slots bound in the plain idle (drawn for the hanging arms). hold: function(phase) -> pose of the arm that holds the
	weapon in the idle (its bones replace the idle's). carry: imported clips in which that arm keeps the hold pose.
	clips: name -> [(frame, pose)] for clips of the class's own (attack, ready, show) that replace the imported ones.
	preview_props: function(pose name) -> objects to show in the previews (the class's weapon), removed after."""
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
	print("TOTAL TRIS", sum(check(o) for o in slot_objs))
	for o in slot_objs:
		o.data.transform(arm.matrix_world.inverted())
		o.parent = arm
		o.matrix_world = arm.matrix_world.copy()
		mod = o.modifiers.new("arm", "ARMATURE")
		mod.object = arm
	bpy.context.view_layer.update()

	POSES = {}
	for side in ("L", "R"):
		POSES.setdefault("hand_fist", {}).update(hand_pose(side, 0.0))
		for g in GRIPS:
			POSES.setdefault("hand_grip_%d" % g, {}).update(hand_pose(side, g / 1000.0))
		POSES.setdefault("hand_relax", {}).update(hand_pose(side, 0.024, 0.3))

	def idle_full(ph):
		pose = idle_pose(ph)
		if hold:
			pose.update(hold(ph))
		if idle_extra:
			pose.update(idle_extra(ph))
		return pose
	# Bound in the plain idle (both arms hanging), so the rest shape stays symmetric; the arm that holds the weapon
	# moves its side only by its share of the weights.
	for s in bind:
		bind_in(next(o for o in slot_objs if o.name == s), idle_pose(0.0))

	grips = {}
	for side in ("L", "R"):
		w, kn, knuckle, across, palm = hand_frame(side)
		origin = kn + knuckle * GRIP_U + palm * PALM_HALF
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
		grips[side] = e

	if PREVIEW:
		render_previews(PREVIEW, POSES, idle_full, clips or {}, grips, preview_props)

	# Animations: the clips from the rig, the calm idle made here, the class's own clips.
	if arm.animation_data is None:
		arm.animation_data_create()
	names = ["ready", "walk", "run", "attack", "block", "down", "show"]
	source = {"walk": "walk_plain", "ready": "idle"}
	for name in names:
		if clips and name in clips:
			continue
		new = imported(os.path.join(WORK, "clips", source.get(name, name) + ".glb"))
		src = next((o for o in new if o.type == "ARMATURE" and o.animation_data and o.animation_data.action), None)
		act = src.animation_data.action
		act.name = name
		act.use_fake_user = True
		for o in new:
			bpy.data.objects.remove(o)
	make_clip("idle", [(f, {**idle_full(2 * math.pi * f / 72)}) for f in range(0, 73, 4)])
	for name, keys in (clips or {}).items():
		make_clip(name, keys)
	if hold:
		held = hold(0.0)
		bones = [b for b in held if b.endswith(("_Upperarm", "_Forearm", "_Hand"))]
		for name in carry:
			act = bpy.data.actions[name]
			drop_bones(act, bones)
			key_bones(act, held, bones)
	names = ["idle"] + names
	for name in ("idle", "ready", "walk", "run", "block"):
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
	ground(slot_objs, names)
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
	bpy.ops.object.select_all(action="DESELECT")
	for o in [root, arm] + slot_objs + [grips["L"], grips["R"]]:
		o.select_set(True)
	os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_format="GLB", export_animations=True,
		export_animation_mode="ACTIONS", export_force_sampling=True)
	print("WROTE", OUT, os.path.getsize(OUT))


def ground(slot_objs, names):
	"""In every frame the hips move so the lowest sole point is on the ground; the run keeps its flight (one shift for
	the clip), "down" uses the lowest point of the whole body."""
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
	for name in names:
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


def render_previews(folder, POSES, idle_full, clips, grips, preview_props):
	os.makedirs(folder, exist_ok=True)
	sc.render.engine = "BLENDER_WORKBENCH"
	sc.display.shading.light = "STUDIO"
	sc.display.shading.color_type = "MATERIAL"
	sc.display.shading.show_cavity = False
	sc.display.shading.show_shadows = True
	sc.render.film_transparent = False
	sc.world = bpy.data.worlds.new("w")
	sc.world.color = (0.22, 0.23, 0.25)
	cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
	sc.collection.objects.link(cam)
	sc.camera = cam

	def shot(name, target, direction, dist, lens=50, w=900, h=1100):
		sc.render.resolution_x, sc.render.resolution_y = w, h
		cam.data.lens = lens
		d = Vector(direction).normalized()
		cam.location = target + d * dist
		cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
		sc.render.filepath = os.path.join(folder, name + ".png")
		bpy.ops.render.render(write_still=True)

	def show(name, pose, views):
		arm.data.pose_position = "POSE"
		apply_pose(pose)
		bpy.context.view_layer.update()
		extra = preview_props(name) if preview_props else []
		bpy.context.view_layer.update()
		for vn, d in views:
			shot(name + "_" + vn, Vector((MID, 0, 0.93)), d, 4.2)
		for o in extra:
			bpy.data.objects.remove(o)
		apply_pose({})
		arm.data.pose_position = "REST"
		bpy.context.view_layer.update()
	ALL = (("front", (0, -1, 0.1)), ("fl", (0.7, -0.75, 0.15)), ("side", (1, 0, 0.1)), ("back", (-0.3, 1, 0.15)))
	show("t", POSES["hand_relax"], ALL)
	arm.data.pose_position = "POSE"
	apply_pose(POSES["hand_relax"])
	bpy.context.view_layer.update()
	shot("head", Vector((MID, -0.03, 1.66)), (0.5, -1, 0.15), 1.0, 60, 900, 900)
	apply_pose({})
	show("idle", {**idle_full(0.0), **POSES["hand_grip_16"]}, ALL)
	for name, keys in clips.items():
		for f, pose in keys:
			show("%s_%02d" % (name, f), {**pose, **POSES["hand_grip_16"]}, (("fl", (0.7, -0.75, 0.15)), ("side", (1, 0, 0.1))))


def prop_object(name, side, parts, mat):
	"""A preview prop in a hand's grip frame: parts = [(kind, size, Godot position)], kind cyl (radius, length along
	the handle) or ball (radius). Godot (x, y, z) in the grip frame is Blender (x, -z, y) of the empty."""
	e = bpy.data.objects[("grip_" + side)]
	r_off = (-1 if side == "R" else 1)
	objs = []
	for kind, size, pos in parts:
		if kind == "cyl":
			bpy.ops.mesh.primitive_cylinder_add(radius=size[0], depth=size[1], vertices=16)
		else:
			bpy.ops.mesh.primitive_uv_sphere_add(radius=size[0], segments=16, ring_count=8)
		o = bpy.context.active_object
		o.data.materials.append(MAT[mat])
		gx, gy, gz = pos
		local = Matrix.Translation((gx + r_off * 0.018, -gz, gy))  # Blender cylinders run along Z: the handle.
		o.matrix_world = e.matrix_world @ local
		objs.append(o)
	return objs
