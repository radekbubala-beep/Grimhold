"""Stylised archer: the warrior's style (smooth flat-coloured parts on the shared rig, mitten hands, slots for skins) in
a green hooded tunic with a cowl, a leather belt and baldric, a quiver on the back, bracers and tall boots. The bow is
a prop (ToolProps "bow") in the LEFT hand: the idle holds it upright at the side, the walk and run carry it so, the
attack nocks, draws to the chin and looses, the start screen shows a full draw.

blender -b --factory-startup -P tools/art/stylized_archer.py -- <out.glb> [preview folder]

Slots: body, hood, torso (tunic, sleeves at the shoulder, baldric), shoulders (cowl), belt, quiver (one-sided: left out
of the symmetry check), legs, boots, arm_*, forearm_* (sleeve, bracer), hand_*. Roles: skin, hair, eye, cloth (tunic,
hood), trim (hems, cowl edge), leather, glove, trousers, boot, brass, feather (fletching).
"""
import os, sys, math
import bmesh
sys.path.insert(0, os.path.join(os.getcwd(), "tools", "art"))
import stylized as S
from stylized import Vector, X, Y, Z

PALETTE = {
	"skin": ((0.80, 0.60, 0.47), 0.0, 0.7),
	"hair": ((0.42, 0.24, 0.13), 0.0, 0.9),
	"eye": ((0.06, 0.05, 0.05), 0.0, 0.4),
	"cloth": ((0.30, 0.44, 0.21), 0.0, 0.85),
	"trim": ((0.17, 0.27, 0.13), 0.0, 0.85),
	"leather": ((0.47, 0.31, 0.18), 0.0, 0.75),
	"glove": ((0.36, 0.24, 0.15), 0.0, 0.8),
	"trousers": ((0.33, 0.27, 0.19), 0.0, 0.9),
	"boot": ((0.25, 0.17, 0.11), 0.0, 0.75),
	"brass": ((0.78, 0.60, 0.27), 0.8, 0.35),
	"feather": ((0.86, 0.83, 0.76), 0.0, 0.8),
}
BOW_R = 0.017  # Radius of the bow's grip (ToolProps.GRIP.bow).
S.init(PALETTE)
MID = S.MID
cy = -0.02
C = Vector((MID, cy, 0))

# --- Head: short hair under the hood, no beard ------------------------------------------------------
S.head(brows=True)
S.hair([(1.66, 0.09, 0.1, 0.1), (1.7, 0.099, 0.106, 0.106), (1.745, 0.099, 0.105, 0.104), (1.79, 0.088, 0.092, 0.094)], a0=-30, a1=210)
S.crown()  # The top of the head (it was bald under the hood: a skin without the hood showed it).
S.loft("fringe", [[S.head_point(1.815, math.radians(a), 0.003) for a in range(-150, -29, 10)],
	[S.head_point(1.785, math.radians(a), 0.008) for a in range(-150, -29, 10)],
	[S.head_point(1.75, math.radians(a), 0.009) for a in range(-150, -29, 10)],
	[S.head_point(1.718, math.radians(a), 0.004) for a in range(-150, -29, 10)]], "hair", "Head", "body")

# --- Hood: one shell over the head, open round the face, a point hanging at the back ---------------
HD = S.hc + Vector((0, 0.008, 0))
# (z, rx, front, back, half-width of the face opening in degrees): the opening closes over the forehead, the top is
# whole (it used to stay a slit there and open at the very top, a keyhole seen from above), a seam runs over it.
HOOD = [(1.575, 0.088, 0.09, 0.105, 38), (1.62, 0.108, 0.116, 0.122, 38), (1.68, 0.12, 0.124, 0.13, 34), (1.74, 0.122, 0.124, 0.13, 20),
	(1.79, 0.112, 0.112, 0.12, 0), (1.83, 0.09, 0.088, 0.1, 0), (1.86, 0.058, 0.054, 0.066, 0), (1.874, 0.026, 0.024, 0.03, 0),
	(1.879, 0.002, 0.002, 0.002, 0)]
