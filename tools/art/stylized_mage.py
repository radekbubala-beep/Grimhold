"""Stylised mage: the warrior's style (smooth flat-coloured parts on the shared rig, mitten hands, slots for skins) in a
long robe with wide sleeves, a capelet, a pointed hat with a wide brim and a long grey beard. The staff is a prop
(ToolProps "staff") in the right hand: the idle holds it upright beside the body, the walk and run carry it so, the
attack thrusts it forward (a cast), the start screen shows it raised and planted.

blender -b --factory-startup -P tools/art/stylized_mage.py -- <out.glb> [preview folder]

Slots: body, hat, torso (robe), shoulders (capelet), belt (sash), legs, boots, arm_*, forearm_* (wide sleeve, cuff),
hand_*. Roles: skin, hair, eye, cloth (robe and hat), trim (hems, collar, hat band, sash), brass, leather, trousers,
boot.
"""
import os, sys, math
sys.path.insert(0, os.path.join(os.getcwd(), "tools", "art"))
import stylized as S
from stylized import Vector, X, Y, Z

PALETTE = {
	"skin": ((0.80, 0.60, 0.47), 0.0, 0.7),
	"hair": ((0.74, 0.74, 0.76), 0.0, 0.9),
	"eye": ((0.06, 0.05, 0.05), 0.0, 0.4),
	"cloth": ((0.22, 0.32, 0.62), 0.0, 0.85),
	"trim": ((0.12, 0.15, 0.32), 0.0, 0.85),
	"brass": ((0.82, 0.64, 0.28), 0.8, 0.35),
	"leather": ((0.40, 0.27, 0.17), 0.0, 0.75),
	"trousers": ((0.20, 0.20, 0.26), 0.0, 0.9),
	"boot": ((0.26, 0.18, 0.12), 0.0, 0.75),
}
STAFF_R = 0.018  # Radius of the staff where the hand holds it (ToolProps.GRIP.staff).
S.init(PALETTE)
MID = S.MID
cy = -0.02
C = Vector((MID, cy, 0))

# --- Head: grey hair, long pointed beard, moustache -----------------------------------------------
S.head(brows=True)
S.beard(thick=0.018, top=1.64, point=0.075)
S.sweep("moustache", [Vector((MID + 0.045, S.hc.y - 0.094, 1.638)), Vector((MID + 0.02, S.hc.y - 0.108, 1.655)),
	Vector((MID, S.hc.y - 0.11, 1.655)), Vector((MID - 0.02, S.hc.y - 0.108, 1.655)), Vector((MID - 0.045, S.hc.y - 0.094, 1.638))],
	[(0.009, 0.008), (0.012, 0.009), (0.011, 0.008), (0.012, 0.009), (0.009, 0.008)], "hair", "Head", "body", hint=Z, n=12)
S.hair([(1.6, 0.07, 0.07, 0.09), (1.64, 0.094, 0.1, 0.104), (1.7, 0.099, 0.106, 0.108), (1.745, 0.098, 0.104, 0.106)], a0=-15, a1=195)

# --- Hat: a wide soft brim and a tall cone that bends back at the tip ------------------------------
HAT = S.hc + Vector((0, 0.006, 0))
S.loft("hat_brim", [S.egg(HAT, 0.104, 0.112, 0.108, 1.748), S.egg(HAT, 0.2, 0.205, 0.2, 1.738), S.egg(HAT, 0.222, 0.226, 0.222, 1.722),
	S.egg(HAT, 0.214, 0.218, 0.214, 1.712), S.egg(HAT, 0.19, 0.194, 0.19, 1.722), S.egg(HAT, 0.102, 0.11, 0.106, 1.736)],
	"cloth", "Head", "hat", loop=True)
cone = [HAT + Vector((0, 0, 1.732 - HAT.z)), HAT + Vector((0, 0.002, 1.8 - HAT.z)), HAT + Vector((0, 0.01, 1.88 - HAT.z)),
	HAT + Vector((0, 0.03, 1.96 - HAT.z)), HAT + Vector((0, 0.075, 2.02 - HAT.z)), HAT + Vector((0, 0.135, 2.04 - HAT.z))]
S.sweep("hat_cone", cone, [(0.108, 0.114), (0.09, 0.094), (0.066, 0.068), (0.042, 0.043), (0.022, 0.022), (0.01, 0.01)], "cloth",
	"Head", "hat", hint=X, n=22)
S.loft("hat_band", [S.egg(HAT, 0.108, 0.116, 0.112, 1.744), S.egg(HAT, 0.114, 0.122, 0.118, 1.75), S.egg(HAT, 0.108, 0.115, 0.11, 1.785),
	S.egg(HAT, 0.1, 0.106, 0.102, 1.79)], "trim", "Head", "hat", loop=True)

