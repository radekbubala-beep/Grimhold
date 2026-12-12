"""Grimhold: warrior concept models built in Blender from code, one per art direction.

Run:  blender -b --factory-startup -P tools/art/warrior_concepts.py -- <style> <out_dir>
style: lowpoly | heroic | grim | all | glb=<file.glb>=<style whose lights to use>[=<turn degrees>]
Renders <style>_front.png and <style>_back.png (Cycles on the CPU) and saves <style>.blend.
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix, Quaternion, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
STYLE = ARGS[0] if ARGS else "all"
OUT = os.path.abspath(ARGS[1] if len(ARGS) > 1 else "art/concepts/warrior")
os.makedirs(OUT, exist_ok=True)

# --- Styles --------------------------------------------------------------------------
# Proportions and look of one art direction. Body numbers multiply the base figure.
STYLES = {
	"lowpoly": {
		"faceted": True, "outline": 0.0, "bulk": 1.15, "shoulders": 1.25, "hands": 1.3, "head": 1.15, "legs": 0.95,
		"helmet": "open", "shield": "round_back", "sword": "hip", "mantle": False, "beard": False, "chest": False,
		"colors": {"steel": "8d99a6", "dark": "4b5560", "cloth": "b5503c", "trim": "d9b25a", "leather": "6b4a32",
			"skin": "d9a982", "wood": "8a5a34", "mail": "6f7a85", "fur": "7a6450", "boot": "4a3526", "hair": "5a3a22"},
		"world": ("1d2430", "3a4a5e"), "key": 900, "rim": 500, "rim_color": "ffb070",
	},
	"heroic": {
		"faceted": False, "outline": 0.012, "bulk": 1.3, "shoulders": 1.7, "hands": 1.5, "head": 1.35, "legs": 0.88,
		"helmet": "horned", "shield": "kite_arm", "sword": "hand", "mantle": True, "beard": True, "chest": True,
		"colors": {"steel": "a9b8c7", "dark": "3e4a5a", "cloth": "c4402c", "trim": "f0c040", "leather": "7a4a2a",
			"skin": "e6a87c", "wood": "8a5a34", "mail": "7b8794", "fur": "8a6a48", "boot": "4e3220", "hair": "a8501a"},
		"world": ("2a2238", "5a4a78"), "key": 1000, "rim": 900, "rim_color": "ffc080",
	},
	"grim": {
		"faceted": False, "outline": 0.0, "bulk": 1.05, "shoulders": 1.2, "hands": 1.05, "head": 1.0, "legs": 1.0,
		"helmet": "closed", "shield": "round_back", "sword": "hand", "mantle": True, "beard": False, "chest": True,
		"colors": {"steel": "5a5f66", "dark": "26282c", "cloth": "5a1c18", "trim": "6e5a3a", "leather": "3a2a1e",
			"skin": "b08a70", "wood": "4a3626", "mail": "45494f", "fur": "3a3530", "boot": "2a201a", "hair": "2a2018"},
		"world": ("0a0b0e", "1a1e26"), "key": 650, "rim": 1100, "rim_color": "ff8a4a",
	},
}

S = {}
MATS = {}


def col(name):
	h = S["colors"][name] if name in S["colors"] else name
	c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	# sRGB -> linear
	return [((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c] + [1.0]


# --- Scene ---------------------------------------------------------------------------

def reset():
	bpy.ops.wm.read_factory_settings(use_empty=True)
	MATS.clear()


def link(obj, parent=None):
	bpy.context.scene.collection.objects.link(obj)
	if parent:
		obj.parent = parent
	return obj


def smooth(obj, on=True):
	for p in obj.data.polygons:
		p.use_smooth = on and not S["faceted"]


def new_mesh(name, bm, mat, parent, flat=False):
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	obj = link(bpy.data.objects.new(name, me), parent)
	if mat:
		obj.data.materials.append(material(mat))
	smooth(obj, not flat)
	return obj


def segs(n):
	"""Fewer segments for the faceted style."""
	return max(6, n // 2) if S["faceted"] else n


def place(obj, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
	obj.location = loc
	obj.rotation_euler = [math.radians(a) for a in rot]
	obj.scale = scale
	return obj


def sphere(name, mat, parent, r=1.0, cut=None, u=32, v=16, **kw):
	"""cut: keep only vertices with local z >= cut * r (a dome)."""
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=segs(u), v_segments=segs(v), radius=r)
	if cut is not None:
		bmesh.ops.delete(bm, geom=[vv for vv in bm.verts if vv.co.z < cut * r - 1e-4], context="VERTS")
	return place(new_mesh(name, bm, mat, parent), **kw)


def cyl(name, mat, parent, r1=1.0, r2=1.0, depth=1.0, n=24, caps=True, **kw):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=segs(n), radius1=r1, radius2=r2, depth=depth)
	return place(new_mesh(name, bm, mat, parent), **kw)


def box(name, mat, parent, size=(1, 1, 1), bevel=0.0, **kw):
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	bmesh.ops.scale(bm, vec=size, verts=bm.verts)
	obj = place(new_mesh(name, bm, mat, parent, flat=True), **kw)
	if bevel > 0 and not S["faceted"]:
		m = obj.modifiers.new("bevel", "BEVEL")
		m.width = bevel
		m.segments = 2
		smooth(obj, True)
		obj.data.set_sharp_from_angle(angle=math.radians(40)) if hasattr(obj.data, "set_sharp_from_angle") else None
	return obj


def torus(name, mat, parent, major=1.0, minor=0.1, n=32, m=12, **kw):
	bm = bmesh.new()
	nn, mm = segs(n), segs(m)
	ring = []
	for i in range(nn):
		a = 2 * math.pi * i / nn
		row = []
		for j in range(mm):
			b = 2 * math.pi * j / mm
			rr = major + minor * math.cos(b)
			row.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), minor * math.sin(b))))
		ring.append(row)
	for i in range(nn):
		for j in range(mm):
			bm.faces.new((ring[i][j], ring[(i + 1) % nn][j], ring[(i + 1) % nn][(j + 1) % mm], ring[i][(j + 1) % mm]))
	return place(new_mesh(name, bm, mat, parent), **kw)


def prism(name, mat, parent, outline, depth, **kw):
	"""Flat shape from a 2D outline (x, z), extruded along y."""
	bm = bmesh.new()
	front = [bm.verts.new((x, -depth / 2, z)) for x, z in outline]
	back = [bm.verts.new((x, depth / 2, z)) for x, z in outline]
	bm.faces.new(front[::-1])
	bm.faces.new(back)
	n = len(outline)
	for i in range(n):
		bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
	obj = place(new_mesh(name, bm, mat, parent, flat=True), **kw)
	if not S["faceted"]:
		mo = obj.modifiers.new("bevel", "BEVEL")
		mo.width = min(0.01, depth * 0.3)
		mo.segments = 2
	return obj


def between(obj, a, b):
	"""Points a cylinder (local z) from a to b."""
	a, b = Vector(a), Vector(b)
	obj.location = (a + b) / 2
	obj.rotation_mode = "QUATERNION"
	obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(b - a)
	return obj


# --- Materials -----------------------------------------------------------------------

def material(kind):
	if kind in MATS:
		return MATS[kind]
	m = bpy.data.materials.new(kind)
	m.use_nodes = True
	nt = m.node_tree
	bsdf = nt.nodes["Principled BSDF"]
	base = {"steel": "steel", "dark": "dark", "cloth": "cloth", "cloth_back": "cloth", "trim": "trim",
		"leather": "leather", "skin": "skin", "wood": "wood", "mail": "mail", "fur": "fur", "boot": "boot",
		"hair": "hair", "eye": "111111", "sigil": "trim", "bone": "e8dcc0"}[kind]
	metal = kind in ("steel", "dark", "mail", "trim")
	bsdf.inputs["Base Color"].default_value = col(base)
	bsdf.inputs["Metallic"].default_value = (0.0 if S["faceted"] else 0.85) if metal else 0.0
	bsdf.inputs["Roughness"].default_value = {"steel": 0.35, "dark": 0.45, "mail": 0.5, "trim": 0.3, "skin": 0.55,
		"eye": 0.2}.get(kind, 0.85)
	if S["faceted"]:
		bsdf.inputs["Roughness"].default_value = 0.9 if not metal else 0.6
	elif S is STYLES["grim"]:
		_grime(nt, bsdf, base, metal, kind)
	elif S is STYLES["heroic"]:
		_painted(nt, bsdf, base)
	MATS[kind] = m
	return m


def _noise(nt, scale, detail=6.0):
	n = nt.nodes.new("ShaderNodeTexNoise")
	n.inputs["Scale"].default_value = scale
	n.inputs["Detail"].default_value = detail
	return n


def _grime(nt, bsdf, base, metal, kind):
	"""Worn look: dirt in the base colour, scratched roughness on metal."""
	n = _noise(nt, 18.0 if metal else 9.0, 10.0)
	ramp = nt.nodes.new("ShaderNodeValToRGB")
	ramp.color_ramp.elements[0].position = 0.35
	ramp.color_ramp.elements[1].position = 0.75
	nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
	mix = nt.nodes.new("ShaderNodeMix")
	mix.data_type = "RGBA"
	dirt = [c * 0.35 for c in col(base)[:3]] + [1.0]
	if metal:
		dirt = [col("3a2a1e")[0] * 0.8, col("3a2a1e")[1] * 0.6, col("3a2a1e")[2] * 0.5, 1.0]  # rust
	mix.inputs[6].default_value = dirt
	mix.inputs[7].default_value = col(base)
	nt.links.new(ramp.outputs["Color"], mix.inputs[0])
	nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
	if metal:
		v = nt.nodes.new("ShaderNodeTexVoronoi")
		v.feature = "DISTANCE_TO_EDGE"
		v.inputs["Scale"].default_value = 60.0
		r = nt.nodes.new("ShaderNodeMapRange")
		r.inputs["From Min"].default_value = 0.0
		r.inputs["From Max"].default_value = 0.05
		r.inputs["To Min"].default_value = 0.2
		r.inputs["To Max"].default_value = 0.65
		nt.links.new(v.outputs["Distance"], r.inputs["Value"])
		nt.links.new(r.outputs["Result"], bsdf.inputs["Roughness"])
	bump = nt.nodes.new("ShaderNodeBump")
	bump.inputs["Strength"].default_value = 0.25 if metal else 0.4
	nt.links.new(n.outputs["Fac"], bump.inputs["Height"])
	nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])


def _painted(nt, bsdf, base):
	"""Stylised: soft colour variation and a light rim on the edges facing away."""
	n = _noise(nt, 4.0, 3.0)
	lw = nt.nodes.new("ShaderNodeLayerWeight")
	lw.inputs["Blend"].default_value = 0.35
	mix = nt.nodes.new("ShaderNodeMix")
	mix.data_type = "RGBA"
	mix.inputs[6].default_value = [c * 0.82 for c in col(base)[:3]] + [1.0]
	mix.inputs[7].default_value = col(base)
	nt.links.new(n.outputs["Fac"], mix.inputs[0])
	rim = nt.nodes.new("ShaderNodeMix")
	rim.data_type = "RGBA"
	rim.blend_type = "SCREEN"
	nt.links.new(lw.outputs["Facing"], rim.inputs[0])
	nt.links.new(mix.outputs[2], rim.inputs[6])
	rim.inputs[7].default_value = [0.35, 0.3, 0.25, 1.0]
	nt.links.new(rim.outputs[2], bsdf.inputs["Base Color"])


def outline_material():
	if "outline" in MATS:
		return MATS["outline"]
	m = bpy.data.materials.new("outline")
	m.use_nodes = True
	nt = m.node_tree
	nt.nodes.clear()
	out = nt.nodes.new("ShaderNodeOutputMaterial")
	geo = nt.nodes.new("ShaderNodeNewGeometry")
	mix = nt.nodes.new("ShaderNodeMixShader")
	em = nt.nodes.new("ShaderNodeEmission")
	em.inputs["Color"].default_value = (0.03, 0.02, 0.03, 1)
	tr = nt.nodes.new("ShaderNodeBsdfTransparent")
	nt.links.new(geo.outputs["Backfacing"], mix.inputs[0])
	# The shell's normals point inwards: its near side is a back face and lets light through, the far side shows as a line.
	nt.links.new(em.outputs[0], mix.inputs[1])
	nt.links.new(tr.outputs[0], mix.inputs[2])
	# Only the camera sees the line; light and shadow rays go through the shell.
	lp = nt.nodes.new("ShaderNodeLightPath")
	cam_only = nt.nodes.new("ShaderNodeMixShader")
	tr2 = nt.nodes.new("ShaderNodeBsdfTransparent")
	nt.links.new(lp.outputs["Is Camera Ray"], cam_only.inputs[0])
	nt.links.new(tr2.outputs[0], cam_only.inputs[1])
	nt.links.new(mix.outputs[0], cam_only.inputs[2])
	nt.links.new(cam_only.outputs[0], out.inputs["Surface"])
	MATS["outline"] = m
	return m


# --- Figure --------------------------------------------------------------------------

def body(root):
	"""Organic body from metaballs, turned into a mesh; materials by region."""
	mb = bpy.data.metaballs.new("body")
	mb.resolution = 0.03 if S["faceted"] else 0.012
	mb.render_resolution = mb.resolution
	obj = link(bpy.data.objects.new("body_meta", mb))
	k, sh, hd, lg = S["bulk"], S["shoulders"], S["head"], S["legs"]

	# A metaball element shows about 0.57 of its radius (stiffness 2), so sizes below are the visible half-extents.
	def ell(c, sx, sy, sz, r=1.0, stiff=2.0):
		e = mb.elements.new(type="ELLIPSOID")
		e.co, e.radius, e.stiffness = c, 1.0 / 0.57, stiff
		e.size_x, e.size_y, e.size_z = sx, sy, sz
		return e

	def cap(a, b, r, stiff=2.0):
		a, b = Vector(a), Vector(b)
		e = mb.elements.new(type="CAPSULE")
		e.co = (a + b) / 2
		e.radius = r / 0.57
		e.stiffness = stiff
		e.size_x = max(0.0, (b - a).length / 2 - r * 0.5)
		e.rotation = Vector((1, 0, 0)).rotation_difference(b - a)
		return e

	hip = 0.95 * lg
	ell((0, 0, hip + 0.03), 0.15 * k, 0.11 * k, 0.1, 0.12)
	ell((0, 0.0, hip + 0.28), 0.17 * k, 0.12 * k, 0.17, 0.12)
	ell((0, -0.01, hip + 0.45), 0.2 * k * min(sh, 1.3), 0.13 * k, 0.12, 0.12)
	cap((0, 0, hip + 0.52), (0, 0, hip + 0.66), 0.055 * hd)
	head_c = Vector((0, -0.01, hip + 0.76 + 0.02 * (hd - 1)))
	ell(head_c, 0.095 * hd, 0.105 * hd, 0.12 * hd, 0.1)
	for s in (-1, 1):
		knee = (s * 0.11, -0.01, 0.5 * lg)
		cap((s * 0.09, 0, hip), knee, 0.075 * k)
		cap(knee, (s * 0.12, 0.01, 0.1), 0.058 * k)
		ell((s * 0.12, -0.04, 0.05), 0.05, 0.11, 0.045, 0.06)
		sho = Vector((s * (0.2 * k + 0.03 * sh), 0, hip + 0.47))
		elbow = sho + Vector((s * 0.17, 0.0, -0.24))
		wrist = elbow + Vector((s * 0.13, -0.04, -0.22))
		cap(sho, elbow, 0.055 * k)
		cap(elbow, wrist, 0.047 * k)
		ell(wrist + Vector((s * 0.03, -0.01, -0.06)), 0.04 * S["hands"], 0.03 * S["hands"], 0.055 * S["hands"], 0.05)
		J[f"sho{s}"], J[f"elbow{s}"], J[f"wrist{s}"], J[f"knee{s}"] = sho, elbow, wrist, Vector(knee)
	J["hip"], J["head"] = hip, head_c

	bpy.context.view_layer.update()
	dg = bpy.context.evaluated_depsgraph_get()
	me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
	bpy.data.objects.remove(obj)
	bpy.data.metaballs.remove(mb)
	b = link(bpy.data.objects.new("body", me), root)
	BODY[:] = [b]
	for kind in ("skin", "mail", "leather", "boot"):
		b.data.materials.append(material(kind))
	for p in b.data.polygons:
		c = p.center
		if c.z > hip + 0.56 or (abs(c.x) > 0.2 * k + 0.25 and c.z < hip + 0.1):
			p.material_index = 0  # head, hands
		elif c.z > hip - 0.05:
			p.material_index = 1  # mail shirt and sleeves
		elif c.z > 0.32 * lg:
			p.material_index = 2  # trousers
		else:
			p.material_index = 3  # boots
	if S["faceted"]:
		d = b.modifiers.new("lowpoly", "DECIMATE")
		d.ratio = 0.12
	smooth(b)
	return b


J = {}
BODY = []


def armor(root):
	k, sh, hd, hip = S["bulk"], S["shoulders"], S["head"], J["hip"]
	head = J["head"]
	# Tabard: a vest hugging the body and two flaps flaring out below the belt.
	# The vest is the body's own torso, pushed out a little: it fits whatever the proportions are.
	reach = 0.2 * k * min(sh, 1.3) + 0.01
	_shell("vest", root, "cloth", lambda c: hip - 0.02 < c.z < hip + 0.53 and abs(c.x) < reach, 0.014)
	for side, y in (("front", -1), ("back", 1)):
		_flap("tabard_" + side, root, y, k, hip)
	torus("belt", "leather", root, 0.165 * k, 0.026, loc=(0, 0, hip + 0.04), scale=(1.03, 0.8, 1))
	box("buckle", "trim", root, (0.07, 0.02, 0.055), 0.004, loc=(0, -0.145 * k, hip + 0.04))
	for s in (-1, 1):
		box(f"pouch{s}", "leather", root, (0.07, 0.045, 0.08), 0.008, loc=(s * 0.13 * k, -0.08 * k, hip - 0.01), rot=(0, 0, s * 25))
	if S["chest"]:
		_shell("chestplate", root, "steel", lambda c: hip + 0.22 < c.z < hip + 0.52 and abs(c.x) < 0.17 * k and c.y < 0.02, 0.03)
	# Pauldrons, two layers.
	for s in (-1, 1):
		p = J[f"sho{s}"] + Vector((s * 0.02, 0, 0.03))
		sz = 0.1 * sh
		sphere(f"pauldron{s}", "steel", root, 1.0, cut=-0.1, loc=p, rot=(0, s * 28, 0), scale=(sz * 1.1, sz * 1.15, sz * 0.8))
		sphere(f"pauldron_low{s}", "dark" if S is not STYLES["lowpoly"] else "steel", root, 1.0, cut=0.0,
			loc=p + Vector((s * 0.05 * sh, 0, -0.06 * sh)), rot=(0, s * 45, 0), scale=(sz * 0.9, sz, sz * 0.55))
		if S is STYLES["heroic"]:
			torus(f"pauld_trim{s}", "trim", root, 1.0, 0.08, loc=p + Vector((0, 0, -0.005)), rot=(0, s * 28, 0),
				scale=(sz * 1.08, sz * 1.13, sz))
		# Bracers and gauntlets.
		e, w = J[f"elbow{s}"], J[f"wrist{s}"]
		between(cyl(f"bracer{s}", "steel" if S is not STYLES["lowpoly"] else "leather", root,
			0.06 * k * S["hands"] ** 0.5, 0.05 * k * S["hands"] ** 0.5, (w - e).length * 0.75, 16), e.lerp(w, 0.55), w)
		# Greaves and boots.
		kn = J[f"knee{s}"]
		between(cyl(f"greave{s}", "steel" if S["chest"] else "boot", root, 0.07 * k, 0.065 * k, 0.3, 16),
			kn + Vector((0, -0.01, -0.04)), Vector((s * 0.12, 0, 0.12)))
		sphere(f"knee{s}", "steel", root, 1.0, cut=-0.2, loc=kn + Vector((0, -0.05, 0)), rot=(90, 0, 0),
			scale=(0.065 * k, 0.065 * k, 0.05))
	_helmet(root, head, hd)
	if S["mantle"]:
		m = torus("mantle", "fur", root, 0.15 * k, 0.07 * k, 32, 12, loc=(0, 0.01, hip + 0.53), scale=(1.25 * min(sh, 1.4), 0.95, 0.8))
		d = m.modifiers.new("fluff", "DISPLACE")
		tex = bpy.data.textures.new("fur", "CLOUDS")
		tex.noise_scale = 0.03
		d.texture, d.strength = tex, 0.04
		sub = m.modifiers.new("sub", "SUBSURF")
		sub.levels = sub.render_levels = 2
		m.modifiers.move(1, 0)
	if S["beard"]:
		# create_cone puts the wide end at -z; turned over, it hangs from the jaw.
		bd = cyl("beard", "hair", root, 0.07 * hd, 0.012, 0.17 * hd, 16, loc=head + Vector((0, -0.08 * hd, -0.17 * hd)),
			rot=(180 + 15, 0, 0), scale=(1, 0.75, 1))
		sphere("moustache", "hair", root, 0.05 * hd, u=16, v=8, loc=head + Vector((0, -0.1 * hd, -0.045 * hd)), scale=(1.3, 0.5, 0.4))
		for s in (-1, 1):
			cyl(f"braid{s}", "hair", root, 0.02, 0.012, 0.12, 8, loc=head + Vector((s * 0.035, -0.1 * hd, -0.3 * hd)),
				rot=(195, 0, 0))


def _shell(name, root, mat, keep, push):
	"""Faces of the body chosen by keep(centre), moved out along their normals and given a thickness."""
	bm = bmesh.new()
	bm.from_mesh(BODY[0].data)
	bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
	for v in bm.verts:
		v.co += v.normal * push
	obj = new_mesh(name, bm, mat, root)
	thick = obj.modifiers.new("thick", "SOLIDIFY")
	thick.thickness = 0.01
	if S["faceted"]:
		dec = obj.modifiers.new("lowpoly", "DECIMATE")
		dec.ratio = 0.2
	return obj


def _flap(name, root, y, k, hip):
	"""Part of a cone around the hips: hangs from the belt and flares out."""
	bm = bmesh.new()
	n, rows = (8 if S["faceted"] else 24), (3 if S["faceted"] else 10)
	top, low, depth = 0.165 * k, 0.24 * k, 0.5
	half = math.radians(52)
	grid = []
	for r in range(rows + 1):
		t = r / rows
		rad = top + (low - top) * t
		row = []
		for i in range(n + 1):
			a = -half + 2 * half * i / n
			x, yy = rad * math.sin(a), y * rad * math.cos(a) * 0.8
			z = -depth * t
			if S is STYLES["grim"] and r == rows:
				z += 0.05 * math.sin(i * 2.7) ** 2  # torn hem
			row.append(bm.verts.new((x, yy, z)))
		grid.append(row)
	for r in range(rows):
		for i in range(n):
			f = (grid[r][i], grid[r][i + 1], grid[r + 1][i + 1], grid[r + 1][i])
			bm.faces.new(f if y > 0 else f[::-1])
	obj = place(new_mesh(name, bm, "cloth", root), loc=(0, 0, hip + 0.02))
	so = obj.modifiers.new("thick", "SOLIDIFY")
	so.thickness = 0.012
	if S is STYLES["grim"]:
		d = obj.modifiers.new("tatter", "DISPLACE")
		tex = bpy.data.textures.new("tatter", "CLOUDS")
		tex.noise_scale = 0.06
		d.texture, d.strength = tex, 0.02
	# Trim along the hem.
	if S is STYLES["heroic"]:
		hem = obj.copy()
		hem.data = obj.data.copy()
		hem.name = name + "_trim"
		link(hem, root)
		hem.data.materials.clear()
		hem.data.materials.append(material("trim"))
		bmh = bmesh.new()
		bmh.from_mesh(hem.data)
		bmesh.ops.delete(bmh, geom=[v for v in bmh.verts if v.co.z > -depth + 0.05], context="VERTS")
		bmh.to_mesh(hem.data)
		bmh.free()
		hem.modifiers["thick"].thickness = 0.02
	return obj


def _helmet(root, head, hd):
	r = 0.118 * hd
	kind = S["helmet"]
	if kind == "closed":
		cyl("greathelm", "steel", root, r * 1.02, r * 1.05, r * 2.0, 24, loc=head + Vector((0, 0, -0.01)))
		sphere("helmtop", "steel", root, r * 1.02, cut=0.0, loc=head + Vector((0, 0, r - 0.01)), scale=(1, 1, 0.6))
		box("visor_slit", "eye", root, (r * 1.4, 0.01, 0.012), loc=head + Vector((0, -r * 1.02, 0.01)))
		box("visor_ridge", "dark", root, (0.015, 0.03, r * 1.6), 0.004, loc=head + Vector((0, -r * 1.03, -0.03)))
		for i in range(5):
			box(f"breath{i}", "eye", root, (0.006, 0.01, 0.022), loc=head + Vector((-0.04 + i * 0.012 + 0.016, -r * 1.02, -0.06)))
		return
	# Face shows under an open helmet.
	for s in (-1, 1):
		sphere(f"eye{s}", "eye", root, 0.012 * hd, u=12, v=8, loc=head + Vector((s * 0.035 * hd, -0.1 * hd, 0.0)))
	sphere("nose", "skin", root, 0.022 * hd, u=12, v=8, loc=head + Vector((0, -0.106 * hd, -0.025 * hd)))
	sphere("helm", "steel", root, r * 1.05, cut=-0.05, loc=head + Vector((0, 0.005, 0.015)))
	torus("helm_rim", "dark" if kind == "open" else "trim", root, r * 1.05, 0.012, loc=head + Vector((0, 0.005, 0.01)))
	box("noseguard", "steel", root, (0.022, 0.012, 0.075 * hd), 0.003, loc=head + Vector((0, -r * 1.06, -0.01)))
	if kind == "horned":
		for s in (-1, 1):
			for i, (r0, ln, up, out) in enumerate(((0.05, 0.16, 20, 70), (0.034, 0.14, 55, 40), (0.02, 0.1, 85, 15))):
				# Three cones in a row make a horn that sweeps out and then up.
				base = head + Vector((s * (r * 1.0 + 0.07 * i), 0.0, r * 0.45 + 0.07 * i))
				cyl(f"horn{s}_{i}", "bone", root, r0, r0 * 0.55 if i < 2 else 0.0, ln, 16,
					loc=base + Vector((s * ln * 0.35, 0, ln * 0.25)), rot=(0, s * out, 0))


def weapons(root):
	hip, k = J["hip"], S["bulk"]
	sword = bpy.data.objects.new("sword", None)
	link(sword, root)
	blade_len = 0.8 if S is not STYLES["heroic"] else 0.95
	bw = 0.055 if S is not STYLES["heroic"] else 0.09
	prism("blade", "steel", sword, [(-bw / 2, 0), (bw / 2, 0), (bw / 2, blade_len - 0.08), (0, blade_len), (-bw / 2, blade_len - 0.08)],
		0.012, loc=(0, 0, 0.0))
	box("guard", "trim" if S is not STYLES["grim"] else "dark", sword, (0.22 if S is STYLES["heroic"] else 0.16, 0.03, 0.025), 0.005)
	cyl("grip", "leather", sword, 0.016, 0.016, 0.16, 12, loc=(0, 0, -0.09))
	sphere("pommel", "trim" if S is not STYLES["grim"] else "dark", sword, 0.028, u=12, v=8, loc=(0, 0, -0.18))
	if S["sword"] == "hip":
		place(sword, loc=(-0.2 * k, 0.02, hip - 0.0), rot=(0, 180 - 15, 0))
	else:
		w = J["wrist1"]
		place(sword, loc=w + Vector((0.04, -0.03, -0.07)), rot=(-12, 180 - 12, 0))
	if S["shield"] == "round_back":
		sh = bpy.data.objects.new("shield", None)
		link(sh, root)
		cyl("shield_board", "wood", sh, 0.3, 0.3, 0.035, 32)
		torus("shield_rim", "dark", sh, 0.3, 0.018, 40, 8)
		sphere("shield_boss", "steel", sh, 0.07, cut=0.0, u=16, v=8, loc=(0, 0, 0.015))
		if S is STYLES["grim"]:
			box("sigil_v", "cloth", sh, (0.05, 0.4, 0.004), loc=(0, 0, 0.019))
			box("sigil_h", "cloth", sh, (0.4, 0.05, 0.004), loc=(0, 0.04, 0.019))
		else:
			for i in range(4):
				box(f"plank{i}", "dark", sh, (0.012, 0.56, 0.004), loc=(-0.15 + i * 0.1, 0, 0.019))
		place(sh, loc=(0.03, 0.2 * k + 0.02, hip + 0.32), rot=(-90 + 8, 0, 8))
	else:
		sh = bpy.data.objects.new("shield", None)
		link(sh, root)
		kite = [(0, 0.34), (0.2, 0.28), (0.22, 0.05), (0.12, -0.25), (0, -0.4), (-0.12, -0.25), (-0.22, 0.05), (-0.2, 0.28)]
		prism("kite", "cloth", sh, kite, 0.04)
		prism("kite_rim", "trim", sh, [(x * 1.07, z * 1.06) for x, z in kite], 0.03, loc=(0, 0.005, 0))
		box("kite_band", "trim", sh, (0.06, 0.05, 0.6), 0.005, loc=(0, -0.022, -0.03))
		box("kite_band2", "trim", sh, (0.4, 0.05, 0.06), 0.005, loc=(0, -0.022, 0.1))
		e, w = J["elbow-1"], J["wrist-1"]
		place(sh, loc=e.lerp(w, 0.5) + Vector((-0.07, -0.1, 0.0)), rot=(0, 0, -25))


def outline(root):
	if S["outline"] <= 0:
		return
	mat = outline_material()
	for obj in list(root.children_recursive):
		if obj.type != "MESH" or "thick" in obj.modifiers:
			continue  # Thin shells (vest, flaps) would turn black inside a second shell.
		obj.data.materials.append(mat)
		so = obj.modifiers.new("outline", "SOLIDIFY")
		so.thickness = S["outline"]
		so.offset = 1.0
		so.use_flip_normals = True
		so.use_rim = False
		so.material_offset = len(obj.data.materials) - 1


def stage():
	sc = bpy.context.scene
	world = bpy.data.worlds.new("world")
	sc.world = world
	world.use_nodes = True
	bgn = world.node_tree.nodes["Background"]
	bgn.inputs["Color"].default_value = col(S["world"][0])
	bgn.inputs["Strength"].default_value = 0.6
	# Ground disc that fades into the background.
	g = cyl("ground", None, None, 6.0, 6.0, 0.02, 64, loc=(0, 0, -0.01))
	gm = bpy.data.materials.new("ground")
	gm.use_nodes = True
	gb = gm.node_tree.nodes["Principled BSDF"]
	gb.inputs["Base Color"].default_value = col(S["world"][1])
	gb.inputs["Roughness"].default_value = 0.95
	g.data.materials.append(gm)
	g.is_shadow_catcher = True
	for p in g.data.polygons:
		p.use_smooth = True

	def light(name, kind, energy, loc, color="ffffff", size=1.0):
		ld = bpy.data.lights.new(name, kind)
		ld.energy = energy
		ld.color = col(color)[:3]
		if kind == "AREA":
			ld.size = size
		o = link(bpy.data.objects.new(name, ld))
		o.location = loc
		tr = o.constraints.new("TRACK_TO")
		tr.target = TARGET
		return o

	light("key", "AREA", S["key"], (-2.2, -2.6, 3.2), "fff1e0", 1.6)
	light("rim", "AREA", S["rim"], (2.0, 2.4, 2.4), S["rim_color"], 1.2)
	light("fill", "AREA", S["key"] * 0.25, (2.6, -2.0, 1.2), "a8c0ff", 2.0)

	cam_d = bpy.data.cameras.new("cam")
	cam_d.lens = 70
	cam = link(bpy.data.objects.new("cam", cam_d))
	cam.location = (1.75, -4.6, 1.45)
	tr = cam.constraints.new("TRACK_TO")
	tr.target = TARGET
	sc.camera = cam

	sc.render.engine = "CYCLES"
	sc.cycles.device = "CPU"
	sc.cycles.samples = 64
	sc.cycles.use_denoising = True
	sc.render.resolution_x = 800
	sc.render.resolution_y = 1100
	sc.render.film_transparent = True
	sc.view_settings.view_transform = "AgX"
	sc.view_settings.look = "AgX - Punchy" if S is STYLES["heroic"] else ("AgX - High Contrast" if S is STYLES["grim"] else "None")


TARGET = None


def build(style):
	global S, TARGET
	reset()
	S = STYLES[style]
	J.clear()
	root = link(bpy.data.objects.new("warrior", None))
	TARGET = link(bpy.data.objects.new("target", None))
	TARGET.location = (0, 0, 0.92)
	body(root)
	armor(root)
	weapons(root)
	outline(root)
	stage()
	render_views(root, style)
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"{style}.blend"))


def render_views(root, name):
	sc = bpy.context.scene
	for view, turn in (("front", 0), ("back", 160)):
		root.rotation_euler = (0, 0, math.radians(turn))
		sc.render.filepath = os.path.join(OUT, f"{name}_{view}.png")
		bpy.ops.render.render(write_still=True)
	root.rotation_euler = (0, 0, 0)


def build_glb(path, style, turn=0.0):
	"""A model from another tool (Tripo) on the same stage: scaled to 1.8 m, feet on the ground."""
	global S, TARGET
	reset()
	S = STYLES[style]
	bpy.ops.import_scene.gltf(filepath=path)
	parts = [o for o in bpy.context.scene.objects if o.type == "MESH"]
	root = link(bpy.data.objects.new("model", None))
	for o in bpy.context.scene.objects:
		if o.parent is None and o is not root:
			o.parent = root
	bpy.context.view_layer.update()
	pts = [o.matrix_world @ Vector(c) for o in parts for c in o.bound_box]
	lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
	hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
	f = 1.8 / (hi.z - lo.z)
	for o in list(root.children):
		o.location = (o.location - Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))) * f
		o.scale = o.scale * f
	holder = link(bpy.data.objects.new("turn", None), root)
	for o in list(root.children):
		if o is not holder:
			o.parent = holder
	holder.rotation_euler = (0, 0, math.radians(turn))
	TARGET = link(bpy.data.objects.new("target", None))
	TARGET.location = (0, 0, 0.92)
	stage()
	name = os.path.splitext(os.path.basename(path))[0]
	render_views(root, name)


if STYLE.startswith("glb="):
	_, path, st, turn = (STYLE + "=0").split("=")[:4]
	build_glb(path, st, float(turn))
else:
	for st in (STYLES if STYLE == "all" else [STYLE]):
		build(st)