HOOD_T = 0.012


def hood_at(z, rx, rf, rb, ang, out=0.0):
	ry = rf if math.sin(ang) < 0 else rb
	nrm = Vector((math.cos(ang) / rx, math.sin(ang) / ry, 0)).normalized()
	return Vector((HD.x + rx * math.cos(ang), HD.y + ry * math.sin(ang), z)) + nrm * out


def hood_shell(segs=30):
	"""The hood as one closed shell (outside and inside, HOOD_T apart) with a hole only for the face. Each row runs
	round the head from one edge of the face opening to the other; where a row is closed (no opening) its two ends are
	one vertex, so the cloth is joined over the forehead. (It used to be lofted as a "C" whose two ends only met there:
	smoothing pulled them apart into a slit up the front.) The top row is a point."""
	bm = bmesh.new()
	rows = HOOD[:-1]
	cols = {}  # (side, row, column) -> vert; side 0 outside, 1 inside
	for side, out in ((0, HOOD_T), (1, 0.0)):
		for i, (z, rx, rf, rb, w) in enumerate(rows):
			for j in range(segs + 1):
				if j == segs and w == 0:
					cols[side, i, j] = cols[side, i, 0]
					continue
				ang = math.radians(-90 + w + j / segs * (360 - 2 * w))
				cols[side, i, j] = bm.verts.new(hood_at(z, rx, rf, rb, ang, out))
	z, rx, rf, rb, w = HOOD[-1]
	tips = [bm.verts.new(Vector((HD.x, HD.y, z + out))) for out in (HOOD_T, 0.0)]
	last = len(rows) - 1
	for side in (0, 1):
		for i in range(last):
			for j in range(segs):
				bm.faces.new((cols[side, i, j], cols[side, i, j + 1], cols[side, i + 1, j + 1], cols[side, i + 1, j]))
		for j in range(segs):
			bm.faces.new((cols[side, last, j], cols[side, last, j + 1], tips[side]))
	# The bottom edge, and the edges of the face opening (only between rows where it is open).
	for j in range(segs):
		bm.faces.new((cols[0, 0, j], cols[0, 0, j + 1], cols[1, 0, j + 1], cols[1, 0, j]))
	for i in range(last):
		if rows[i][4] == 0 and rows[i + 1][4] == 0:
			continue
		for j in (0, segs):
			bm.faces.new((cols[0, i, j], cols[0, i + 1, j], cols[1, i + 1, j], cols[1, i, j]))
	return S.mesh_object("hood", bm, "cloth", "Head", "hood", 2)


hood_shell()
# The rim round the face along the opening's edge, from the chin up over the forehead and down the other side.
right = [hood_at(z, rx, rf, rb, math.radians(-90 - w), HOOD_T * 0.5) for z, rx, rf, rb, w in HOOD[:5]]
left = [hood_at(z, rx, rf, rb, math.radians(-90 + w), HOOD_T * 0.5) for z, rx, rf, rb, w in HOOD[:5]]
rim = right + left[::-1]
S.sweep("hood_rim", rim, [(0.011, 0.009)] * len(rim), "trim", "Head", "hood", hint=Y, n=10)
# The seam from the top of the face opening over the crown to the back, where the point hangs.
# It stands a little proud of the cloth and goes over the very top (it sank into the smoothed crown there).
seam = [hood_at(z, rx, rf, rb, math.radians(-90), HOOD_T + 0.002) for z, rx, rf, rb, w in HOOD[4:8]]
seam += [Vector((HD.x, HD.y, HOOD[-1][0] + HOOD_T + 0.001))]
seam += [hood_at(z, rx, rf, rb, math.radians(90), HOOD_T + 0.002) for z, rx, rf, rb, w in HOOD[7:3:-1]]
S.sweep("hood_seam", seam, [(0.006, 0.005)] * len(seam), "trim", "Head", "hood", hint=X, n=10)
S.sweep("hood_point", [HD + Vector((0, 0.1, 0.11)), HD + Vector((0, 0.15, 0.06)), HD + Vector((0, 0.185, -0.02)),
	HD + Vector((0, 0.2, -0.1))], [(0.05, 0.04), (0.038, 0.03), (0.022, 0.018), (0.008, 0.007)], "cloth", "Head", "hood", hint=X, n=14)