# --- Robe: the warrior's torso, flaring into a long skirt to the shins, a dark hem ------------------
TUNIC = [(0.985, 0.166, 0.126, 0.13), (1.06, 0.158, 0.118, 0.122), (1.16, 0.166, 0.128, 0.12), (1.27, 0.186, 0.142, 0.124),
	(1.37, 0.196, 0.146, 0.128), (1.44, 0.19, 0.136, 0.126), (1.49, 0.166, 0.116, 0.112), (1.522, 0.118, 0.092, 0.092),
	(1.54, 0.07, 0.066, 0.07)]
S.column("robe_top", C, TUNIC, "cloth", S.TORSO_W, "torso", bottom=0.97)
ROBE = [(1.03, 0.17, 0.133, 0.137), (0.9, 0.208, 0.158, 0.164), (0.7, 0.24, 0.182, 0.19), (0.45, 0.268, 0.205, 0.214),
	(0.18, 0.292, 0.228, 0.238)]
ROBE_T = 0.012
robe_w = S.skirt_weights(cy=cy, calf_from=0.62)


def robe_r(z):
	"""The robe's radii (x, front, back) at height z."""
	for (z0, *r0), (z1, *r1) in zip(ROBE, ROBE[1:]):
		if z1 <= z <= z0:
			t = (z0 - z) / (z0 - z1)
			return tuple(a + (b - a) * t for a, b in zip(r0, r1))
	raise ValueError(z)


def robe_ring(z, grow, n=44):
	rx, rf, rb = robe_r(z)
	return S.egg(C, rx + grow, rf + grow, rb + grow, z, n)


HEM_TOP, HEM_LOW = 0.27, 0.2
outer = [robe_ring(z, 0.0) for z, *_ in ROBE[:-1]] + [robe_ring(0.33, 0.0), robe_ring(HEM_LOW, 0.0)]
inner = [robe_ring(z, -ROBE_T) for z, *_ in ROBE[:-1]] + [robe_ring(0.33, -ROBE_T), robe_ring(HEM_LOW, -ROBE_T)]
S.loft("robe", outer + inner[::-1], "cloth", robe_w, "torso", loop=True)
S.loft("robe_hem", [robe_ring(HEM_TOP + 0.006, 0.002), robe_ring(HEM_TOP, 0.008), robe_ring(HEM_LOW + 0.004, 0.008),
	robe_ring(HEM_LOW - 0.004, -ROBE_T * 0.5), robe_ring(HEM_LOW + 0.004, -ROBE_T - 0.003), robe_ring(HEM_TOP, -ROBE_T - 0.003)],
	"trim", robe_w, "torso", loop=True)
# A dark strip down the front from the collar to the hem.
# The upper strip starts inside the sash (it stopped short above it).
# It stands 3 mm off the robe, which bulges a little at the waist when smoothed (the strip sank into it there).
S.arc_shell("placket", C, [(z, rx + 0.003, rf + 0.003, rb + 0.003) for z, rx, rf, rb in TUNIC if z < 1.53], -96, -84, 0.006, "trim",
	S.TORSO_W,
	"torso", segs=4)
S.arc_shell("placket_low", C, [(z,) + robe_r(z) for z in (1.03, 0.9, 0.7, 0.45, 0.28)], -96, -84, 0.006, "trim", robe_w, "torso",
	segs=4)
# A high collar standing round the neck, open at the front.
S.arc_shell("collar", Vector((MID, -0.012, 0)), [(1.5, 0.066, 0.062, 0.07), (1.53, 0.08, 0.074, 0.082), (1.585, 0.086, 0.08, 0.092),
	(1.615, 0.09, 0.084, 0.098)], -60, 240, 0.01, "trim", S.NECK_W, "torso", segs=20)

# --- Capelet over the shoulders, drawn for the hanging arms (bound in the idle) --------------------
# Wide enough at the sides to cover the tops of the hanging arms (they came out through its edge), and deep at the
# back: the rig's shoulders sit 6-7 cm behind the middle of the body (they bulged through it there).
CAPE = [(1.585, 0.068, 0.066, 0.074), (1.56, 0.12, 0.1, 0.112), (1.52, 0.224, 0.15, 0.168), (1.47, 0.294, 0.175, 0.198),
	(1.41, 0.322, 0.187, 0.206), (1.36, 0.336, 0.19, 0.206)]


def cape_w(p):
	a = S.smooth((abs(p.x - MID) - 0.12) / 0.12)
	side = "L" if p.x > MID else "R"
	w = {"Spine02": 1 - a, side + "_Clavicle": a * 0.6, side + "_Upperarm": a * 0.4}
	return {b: v for b, v in w.items() if v > 1e-4}