# --- Tunic to mid-thigh with a dark hem --------------------------------------------------------------
TUNIC = [(0.985, 0.166, 0.126, 0.13), (1.06, 0.158, 0.118, 0.122), (1.16, 0.166, 0.128, 0.12), (1.27, 0.186, 0.142, 0.124),
	(1.37, 0.196, 0.146, 0.128), (1.44, 0.19, 0.136, 0.126), (1.49, 0.166, 0.116, 0.112), (1.522, 0.118, 0.092, 0.092),
	(1.54, 0.07, 0.066, 0.07)]
S.column("tunic", C, TUNIC, "cloth", S.TORSO_W, "torso", bottom=0.97)
SKIRT = [(1.03, 0.17, 0.133, 0.137), (0.9, 0.2, 0.152, 0.157), (0.78, 0.222, 0.166, 0.172), (0.66, 0.238, 0.178, 0.186)]
SKIRT_T = 0.012
skirt_w = S.skirt_weights(cy=cy)


def skirt_ring(z, grow, n=40):
	for (z0, *r0), (z1, *r1) in zip(SKIRT, SKIRT[1:]):
		if z1 <= z <= z0:
			t = (z0 - z) / (z0 - z1)
			rx, rf, rb = [a + (b - a) * t for a, b in zip(r0, r1)]
			return S.egg(C, rx + grow, rf + grow, rb + grow, z, n)
	raise ValueError(z)


HEM_TOP, HEM_LOW = 0.72, 0.675
outer = [skirt_ring(z, 0.0) for z, *_ in SKIRT[:-1]] + [skirt_ring(HEM_LOW, 0.0)]
inner = [skirt_ring(z, -SKIRT_T) for z, *_ in SKIRT[:-1]] + [skirt_ring(HEM_LOW, -SKIRT_T)]
S.loft("skirt", outer + inner[::-1], "cloth", skirt_w, "torso", loop=True)
S.loft("skirt_hem", [skirt_ring(HEM_TOP + 0.006, 0.002), skirt_ring(HEM_TOP, 0.007), skirt_ring(HEM_LOW + 0.004, 0.007),
	skirt_ring(HEM_LOW - 0.004, -SKIRT_T * 0.5), skirt_ring(HEM_LOW + 0.004, -SKIRT_T - 0.003), skirt_ring(HEM_TOP, -SKIRT_T - 0.003)],
	"trim", skirt_w, "torso", loop=True)
# Laced neck opening at the front.
S.arc_shell("neckline", C, [(z, rx, rf, rb) for z, rx, rf, rb in TUNIC if 1.36 < z < 1.53], -100, -80, 0.005, "trim", S.TORSO_W,
	"torso", segs=4)


def torso_point(z, ang, out=0.0):
	"""A point on the tunic at height z and angle ang (radians, 0 = +X, -pi/2 = front), `out` metres outside it."""
	prof = TUNIC
	for lo, hi in zip(prof, prof[1:]):
		if lo[0] <= z <= hi[0]:
			t = (z - lo[0]) / (hi[0] - lo[0])
			r = [lo[k] + (hi[k] - lo[k]) * t for k in (1, 2, 3)]
			break
	ry = r[1] if math.sin(ang) < 0 else r[2]
	nrm = Vector((math.cos(ang) / r[0], math.sin(ang) / ry, 0)).normalized()
	return Vector((C.x + r[0] * math.cos(ang), C.y + ry * math.sin(ang), z)) + nrm * out, nrm


# --- Cowl over the shoulders (bound in the idle) ----------------------------------------------------
# Wide enough at the sides to cover the tops of the hanging arms (they came out through its edge).
COWL = [(1.6, 0.075, 0.072, 0.082), (1.57, 0.12, 0.104, 0.116), (1.53, 0.216, 0.144, 0.152), (1.485, 0.276, 0.165, 0.169),
	(1.44, 0.304, 0.172, 0.174)]


def cowl_w(p):
	a = S.smooth((abs(p.x - MID) - 0.12) / 0.12)
	side = "L" if p.x > MID else "R"
	w = {"Spine02": 1 - a, side + "_Clavicle": a * 0.6, side + "_Upperarm": a * 0.4}
	return {b: v for b, v in w.items() if v > 1e-4}


def cowl_ring(z, rx, rf, rb, grow=0.0, n=36):
	"""Egg ring whose lower rings dip into points at the front and back (a cut edge)."""
	pts = S.egg(C, rx + grow, rf + grow, rb + grow, z, n)
	if z > 1.46:
		return pts
	out = []
	for p in pts:
		ang = math.atan2(p.y - C.y, p.x - C.x)
		out.append(p - Z * (0.035 * abs(math.sin(ang)) ** 3))
	return out


cowl_out = [cowl_ring(*c) for c in COWL]
cowl_in = [cowl_ring(z - 0.004, rx, rf, rb, -0.012) for z, rx, rf, rb in COWL]
S.loft("cowl", cowl_out + cowl_in[::-1], "cloth", cowl_w, "shoulders", loop=True)
S.loft("cowl_edge", [cowl_ring(1.452, *COWL[-1][1:], 0.004), cowl_ring(1.44, *COWL[-1][1:], 0.006),
	cowl_ring(1.434, *COWL[-1][1:], -0.006), cowl_ring(1.444, *COWL[-1][1:], -0.014)], "trim", cowl_w, "shoulders", loop=True)

# --- Belt with a buckle, a baldric across the chest -------------------------------------------------
BELT_W = S.zchain([("Pelvis", 1.06), ("Waist", None)], 0.04)
S.loft("belt", [S.egg(C, 0.17, 0.132, 0.136, 0.995), S.egg(C, 0.181, 0.143, 0.147, 1.0), S.egg(C, 0.179, 0.141, 0.145, 1.048),
	S.egg(C, 0.168, 0.13, 0.134, 1.052)], "leather", BELT_W, "belt", loop=True)
bk = Vector((MID, cy - 0.147, 1.024))
S.sweep("buckle", [bk + Y * 0.004, bk - Y * 0.01], [(0.026, 0.032), (0.024, 0.03)], "brass", BELT_W, "belt", hint=Z, n=16, p=3.0)
# Baldric: from the left hip over the chest and the right shoulder, down the back to the quiver.
bal = []
for z, a in [(1.02, -8), (1.07, -16), (1.15, -42), (1.25, -76), (1.35, -110), (1.43, -140), (1.49, -165), (1.5, 180), (1.49, 160), (1.42, 130),
		(1.32, 105), (1.24, 92)]:
	p, nrm = torso_point(z, math.radians(a), 0.006)
	bal.append((p, nrm))
S.sweep("baldric", [p for p, _ in bal], [(0.006, 0.022)] * len(bal), "leather", S.TORSO_W, "torso", n=12, p=3.0,
	u_dirs=[nn for _, nn in bal])
S.sweep("hips", [Vector((MID, cy, 1.0)), Vector((MID, cy - 0.005, 0.86))], [(0.15, 0.11), (0.135, 0.095)], "trousers", "Pelvis", "legs",
	hint=X, n=20)


def build_left():
	S.build_leg(trousers="trousers", boot="boot", cuff="leather", boot_top=0.3)


S.mirrored_left(build_left)