cape_out = [S.egg(C, rx, rf, rb, z, 32) for z, rx, rf, rb in CAPE]
cape_in = [S.egg(C, rx - 0.012, rf - 0.012, rb - 0.012, z - 0.004, 32) for z, rx, rf, rb in CAPE]
S.loft("capelet", cape_out + cape_in[::-1], "cloth", cape_w, "shoulders", loop=True)
S.loft("capelet_hem", [S.egg(C, CAPE[-1][1] + 0.002, CAPE[-1][2] + 0.002, CAPE[-1][3] + 0.002, 1.375, 32),
	S.egg(C, CAPE[-1][1] + 0.005, CAPE[-1][2] + 0.005, CAPE[-1][3] + 0.005, 1.36, 32),
	S.egg(C, CAPE[-1][1] - 0.006, CAPE[-1][2] - 0.006, CAPE[-1][3] - 0.006, 1.352, 32),
	S.egg(C, CAPE[-1][1] - 0.014, CAPE[-1][2] - 0.014, CAPE[-1][3] - 0.014, 1.362, 32)], "trim", cape_w, "shoulders", loop=True)
clasp = Vector((MID, cy - 0.1, 1.545))
S.sweep("clasp", [clasp + Y * 0.004, clasp - Y * 0.012], [(0.022, 0.022), (0.02, 0.02)], "brass", "Spine02", "shoulders", hint=Z, n=16)

# --- Sash with a round clasp ----------------------------------------------------------------------
BELT_W = S.zchain([("Pelvis", 1.06), ("Waist", None)], 0.04)
S.loft("sash", [S.egg(C, 0.17, 0.132, 0.136, 0.998), S.egg(C, 0.181, 0.143, 0.147, 1.003), S.egg(C, 0.179, 0.141, 0.145, 1.06),
	S.egg(C, 0.168, 0.13, 0.134, 1.064)], "trim", BELT_W, "belt", loop=True)
bk = Vector((MID, cy - 0.146, 1.032))
S.sweep("sash_clasp", [bk + Y * 0.004, bk - Y * 0.01], [(0.026, 0.026), (0.024, 0.024)], "brass", BELT_W, "belt", hint=Z, n=16)
S.sweep("hips", [Vector((MID, cy, 1.0)), Vector((MID, cy - 0.005, 0.86))], [(0.15, 0.11), (0.135, 0.095)], "trousers", "Pelvis", "legs",
	hint=X, n=20)


def build_left():
	S.build_leg(trousers="trousers", boot="boot", boot_top=0.2, cuff_on=False)


S.mirrored_left(build_left)


# --- Arms: a fitted upper sleeve, a wide sleeve from the elbow, bare mitten hands -----------------
def build_arm(side):
	sh, el, wr, ad, ub, fb, cb = S.arm_joints(side)
	cl = S.jr(cb)
	sg = 1 if side == "L" else -1
	S.hanging_sleeve(side, "cloth", [(0.065, 0.065), (0.06, 0.06), (0.058, 0.058), (0.056, 0.056)])
	fd = (wr - el).normalized()
	# Under the wide sleeve: the bare forearm (seen through the cuff).
	# A full wrist that runs on into the hand (a thin one left the hand floating in the cuff).
	S.sweep("forearm", [el + fd * 0.03, wr + fd * 0.016], [(0.038, 0.038), (0.035, 0.035)], "skin", fb, "forearm_" + side, hint=Y)
	S.tube("wide_sleeve", [el - fd * 0.01, el.lerp(wr, 0.45), wr - fd * 0.03], [(0.058, 0.058), (0.068, 0.068), (0.076, 0.076)], "cloth",
		fb, "forearm_" + side, 0.008, hint=Y, n=20)
	S.tube("cuff", [wr - fd * 0.052, wr - fd * 0.026], [(0.081, 0.081), (0.082, 0.082)], "trim", fb, "forearm_" + side, 0.012, hint=Y, n=20)
	# A dark lining inside the open end, so the sleeve reads as deep (its lit inside looked like an empty ring).
	S.tube("lining", [el.lerp(wr, 0.5), wr - fd * 0.034], [(0.058, 0.058), (0.066, 0.066)], "trim", fb, "forearm_" + side, 0.004,
		hint=Y, n=20)
	S.build_hand(side, mat="skin")


S.per_side(build_arm)

# --- Poses: the staff in the right hand -----------------------------------------------------------
sh_r = S.jr("R_Upperarm")
UP = Vector((0, 0, 1))


def at(dx, dy, z):
	"""A point beside the body: dx metres out from the right shoulder (- is further right), dy ahead (- is forward)."""
	return Vector((sh_r.x + dx, sh_r.y + dy, z))