# --- Arms: tunic sleeve to the elbow, a fitted undersleeve, bracers (a long guard on the bow arm) --------
def build_arm(side):
	sh, el, wr, ad, ub, fb, cb = S.arm_joints(side)
	cl = S.jr(cb)
	sg = 1 if side == "L" else -1
	S.hanging_sleeve(side, "cloth", [(0.063, 0.063), (0.057, 0.057), (0.054, 0.054), (0.052, 0.052)])
	fd = (wr - el).normalized()
	S.sweep("undersleeve", [el + fd * 0.02, wr - fd * 0.01], [(0.048, 0.048), (0.04, 0.04)], "trim", fb, "forearm_" + side, hint=Y)
	start = 0.22 if side == "L" else 0.42  # The bow arm's guard runs almost to the elbow.
	S.sweep("bracer", [el.lerp(wr, start), el.lerp(wr, 0.6), wr - fd * 0.03, wr + fd * 0.008],
		[(0.05, 0.047), (0.048, 0.046), (0.047, 0.045), (0.053, 0.05)], "leather", fb, "forearm_" + side, hint=Y, n=18)
	for t in ((0.35, 0.62, 0.86) if side == "L" else (0.55, 0.86)):
		c = el.lerp(wr, t)
		S.sweep("bracer_lace", [c - fd * 0.006, c + fd * 0.006], [(0.052, 0.05), (0.052, 0.05)], "glove", fb, "forearm_" + side,
			hint=Y, n=18, level=1)
	S.build_hand(side, mat="glove")


S.per_side(build_arm)


# --- Quiver on the back, its mouth over the right shoulder ------------------------------------------
def build_quiver():
	low = Vector((MID + 0.1, cy + 0.19, 1.02))
	top = Vector((MID - 0.11, cy + 0.205, 1.5))
	ax = (top - low).normalized()
	S.tube("quiver", [low, low.lerp(top, 0.5), top], [(0.05, 0.044), (0.052, 0.046), (0.055, 0.049)], "leather", "Spine02", "quiver",
		0.006, hint=Y, n=18)
	S.sweep("quiver_base", [low - ax * 0.02, low + ax * 0.005], [(0.05, 0.044), (0.05, 0.044)], "leather", "Spine02", "quiver", hint=Y,
		n=18)
	for t, r in ((0.08, 0.052), (0.93, 0.057)):
		c = low.lerp(top, t)
		S.tube("quiver_band", [c - ax * 0.012, c + ax * 0.012], [(r, r - 0.006), (r, r - 0.006)], "brass", "Spine02", "quiver", 0.008, hint=Y,
			n=18)
	_, u, v = S.frame_of(ax, Y)
	for k, (du, dv, extra) in enumerate([(0.022, 0.012, 0.0), (-0.02, 0.015, 0.02), (0.0, -0.02, 0.01), (0.025, -0.012, -0.01),
			(-0.022, -0.01, 0.015)]):
		base = top + u * du + v * dv - ax * 0.25
		tip = top + u * du + v * dv + ax * (0.13 + extra)
		S.sweep("arrow", [base, tip], [(0.0045, 0.0045), (0.0045, 0.0045)], "leather", "Spine02", "quiver", hint=u, n=8, level=1)
		for f in range(3):
			fa = math.radians(120 * f + 30 * k)
			out = u * math.cos(fa) + v * math.sin(fa)
			S.sweep("fletch", [tip - ax * 0.075 + out * 0.004, tip - ax * 0.012 + out * 0.004], [(0.004, 0.014), (0.002, 0.009)],
				"feather", "Spine02", "quiver", hint=out.cross(ax), n=8, level=1)


S.late(build_quiver)

# --- Poses: the bow in the left hand ---------------------------------------------------------------
sh_l = S.jr("L_Upperarm")


def at(dx, dy, z):
	"""A point beside the body: dx metres out from the left shoulder (+ is further left), dy ahead (- is forward)."""
	return Vector((sh_l.x + dx, sh_l.y + dy, z))


_hold = S.arm_to("L", {}, at(0.05, -0.22, 1.19), Vector((0, -0.04, 1)), r=BOW_R, name="hold")


def hold(ph):
	return dict(_hold)


def stance(feet):
	pose = {}
	for side, sg in (("L", 1), ("R", -1)):
		pose[side + "_Thigh"] = S.local_axis_rot(side + "_Thigh", Y, math.radians(feet) * sg)
		pose[side + "_Foot"] = S.local_axis_rot(side + "_Foot", Y, -math.radians(feet) * sg)
	return pose


def with_legs(pose, feet):
	out = dict(pose)
	out.update(stance(feet))
	return out


idle0 = {**S.idle_pose(0.0), **_hold}
# Shooting: the body turned side-on (left shoulder to the target), the bow arm straight out in front at shoulder height.
aim_base = with_legs(S.spine_turn(-38, 2), 8)
BOW_AT = Vector((MID + 0.06, -0.66, 1.43))
AIM = S.arm_to("L", aim_base, BOW_AT, Vector((0.12, 0, 1)), r=BOW_R, pole=Vector((1, 0.3, -0.4)), name="aim")
# Nocking: the body only a little turned and the bow lower and nearer; it turns side-on only as it draws. (Nocked from the
# side-on stance, the right shoulder was behind the chest and the straight arm reaching forward went through it.)
nock_base = with_legs(S.spine_turn(-18, 2), 8)
NOCK_BOW = Vector((MID + 0.1, -0.44, 1.3))
NOCK = S.arm_to("L", nock_base, NOCK_BOW, Vector((0.12, 0, 1)), r=BOW_R, pole=Vector((1, 0.3, -0.6)), name="nock")
NOCK = S.arm_to("R", NOCK, NOCK_BOW + Vector((-0.1, 0.14, 0.02)), Vector((0, -1, 0.2)), r=0.0, pole=Vector((-1, 0.3, -0.5)), name="nock")
DRAW = S.arm_to("R", AIM, Vector((MID - 0.03, -0.13, 1.56)), Vector((0, -1, 0.15)), r=0.0, pole=Vector((-1, 0.9, 0.15)), name="draw")
LOOSE = S.arm_to("R", AIM, Vector((MID - 0.1, -0.02, 1.56)), Vector((-0.3, -0.6, 0.6)), r=0.0, pole=Vector((-1, 0.9, 0.1)), name="loose")
# Ready (start screen): the bow held low and slanted in front, an arrow nocked, the body a little turned. The string
# hand stays within 0.42 m of its shoulder, so the elbow bends out beside the body (at full reach, from a shoulder the
# turn had pulled back, the arm ran straight through the chest).
low_base = with_legs(S.spine_turn(-10, 3), 8)
READY = S.arm_to("L", low_base, Vector((MID + 0.07, -0.37, 1.18)), Vector((0.35, -0.3, 1)), r=BOW_R, pole=Vector((1, 0.2, -1)),
	name="ready")
READY = S.arm_to("R", READY, Vector((MID - 0.08, -0.25, 1.22)), Vector((0.3, -1, 0.2)), r=0.0, pole=Vector((-0.8, 0.0, -0.6)), name="ready")


def breathe(pose, ph):
	out = dict(pose)
	out["Spine02"] = out.get("Spine02", S.Quaternion()) @ S.local_axis_rot("Spine02", X, math.radians(0.8) * math.sin(ph))
	return out


CLIPS = {
	"attack": [(0, idle0), (5, NOCK), (12, DRAW), (15, DRAW), (17, LOOSE), (22, LOOSE), (32, idle0)],
	"ready": [(f, breathe(READY, 2 * math.pi * f / 72)) for f in range(0, 73, 12)],
	"show": [(0, idle0), (8, READY), (14, NOCK), (24, DRAW), (34, DRAW), (37, LOOSE), (44, LOOSE), (56, READY)],
}


def bow_preview(name):
	if name == "t":
		return []
	return S.prop_object("bow", "L", [("cyl", (BOW_R, 1.3), (0, 0, -0.04))], "leather")


S.finish(bind=["shoulders", "arm_L", "arm_R"], hold=hold, clips=CLIPS, preview_props=bow_preview)