_hold = S.arm_to("R", {}, at(-0.06, -0.24, 1.19), Vector((0, -0.04, 1)), r=STAFF_R, name="hold")


def hold(ph):
	return dict(_hold)


def stance(feet=6.0):
	"""Legs a little apart, the feet turned back level."""
	pose = {}
	for side, sg in (("L", 1), ("R", -1)):
		pose[side + "_Thigh"] = S.local_axis_rot(side + "_Thigh", Y, math.radians(feet) * sg)
		pose[side + "_Foot"] = S.local_axis_rot(side + "_Foot", Y, -math.radians(feet) * sg)
	return pose


def with_legs(pose, feet):
	out = dict(pose)
	out.update(stance(feet))
	return out


def idle_arm_l(ph=0.0):
	return {b: q for b, q in S.idle_pose(ph).items() if b.startswith("L_")}


IDLE_L = idle_arm_l()
# Ready (start screen): the staff held forward and slanted, the left hand raised palm up at the chest.
ready_base = with_legs(S.spine_turn(10, 4), 7)
READY = S.arm_to("R", ready_base, at(0.02, -0.34, 1.2), Vector((0.3, -0.35, 1)), r=STAFF_R, pole=Vector((-1, 0.3, -0.6)))
# The open left hand out to the side a little, near enough for the elbow to bend out (it pressed the arm into the side).
READY = S.arm_to("L", READY, Vector((MID + 0.22, -0.3, 1.22)), Vector((0.2, -1, 0.3)), r=0.03, pole=Vector((1, 0.1, -0.7)))
# Attack: wind back with the staff raised, then thrust its head forward at the enemy (a cast), then back to the hold.
wind_base = with_legs(S.spine_turn(-14, -4), 4)
WIND = S.arm_to("R", wind_base, at(-0.12, -0.04, 1.64), Vector((0, 0.35, 1)), r=STAFF_R, pole=Vector((-1, 0.4, -0.5)), name="wind")
WIND = S.arm_to("L", WIND, Vector((MID + 0.2, -0.2, 1.15)), Vector((0, -1, 0.5)), r=0.03)
thrust_base = with_legs(S.spine_turn(16, 10), 4)
THRUST = S.arm_to("R", thrust_base, at(0.08, -0.52, 1.36), Vector((0, -1, 0.75)), r=STAFF_R, pole=Vector((-1, 0.3, -0.8)))
THRUST = S.arm_to("L", THRUST, Vector((MID + 0.27, -0.3, 1.26)), Vector((0.1, -0.6, 1)), r=0.03, pole=Vector((1, 0.3, -0.6)))
idle0 = {**S.idle_pose(0.0), **_hold}
# Show (start screen): the staff raised high, then planted in front.
RAISE = S.arm_to("R", with_legs(S.spine_turn(-6, -6), 7), at(-0.1, -0.16, 1.74), Vector((-0.3, 0, 1)), r=STAFF_R, pole=Vector((-1, 0.2, 0)), name="raise")
RAISE = S.arm_to("L", RAISE, Vector((MID + 0.24, -0.25, 1.45)), Vector((0, -0.3, 1)), r=0.03, pole=Vector((1, 0, -0.5)))
PLANT = S.arm_to("R", with_legs(S.spine_turn(8, 8), 7), at(0.02, -0.38, 1.12), Vector((0, -0.05, 1)), r=STAFF_R)
PLANT = S.arm_to("L", PLANT, Vector((MID + 0.17, -0.3, 1.2)), Vector((0, -0.5, 1)), r=0.03, pole=Vector((1, 0.3, -1)), name="plant")


def breathe(pose, ph):
	out = dict(pose)
	b = math.sin(ph)
	out["Spine02"] = (out.get("Spine02", S.Quaternion()) @ S.local_axis_rot("Spine02", X, math.radians(0.8) * b))
	return out


CLIPS = {
	"attack": [(0, idle0), (6, WIND), (11, THRUST), (16, THRUST), (28, idle0)],
	"ready": [(f, breathe(READY, 2 * math.pi * f / 72)) for f in range(0, 73, 12)],
	"show": [(0, idle0), (12, RAISE), (18, RAISE), (25, PLANT), (34, PLANT), (44, READY)],
}


def staff_preview(name):
	if name == "t":
		return []
	return S.prop_object("staff", "R", [("cyl", (STAFF_R, 1.75), (0, -0.275, 0)), ("ball", (0.06,), (0, 0.66, 0))], "brass")


S.finish(bind=["shoulders", "arm_L", "arm_R"], hold=hold, clips=CLIPS, preview_props=staff_preview)
