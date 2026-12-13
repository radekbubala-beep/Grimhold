"""Step 1 of a class model: a clean, closed body from Tripo's segmented model, plus the props for the hands.

blender -b --factory-startup -P tools/art/model_prep.py -- tools/art/classes/<class>.json
The class file (see warrior.json) names the work folder, the segments that are props (the shield), the weapons made as
separate Tripo models, what to cut off the body (a sword at the hip), which half to mirror, the cloth to drop and the
triangle budgets. Writes <work>/prep/body.glb and one GLB per prop, all facing -Y (Blender), feet at z = 0.

Tripo's mesh is closed once the copies of vertices along its UV and part seams are welded, so everything here works on
welded meshes: decimating parts with open seams separately is what tore holes into the first warrior.
Tripo shapes the two sides of a model on its own (a plate on one calf only, different boots), so one half is replaced
by the other, mirrored: armour should match left to right. Weapons worn on the body are cut off first, else the
mirror doubles them.
"""
import bpy, bmesh, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

CFG = json.load(open(sys.argv[sys.argv.index("--") + 1], encoding="utf-8"))
WORK = CFG["work"]
OUT = os.path.join(WORK, "prep")
HEIGHT = CFG.get("height", 1.8)
BELT = CFG.get("belt", HEIGHT / 2)  # Holes above it are meant (visor slits, belt rings); below it, tears are closed.
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def imported(path):
	before = set(bpy.data.objects)
	bpy.ops.import_scene.gltf(filepath=path)
	new = [o for o in bpy.data.objects if o not in before]
	for o in new:
		if o.type == "MESH":
			o.data.transform(o.matrix_world)
			o.parent = None
			o.matrix_world = Matrix.Identity(4)
	meshes = [o for o in new if o.type == "MESH"]
	for o in new:
		if o.type != "MESH":
			bpy.data.objects.remove(o)
	return meshes


parts = {o.name.split("_")[-1]: o for o in imported(os.path.join(WORK, CFG["segments"]))}

# Turn the model from +X to -Y and scale it to its height, feet on the ground.
height = max(v.co.z for o in parts.values() for v in o.data.vertices)
low = min(v.co.z for o in parts.values() for v in o.data.vertices)
place = Matrix.Scale(HEIGHT / (height - low), 4) @ Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Translation((0, 0, -low))
for o in parts.values():
	o.data.transform(place)


def weld(bm, dist=1e-4):
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)


def islands(faces):
	"""Groups of faces joined by edges."""
	left, out = set(faces), []
	while left:
		stack, comp = [left.pop()], []
		while stack:
			f = stack.pop()
			comp.append(f)
			for e in f.edges:
				for g in e.link_faces:
					if g in left:
						left.remove(g)
						stack.append(g)
		out.append(comp)
	return out


def textures(o):
	"""Base colour of each material slot as an array (rows from the bottom, like UVs)."""
	out = {}
	for i, m in enumerate(o.data.materials):
		img = next((n.image for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None) if m and m.use_nodes else None
		if img is not None:
			w, h = img.size
			out[i] = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, :, :3]
	return out


def close_holes(bm, tex=None, out=None):
	"""Caps every open loop. Where the texture runs on around the rim, the cap continues it; otherwise it takes one
	colour (copying UVs vertex by vertex would stretch it across several UV islands and smear stripes over it): with tex
	(textures() of the mesh) the colour that covers most of the rim around it, else the middle of the
	biggest rim face. Returns the caps made; out (a list) also gets their faces."""
	edges = [e for e in bm.edges if e.is_boundary]
	if not edges:
		return 0
	old = set(bm.faces)
	bmesh.ops.holes_fill(bm, edges=edges, sides=0)
	for _ in range(4):  # A rim that touches itself does not fill: widen the hole by a ring of faces and try again.
		left = [e for e in bm.edges if e.is_boundary]
		if not left:
			break
		ring = {f for e in left for v in e.verts for f in v.link_faces}
		old -= ring
		bmesh.ops.delete(bm, geom=list(ring), context="FACES")
		bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
		bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
	new = [f for f in bm.faces if f not in old]
	bmesh.ops.triangulate(bm, faces=new, quad_method="BEAUTY", ngon_method="BEAUTY")
	new = [f for f in bm.faces if f not in old]
	uv = bm.loops.layers.uv.active
	caps = islands(new)
	for cap in caps:
		rim = {g for f in cap for e in f.edges for g in e.link_faces if g in old}
		src = max(rim, key=lambda g: g.calc_area())
		mid = sum((l[uv].uv for l in src.loops), Vector((0, 0))) / len(src.loops)
		# Each rim vertex keeps the UV it has on the rim side nearest the middle; if they all lie on one UV island the cap
		# shows the texture running on through it, otherwise it takes one flat colour.
		near = {}
		for f in cap:
			for l in f.loops:
				outs = [m[uv].uv for m in l.vert.link_loops if m.face in old]
				if outs:
					near[l.vert] = min(outs, key=lambda q: (q - mid).length)
		# One island: around the rim the UVs keep step with the 3D edges (a jump to another island breaks the ratio).
		ratios = []
		for f in cap:
			for e in f.edges:
				if e.verts[0] in near and e.verts[1] in near and any(g in old for g in e.link_faces):
					d3 = e.calc_length()
					if d3 > 1e-6:
						ratios.append((near[e.verts[0]] - near[e.verts[1]]).length / d3)
		ratios.sort()
		even = bool(ratios) and ratios[-1] < 3 * ratios[len(ratios) // 2] + 1e-6
		spread = max(((q - mid).length for q in near.values()), default=1)
		if tex and not (spread < 0.06 or even):
			def colour(g):
				img = tex.get(g.material_index)
				if img is None:
					return None
				q = sum((l[uv].uv for l in g.loops), Vector((0, 0))) / len(g.loops)
				h, w = img.shape[:2]
				return img[min(h - 1, max(0, int(q.y * h))), min(w - 1, max(0, int(q.x * w)))]
			# Only the surface the cap lies in: the walls of a tear show the dark inner side of the cloth.
			n = sum((f.normal * f.calc_area() for f in cap), Vector())
			n = n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))
			ring = [g for e in {e for f in cap for e in f.edges} for g in e.link_faces if g in old]
			ring = {g for g in ring for g2 in [g] if abs(g.normal.dot(n)) > 0.5} or set(rim)
			cols = [(g, colour(g), g.calc_area()) for g in ring]
			cols = [c for c in cols if c[1] is not None]
			if cols:
				# The colour that covers most of the rim (steel around a cut in a plate, even where a belt passes).
				src = max(cols, key=lambda c: sum(o[2] for o in cols if float(np.sum((o[1] - c[1]) ** 2)) < 0.004))[0]
				mid = sum((l[uv].uv for l in src.loops), Vector((0, 0))) / len(src.loops)
		for f in cap:
			f.material_index = src.material_index
			for l in f.loops:
				l[uv].uv = near.get(l.vert, mid) if (spread < 0.06 or even) else mid
	if out is not None:
		out.extend(caps)
	return len(caps)


def trim_spikes(bm, rounds=3):
	"""Cuts the teeth off an open rim: faces with two or more open edges (left by a cut through a fine mesh)."""
	gone = 0
	for _ in range(rounds):
		teeth = [f for f in bm.faces if sum(e.is_boundary for e in f.edges) >= 2]
		if not teeth:
			break
		bmesh.ops.delete(bm, geom=teeth, context="FACES")
		bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
		gone += len(teeth)
	return gone


def close_smooth(bm, tex):
	"""Closes the open rims like close_holes, but the cap is a curved skin and not one flat fan: it gets inner points
	that are relaxed between the fixed rim, so it follows the surface around it. It shows a piece of the texture around
	the rim's main colour (leather grain where a belt was cut) at the rim's texel density, shrunk until that piece is
	all of that colour; a flat colour stays only if no piece is clean."""
	caps = []
	close_holes(bm, tex, out=caps)
	uv = bm.loops.layers.uv.active
	for cap in caps:
		cap = set(cap)
		for _ in range(2):
			inner = [e for e in {e for f in cap for e in f.edges} if all(g in cap for g in e.link_faces)]
			if not inner:
				break
			before = set(bm.faces)
			bmesh.ops.subdivide_edges(bm, edges=inner, cuts=1, use_grid_fill=True)
			grown = [f for f in bm.faces if f not in before]
			cap = {f for f in cap if f.is_valid} | set(grown)
			bmesh.ops.triangulate(bm, faces=list(cap))
			cap = {f for f in cap if f.is_valid} | {f for f in bm.faces if f not in before}
		rim = {v for f in cap for v in f.verts if any(g not in cap for g in v.link_faces)}
		free = [v for f in cap for v in f.verts if v not in rim]
		free = list(dict.fromkeys(free))
		for _ in range(30):
			new = {v: sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges) for v in free}
			for v, c in new.items():
				v.co = c
		bmesh.ops.recalc_face_normals(bm, faces=list(cap))
		# Texture: each cap triangle takes the nearest face around it and runs that face's UV mapping on over itself,
		# so the patch shows leather next to the strap and steel next to the plate.
		rest = [g for g in bm.faces if g not in cap]
		rest_verts = list({v for g in rest for v in g.verts})
		vid = {v: i for i, v in enumerate(rest_verts)}
		bvh = BVHTree.FromPolygons([v.co for v in rest_verts], [[vid[v] for v in g.verts] for g in rest])
		for f in cap:
			hit = bvh.find_nearest(f.calc_center_median())
			if hit[2] is None:
				continue
			g = rest[hit[2]]
			if len(g.verts) != 3:
				continue
			p0, p1, p2 = (l.vert.co for l in g.loops)
			u0, u1, u2 = (l[uv].uv for l in g.loops)
			e1, e2 = p1 - p0, p2 - p0
			nn = e1.cross(e2)
			if nn.length < 1e-12:
				continue
			f.material_index = g.material_index
			for l in f.loops:
				q = l.vert.co - nn * (l.vert.co - p0).dot(nn) / nn.length_squared - p0
				d00, d01, d11 = e1.dot(e1), e1.dot(e2), e2.dot(e2)
				d20, d21 = q.dot(e1), q.dot(e2)
				den = d00 * d11 - d01 * d01
				bb = (d11 * d20 - d01 * d21) / den
				cc = (d00 * d21 - d01 * d20) / den
				l[uv].uv = u0 + (u1 - u0) * bb + (u2 - u0) * cc
			img = tex.get(g.material_index) if tex else None
			if img is not None:
				h, w = img.shape[:2]
				dark = lambda q: float(np.max(img[min(h - 1, max(0, int(q.y * h))), min(w - 1, max(0, int(q.x * w)))][:3])) < 0.03
				own = (u0 + u1 + u2) / 3
				if not dark(own) and any(dark(l[uv].uv) for l in f.loops):  # Ran off its island onto the black atlas.
					for l in f.loops:
						l[uv].uv = own
	return len(caps)


def boundary_loops(edges):
	left, out = set(edges), []
	while left:
		stack = [left.pop()]
		comp = list(stack)
		while stack:
			e = stack.pop()
			for v in e.verts:
				for g in v.link_edges:
					if g in left:
						left.remove(g)
						comp.append(g)
						stack.append(g)
		out.append(comp)
	return out


def rings(seeds, max_rim, grow):
	"""Grows each island of seed faces until it is a ring with exactly two rims, one on each side of the sheet, and
	keeps the rings whose rims are small: those are holes through the sheet."""
	out = []
	for comp in islands(seeds):
		comp = set(comp)
		for _ in range(grow + 1):
			edges = {e for f in comp for e in f.edges}
			verts = {v for f in comp for v in f.verts}
			rims = boundary_loops([e for e in edges if sum(g in comp for g in e.link_faces) == 1])
			if len(verts) - len(edges) + len(comp) == 0 and len(rims) == 2:
				def size(rim):
					ps = [v.co for e in rim for v in e.verts]
					return (Vector([max(p[i] for p in ps) - min(p[i] for p in ps) for i in range(3)])).length
				if all(size(r) < max_rim for r in rims):
					out.append(comp)
				break
			comp |= {g for f in comp for e in f.edges for g in e.link_faces}
	return out


def tunnels(bm, reach=0.15, max_rim=0.22, grow=6):
	"""Holes through a thin sheet (Tripo models tears in cloth as tunnels), found from the faces of their walls: those
	look at the opposite wall of the hole from close by."""
	bm.faces.ensure_lookup_table()
	bvh = BVHTree.FromBMesh(bm)
	seen = set()
	for f in bm.faces:
		n = f.normal
		hit = bvh.ray_cast(f.calc_center_median() + n * 1e-4, n, reach)
		if hit[0] is not None and hit[2] != f.index and bm.faces[hit[2]].normal.dot(n) < -0.3:
			seen.add(f)
	return rings(seen, max_rim, grow)


def components(mask):
	"""4-connected patches of True pixels, as lists of (row, column)."""
	left = set(zip(*np.nonzero(mask)))
	out = []
	while left:
		stack = [left.pop()]
		comp = list(stack)
		while stack:
			y, x = stack.pop()
			for q in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
				if q in left:
					left.remove(q)
					stack.append(q)
					comp.append(q)
		out.append(comp)
	return out


def see_through(bm, z0=0.15, z1=BELT, step=0.004, grow=6, deep=0.04):
	"""Holes in a sheet found from outside, with parallel rays from 8 sides:
	- daylight: rays that pass through the model in a patch closed in by it on every side;
	- a hole in an outer layer (the tabard over the legs): a patch where the rays reach much deeper than all around it.
	The faces around the patch seed a ring no wider than a few times the hole, so a gap between a flap and a leg never
	takes the cloth around it."""
	bm.faces.ensure_lookup_table()
	bvh = BVHTree.FromBMesh(bm)
	cen = [f.calc_center_median() for f in bm.faces]
	found = []
	r = int(0.03 / step)
	for k in range(8):
		az = k * math.pi / 4
		d = Vector((math.cos(az), math.sin(az), 0))
		side = Vector((-d.y, d.x, 0))
		w, h = int(1.9 / step), int((z1 - z0) / step)
		depth = np.full((h, w), np.inf)
		face = np.full((h, w), -1)
		for j in range(h):
			for i in range(w):
				org = side * (-0.95 + i * step) + Vector((0, 0, z0 + j * step)) - d * 2
				hit = bvh.ray_cast(org, d, 4)
				if hit[0] is not None:
					depth[j, i] = hit[3]
					face[j, i] = hit[2]
		miss = np.isinf(depth)
		out = np.zeros_like(miss)
		out[0], out[-1], out[:, 0], out[:, -1] = miss[0], miss[-1], miss[:, 0], miss[:, -1]
		while True:  # Flood the open air in from the border; what it cannot reach is closed in.
			g = out.copy()
			g[1:] |= out[:-1]; g[:-1] |= out[1:]; g[:, 1:] |= out[:, :-1]; g[:, :-1] |= out[:, 1:]
			g &= miss
			if (g == out).all():
				break
			out = g
		if k < 4:  # Daylight looks the same from both sides.
			for comp in components(miss & ~out):
				ys, xs = np.array(comp).T
				p = side * (-0.95 + xs.mean() * step) + Vector((0, 0, z0 + ys.mean() * step))
				hole = math.sqrt(len(comp) / math.pi) * step
				seeds = set()
				for f, c in zip(bm.faces, cen):
					q = c - p
					if (q - d * q.dot(d)).length < hole + 0.02:
						seeds.add(f)
				found += rings(seeds, 4 * hole + 0.05, grow)
		# Deeper than the nearest surface within 3 cm, and closed in: neither open air nor the border next to it.
		near = depth.copy()
		pad = np.pad(depth, r, constant_values=np.inf)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				near = np.minimum(near, pad[r + dy:r + dy + h, r + dx:r + dx + w])
		behind = ~miss & (depth - near > deep)
		for comp in components(behind):
			if len(comp) < 3:
				continue
			ys, xs = np.array(comp).T
			if ys.min() == 0 or xs.min() == 0 or ys.max() == h - 1 or xs.max() == w - 1:
				continue
			mask = np.zeros_like(behind)
			mask[ys, xs] = True
			edge = np.zeros_like(mask)
			edge[1:] |= mask[:-1]; edge[:-1] |= mask[1:]; edge[:, 1:] |= mask[:, :-1]; edge[:, :-1] |= mask[:, 1:]
			edge &= ~mask
			if miss[edge].any():
				continue
			seeds = {bm.faces[i] for i in face[edge] if i >= 0}
			hole = math.sqrt(len(comp) / math.pi) * step
			found += rings(seeds, 4 * hole + 0.05, grow)
	return found


# --- Body: every part but the props, welded into one closed mesh -----------------------
PROPS = CFG.get("props", {})  # Prop name -> segment (the shield is its own segment).
body_parts = [o for k, o in parts.items() if k not in PROPS.values()]
bpy.ops.object.select_all(action="DESELECT")
for o in body_parts:
	o.select_set(True)
bpy.context.view_layer.objects.active = body_parts[0]
bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
body.name = CFG["name"]

TEX = textures(body)
bm = bmesh.new()
bm.from_mesh(body.data)
weld(bm)
print("BODY welded: open edges", sum(e.is_boundary for e in bm.edges))



def cut_worn_weapon(bm, spec):
	"""Cuts off a weapon worn on the body (a sword at the hip), lying along tip -> top (measured on the model): its blade,
	grip and pommel are everything close to that line; the crossguard is grown from there, but only on the outer side of
	the weapon, so the armour behind it stays. Faces that only touch it are its scraps (a cross of the guard left on the
	belt) and go too. The cut is closed at once with a smooth, textured patch, after the teeth of the cut are trimmed."""
	tip, top = Vector(spec["tip"]), Vector(spec["top"])
	axis = (top - tip).normalized()
	blade_len = (top - tip).length
	r_blade, r_hilt = spec.get("blade_radius", 0.035), spec.get("hilt_radius", 0.077)
	g0, g1 = spec.get("guard", [-0.27, -0.08])  # Where the guard is, measured from the top (negative: towards the tip).
	r_guard = spec.get("guard_radius", 0.13)

	def along(p):
		t = (p - tip).dot(axis)
		q = tip + axis * max(-0.02, min(blade_len + 0.3, t))
		return (q - p).length, t - blade_len

	def on_weapon(v):
		d, t = along(v.co)
		return d < (r_blade if t < -0.02 else r_hilt)

	cut = {f for f in bm.faces if all(on_weapon(v) for v in f.verts)}
	near = [v.co for v in bm.verts if 0.04 < along(v.co)[0] < r_guard and g0 <= along(v.co)[1] <= g1]
	inward = sum(near, Vector()) / len(near) - (tip + axis * (blade_len + (g0 + g1) / 2))
	inward = (inward - axis * inward.dot(axis)).normalized()  # From the weapon towards the body.

	def on_guard(v):
		d, t = along(v.co)
		q = tip + axis * (t + blade_len)
		return g0 <= t <= g1 and d < r_guard and (v.co - q).dot(inward) < 0.02

	front = list(cut)
	while front:
		grown = []
		for f in front:
			for e in f.edges:
				for g in e.link_faces:
					if g not in cut and any(on_guard(v) for v in g.verts):
						cut.add(g)
						grown.append(g)
		front = grown
	cut |= {g for f in cut for v in f.verts for g in v.link_faces if along(g.calc_center_median())[0] < r_guard + 0.03}
	bmesh.ops.delete(bm, geom=list(cut), context="FACES")
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
	print("CUT", spec.get("what", "weapon"), len(cut), "faces, teeth", trim_spikes(bm), "patches", close_smooth(bm, TEX),
		"open edges", sum(e.is_boundary for e in bm.edges))


for spec in CFG.get("cut", []):
	cut_worn_weapon(bm, spec)
# Tripo shapes the two sides on its own: a calf plate on one leg only, different boots, one side of the chest wider.
# The model stands in a T-pose, so one half is mirrored onto the other about the plane that fits the body best. The
# class file says which half to keep ("-X" or "X", the one that looks better); bmesh.ops.symmetrize copies it onto the
# other. The mirrored faces keep their UVs, so the texture is mirrored with them.
KEEP = CFG.get("mirror")


def mirror_plane(bm):
	"""x of the plane that best mirrors the upper body (above the belt, where Tripo's sides are closest)."""
	bvh = BVHTree.FromBMesh(bm)
	pts = [v.co.copy() for v in bm.verts if v.co.z > HEIGHT * 0.55][::20]
	best = None
	for i in range(-15, 16):
		c = i * 0.002
		dev = sorted(bvh.find_nearest(Vector((2 * c - p.x, p.y, p.z)))[3] for p in pts)[len(pts) // 2]
		if best is None or dev < best[1]:
			best = (c, dev)
	return best[0]


if KEEP:
	plane = mirror_plane(bm)
	bmesh.ops.translate(bm, vec=(-plane, 0, 0), verts=bm.verts)
	bmesh.ops.symmetrize(bm, input=bm.verts[:] + bm.edges[:] + bm.faces[:], direction=KEEP, dist=1e-4)
	weld(bm, 1e-5)
	print("BODY mirrored about x =", plane, "open edges", sum(e.is_boundary for e in bm.edges))
# Crumbs: anything that is not part of the body.
crumbs = [f for comp in islands(bm.faces) if len(comp) < 200 for f in comp]
bmesh.ops.delete(bm, geom=crumbs, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
# Tears through the tabard and the coat tails show daylight through the model: close them. Holes above the belt are
# meant (visor slits, belt rings) and stay.
torn = [r for r in tunnels(bm) if sum((f.calc_center_median() for f in r), Vector()).z / len(r) < BELT]
bmesh.ops.delete(bm, geom=list({f for r in torn for f in r}), context="FACES")
print("BODY crumbs removed", len(crumbs), "tears", len(torn), "caps", close_holes(bm, TEX), "open edges", sum(e.is_boundary for e in bm.edges))
# Some tears slant through the cloth so their walls do not look at each other: look for daylight from outside too.
for _ in range(12):
	closed = False
	for ring in see_through(bm):  # One at a time, and only if the mesh closes again after it.
		bm.faces.index_update()
		ids = [f.index for f in ring]
		trial = bm.copy()
		trial.faces.ensure_lookup_table()
		bmesh.ops.delete(trial, geom=[trial.faces[i] for i in ids], context="FACES")
		caps = close_holes(trial, TEX)
		if not any(e.is_boundary for e in trial.edges):
			bm.free()
			bm = trial
			closed = True
			print("BODY see-through tear", len(ids), "faces, caps", caps)
			break
		trial.free()
	if not closed:
		break


def lining(bm, seed_xz, z_top, y_min=0.04, half_width=0.25):
	"""The lining hanging behind the back tabard, seen through the arched tear at its bottom: it hangs down to the
	ground between the legs as a flat, smeared panel when the warrior crouches. Found from the face a ray from behind
	hits in the middle of the tear, grown over the faces behind the legs and under the top of the tear."""
	bvh = BVHTree.FromBMesh(bm)
	bm.faces.ensure_lookup_table()
	hit = bvh.ray_cast(Vector((seed_xz[0], 1, seed_xz[1])), Vector((0, -1, 0)))
	if hit[0] is None:
		return set()

	def inside(f):
		c = f.calc_center_median()
		return c.y > y_min and c.z < z_top and abs(c.x) < half_width

	region = {bm.faces[hit[2]]}
	front = list(region)
	while front:
		front = [g for f in front for e in f.edges for g in e.link_faces if g not in region and inside(g)]
		region.update(front)
	return region


def depth_holes(bm, z0=0.3, z1=BELT, step=0.005, ring=4, jump=0.03):
	"""Small holes straight through the cloth (eyelets, round tears): seen from the front or the back, a spot that
	reaches much deeper than everything in a ring around it (the ray went through the hole to the legs behind).
	Returns (x, z, y of the cloth, radius) for each."""
	bvh = BVHTree.FromBMesh(bm)
	xs = np.arange(-0.4, 0.4, step)
	zs = np.arange(z0, z1, step)
	out = []
	for side in (1, -1):
		d = Vector((0, -side, 0))
		depth = np.full((len(zs), len(xs)), np.nan)
		ys = np.full((len(zs), len(xs)), np.nan)
		for i, z in enumerate(zs):
			for j, x in enumerate(xs):
				h = bvh.ray_cast(Vector((x, side, z)), d)
				if h[0] is not None:
					depth[i, j] = h[3]
					ys[i, j] = h[0].y
		hole = np.zeros(depth.shape, bool)
		for i in range(ring, len(zs) - ring):
			for j in range(ring, len(xs) - ring):
				around = np.concatenate([depth[i - ring, j - ring:j + ring + 1], depth[i + ring, j - ring:j + ring + 1],
					depth[i - ring:i + ring + 1, j - ring], depth[i - ring:i + ring + 1, j + ring]])
				if not np.isnan(depth[i, j]) and not np.isnan(around).any() and depth[i, j] - around.max() > jump:
					hole[i, j] = True
		seen = np.zeros(hole.shape, bool)
		for i, j in zip(*np.nonzero(hole)):
			if seen[i, j]:
				continue
			stack, cells = [(i, j)], []
			seen[i, j] = True
			while stack:
				a, b = stack.pop()
				cells.append((a, b))
				for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					q = (a + da, b + db)
					if 0 <= q[0] < len(zs) and 0 <= q[1] < len(xs) and hole[q] and not seen[q]:
						seen[q] = True
						stack.append(q)
			ci = np.array(cells)
			x, z = float(xs[ci[:, 1]].mean()), float(zs[ci[:, 0]].mean())
			a, b = int(round(ci[:, 0].mean())), int(round(ci[:, 1].mean()))
			cloth = float(np.nanmedian(np.concatenate([ys[a - ring, b - ring:b + ring + 1], ys[a + ring, b - ring:b + ring + 1]])))
			radius = step * (max(np.ptp(ci[:, 0]), np.ptp(ci[:, 1])) / 2 + 1)
			if not any(abs(x - o[0]) < 0.02 and abs(z - o[1]) < 0.02 for o in out):
				out.append((x, z, cloth, radius))
	return out


def trial_cut(bm, pick):
	"""Deletes the faces pick(bm) chooses in a copy and closes the cut with a smooth patch; returns the copy if it closes
	again, else None."""
	trial = bm.copy()
	faces = pick(trial)
	if not faces:
		trial.free()
		return None
	bmesh.ops.delete(trial, geom=list(faces), context="FACES")
	bmesh.ops.delete(trial, geom=[v for v in trial.verts if not v.link_faces], context="VERTS")
	trim_spikes(trial)
	close_smooth(trial, TEX)
	if any(e.is_boundary for e in trial.edges):
		trial.free()
		return None
	return trial


def fill_pit(bm, spot):
	"""An eyelet in a flap that lies on the thigh is not a hole through the mesh but a pit down to the thigh, so neither
	the hole checks nor depth_holes see it; the class file names it. "at" is the bottom of the pit, "view" the direction
	it is seen along, "pit" the span along view that holds its walls and floor (from, to), "radius" its size. The walls
	and the floor are cut out and the opening is closed with a smooth patch at the flap's face. Returns the bmesh."""
	at, view = Vector(spot["at"]), Vector(spot["view"]).normalized()
	t0, t1 = spot.get("pit", [-0.012, 0.005])
	r = spot.get("radius", 0.016)

	def in_pit(v):
		d = v.co - at
		t = d.dot(view)
		return t0 < t < t1 and (d - view * t).length < r

	hit = BVHTree.FromBMesh(bm).ray_cast(at - view * 0.1, view)
	if hit[0] is None or hit[3] - 0.1 < (t0 + t1) / 2:
		return bm  # Filled already: the line stops at the flap.
	new_bm = trial_cut(bm, lambda b: {f for f in b.faces if any(in_pit(v) for v in f.verts)})
	if new_bm is None:
		print("BODY eyelet pit NOT filled at", [round(c, 3) for c in at])
		return bm
	bm.free()
	print("BODY eyelet pit filled at", [round(c, 3) for c in at])
	return new_bm


def plug_holes(bm, ref=None):
	"""Closes every hole depth_holes finds: a narrow cylinder around it is cut out and patched on both sides of the
	cloth, a wider one if the narrow one does not close or the ray still passes. With ref (a BVHTree of the mesh before
	decimation), a spot is closed only if the cloth was there before: a gap between the teeth of a torn hem shows the leg
	behind just like a hole does, and patching it left a lump with a tooth sticking out sideways. Returns the (new) bmesh."""
	for spot in CFG.get("pits", []):
		for side in ((1, -1) if KEEP else (1,)):
			bm = fill_pit(bm, dict(spot, at=[spot["at"][0] * side] + spot["at"][1:], view=[spot["view"][0] * side] + spot["view"][1:]))
	for x, z, cloth, radius in depth_holes(bm):
		if ref is not None:
			was = ref.ray_cast(Vector((x, 1 if cloth > 0 else -1, z)), Vector((0, -1 if cloth > 0 else 1, 0)))
			if was[0] is None or abs(was[0].y - cloth) > 0.04:
				print("BODY gap at x %.3f z %.3f was there before decimation: kept" % (x, z))
				continue
		for r in (radius + 0.01, radius + 0.02, radius + 0.035):
			def plug(b, x=x, z=z, cloth=cloth, r=r):
				return {f for f in b.faces if any((v.co.x - x) ** 2 + (v.co.z - z) ** 2 < r * r and abs(v.co.y - cloth) < 0.04 for v in f.verts)}
			new_bm = trial_cut(bm, plug)
			if new_bm:
				hit = BVHTree.FromBMesh(new_bm).ray_cast(Vector((x, 1 if cloth > 0 else -1, z)), Vector((0, -1 if cloth > 0 else 1, 0)))
				if hit[0] is not None and abs(hit[0].y - cloth) < 0.04:
					bm.free()
					bm = new_bm
					print("BODY hole through the cloth closed at x %.3f z %.3f (r %.3f)" % (x, z, r))
					break
				new_bm.free()
	return bm


def trim_box(bm, lo, hi, seeds=()):
	"""Cuts away loose cloth inside an axis-aligned box: tails of Tripo's cloth that hang out of the silhouette and flap
	about in the animations. With seeds, only the pieces inside the box reached from the faces nearest the seeds are cut:
	a leg that passes through the same box is a different piece and stays whole (cutting every face in a box sliced the
	backs of the calves and the outsides of the knees off the first time). Each face of the box is first cut as a plane
	through those pieces, so the cut is straight, then they are deleted. Returns the faces removed (the open cut is
	capped afterwards)."""
	lo, hi = Vector(lo), Vector(hi)
	seeds = [Vector(s) for s in seeds]

	def inside(co, eps=0.0):
		return all(lo[i] - eps <= co[i] <= hi[i] + eps for i in range(3))

	def pieces(eps=0.0):
		ins = {f for f in bm.faces if inside(f.calc_center_median(), eps)}
		if not seeds:
			return ins
		out = set()
		for s in seeds:
			if not ins - out:
				break
			start = min(ins - out, key=lambda f: (f.calc_center_median() - s).length)
			if (start.calc_center_median() - s).length > 0.03:
				print("BODY trim seed", [round(c, 3) for c in s], "found nothing")
				continue
			region, front = {start}, [start]
			while front:
				front = [g for f in front for e in f.edges for g in e.link_faces if g in ins and g not in region]
				region.update(front)
			out |= region
		return out

	for co, no in (((0, 0, hi.z), (0, 0, 1)), ((0, 0, lo.z), (0, 0, 1)), ((lo.x, 0, 0), (1, 0, 0)), ((hi.x, 0, 0), (1, 0, 0)),
			((0, lo.y, 0), (0, 1, 0)), ((0, hi.y, 0), (0, 1, 0))):
		near = pieces(0.01)
		near |= {g for f in near for v in f.verts for g in v.link_faces}
		geom = list(near | {e for f in near for e in f.edges} | {v for f in near for v in f.verts})
		bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, dist=1e-6)
	gone = list(pieces())
	bmesh.ops.delete(bm, geom=gone, context="FACES")
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
	return len(gone)


if CFG.get("lining"):
	new_bm = trial_cut(bm, lambda b: lining(b, **CFG["lining"]))
	if new_bm:
		bm.free()
		bm = new_bm
	print("BODY lining in the back tear removed:", new_bm is not None)
# Loose tails: the class file lists boxes and seed points on the pieces to cut away; with a mirrored body each box is
# cut on both sides. Bits of a cut tail left floating go with it.
for box in CFG.get("trim", []):
	lo, hi = box["box"][0], box["box"][1]
	seeds = box.get("seeds", [])
	sides = [(lo, hi, seeds)]
	if KEEP and abs(lo[0] + hi[0]) > 1e-6:
		sides.append(([-hi[0]] + lo[1:], [-lo[0]] + hi[1:], [[-s[0]] + s[1:] for s in seeds]))
	n = sum(trim_box(bm, a, b, s) for a, b, s in sides)
	loose = [f for comp in islands(bm.faces) if len(comp) < 200 for f in comp]
	bmesh.ops.delete(bm, geom=loose, context="FACES")
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
	print("BODY trimmed", box.get("what", ""), n, "faces, loose bits", len(loose), "caps", close_holes(bm, TEX), "open edges", sum(e.is_boundary for e in bm.edges))
bm = plug_holes(bm)
bm.to_mesh(body.data)
bm.free()

# --- Props: segments of Tripo's model (the shield) and weapons made as their own Tripo model ---------------
props = {}
for name, seg in PROPS.items():
	props[name] = parts[seg]
	props[name].name = name


def oriented_blade(o, length):
	"""A bladed weapon laid along +X with the pommel at x = 0 and the crossguard along Y, scaled to length. The tip is
	the end farther from the crossguard, which is the widest cross-section."""
	pts = np.array([v.co for v in o.data.vertices])
	c = pts.mean(axis=0)
	_, _, vt = np.linalg.svd(pts - c, full_matrices=False)
	ax = vt[0]
	t = (pts - c) @ ax
	bins = np.linspace(t.min(), t.max(), 41)
	width = []
	for i in range(40):
		m = (t >= bins[i]) & (t <= bins[i + 1])
		q = pts[m] - c - np.outer(t[m], ax)
		width.append(np.linalg.norm(q, axis=1).max() if m.any() else 0)
	guard_t = (bins[int(np.argmax(width))] + bins[int(np.argmax(width)) + 1]) / 2
	if abs(guard_t - t.min()) > abs(guard_t - t.max()):
		ax = -ax  # +ax from the pommel to the tip.
	t = (pts - c) @ ax
	wide = vt[1] if abs(np.dot(vt[1], ax)) < 0.5 else vt[2]  # Across the edge: the guard's long side.
	x = Vector(ax)
	y = Vector(wide - ax * np.dot(wide, ax)).normalized()
	frame = Matrix((x, y, x.cross(y))).to_4x4()  # Rows: world -> weapon frame.
	k = length / (t.max() - t.min())
	o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((-float(t.min()), 0, 0)) @ frame @ Matrix.Translation(-Vector(c)))
	xs = [v.co.x for v in o.data.vertices]
	print("WEAPON", o.name, "length", round(max(xs) - min(xs), 3), "pommel at", round(min(xs), 3))


for name, spec in CFG.get("weapons", {}).items():
	pieces = imported(os.path.join(WORK, spec["src"]))
	bpy.ops.object.select_all(action="DESELECT")
	for o in pieces:
		o.select_set(True)
	bpy.context.view_layer.objects.active = pieces[0]
	if len(pieces) > 1:
		bpy.ops.object.join()
	o = bpy.context.view_layer.objects.active
	o.name = name
	if spec.get("kind", "blade") == "blade":
		oriented_blade(o, spec["length"])
	props[name] = o
for o in props.values():
	bm = bmesh.new()
	bm.from_mesh(o.data)
	weld(bm, 1e-5)
	print(o.name, "holes closed", close_holes(bm, textures(o)))
	bm.to_mesh(o.data)
	bm.free()


def stretched(o):
	"""Faces whose texture is smeared or squashed: far more or far less texture per square metre than is usual for their
	material (a corner pulled into another UV island, or all corners onto one texel, often of the black atlas background)."""
	bm = bmesh.new()
	bm.from_mesh(o.data)
	uv = bm.loops.layers.uv.active
	dens = {}
	for f in bm.faces:
		a = f.calc_area()
		if a > 1e-7:
			c = [l[uv].uv for l in f.loops]
			if c[0] == c[1] == c[2]:
				continue  # One colour on purpose (a cap); a point on the atlas background is caught by over_gutter.
			dens.setdefault(f.material_index, []).append((abs((c[1] - c[0]).cross(c[2] - c[0])) / 2 / a, f.index))
	bad = set()
	for vals in dens.values():
		med = float(np.median([d for d, _ in vals]))
		bad |= {i for d, i in vals if d > 8 * med or d < med / 40}  # Smeared or squashed to a point.
	bm.free()
	return bad


def uv_tris(o):
	"""(material, UVs of the 3 corners) of every triangle of a triangulated mesh."""
	me = o.data
	uvs = np.zeros(len(me.loops) * 2, dtype=np.float32)
	me.uv_layers.active.data.foreach_get("uv", uvs)
	uvs = uvs.reshape(-1, 2)
	mats = np.zeros(len(me.polygons), dtype=np.int32)
	me.polygons.foreach_get("material_index", mats)
	start = np.zeros(len(me.polygons), dtype=np.int32)
	me.polygons.foreach_get("loop_start", start)
	return mats, uvs[start[:, None] + np.arange(3)[None, :]]


def coverage(o, size):
	"""Texels of each material that the full mesh's UV islands cover (plus a 3 texel margin): the rest of the atlas is
	background that no surface should show."""
	mats, tris = uv_tris(o)
	masks = {}
	for m in np.unique(mats):
		w, h = size[m]
		mask = np.zeros((h, w), dtype=bool)
		for t in tris[mats == m] * (w - 1, h - 1):
			x0, y0 = np.floor(t.min(axis=0)).astype(int) - 1
			x1, y1 = np.ceil(t.max(axis=0)).astype(int) + 1
			gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
			(ax, ay), (bx, by), (cx, cy) = t
			d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
			if abs(d) < 1e-12:
				continue
			l1 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / d
			l2 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / d
			inside = (l1 > -0.2) & (l2 > -0.2) & (1 - l1 - l2 > -0.2)
			mask[np.clip(gy[inside], 0, h - 1) % h, np.clip(gx[inside], 0, w - 1) % w] = True
		for _ in range(3):  # Margin.
			mask[1:] |= mask[:-1]
			mask[:-1] |= mask[1:]
			mask[:, 1:] |= mask[:, :-1]
			mask[:, :-1] |= mask[:, 1:]
		masks[m] = mask
	return masks


N_SAMPLE = 14
BARY = np.array([(a, b, N_SAMPLE - a - b) for a in range(N_SAMPLE + 1) for b in range(N_SAMPLE + 1 - a)], dtype=np.float32) / N_SAMPLE


def over_gutter(o, masks):
	"""Triangles whose UV passes over the atlas background: {face index: a UV point inside it, on its island}."""
	mats, tris = uv_tris(o)
	pts = np.einsum("sk,fkd->fsd", BARY, tris)  # (faces, samples, 2)
	out = {}
	for m, mask in masks.items():
		h, w = mask.shape
		sel = np.nonzero(mats == m)[0]
		q = pts[sel]
		on = mask[np.clip((q[..., 1] % 1) * (h - 1), 0, h - 1).astype(int), np.clip((q[..., 0] % 1) * (w - 1), 0, w - 1).astype(int)]
		mid = tris[sel].mean(axis=1)
		for k in np.nonzero(~on.all(axis=1) & on.any(axis=1))[0]:
			good = q[k][on[k]]
			out[int(sel[k])] = good[np.argmin(np.linalg.norm(good - mid[k], axis=1))]
	return out


def decimate(o, faces, symmetric=False):
	"""Collapse to the budget. Triangles that then reach across a UV seam (smeared, squashed, or passing over the
	background of the atlas) take one flat colour: from inside themselves, or from the biggest healthy face next to them.
	Taking the UVs again from the full mesh smears far more. A mirrored body is collapsed alike on both sides of x = 0,
	else one side kept a thin flap the other lost and the two hips came out different."""
	n = len(o.data.polygons)
	if n <= faces:
		# Under the budget the full mesh stays, with Tripo's own UVs and textures: only the clean-up below.
		bm = bmesh.new()
		bm.from_mesh(o.data)
		weld(bm, 1e-5)
		keys = {}
		for f in bm.faces:
			keys.setdefault(frozenset(f.verts), []).append(f)
		bmesh.ops.delete(bm, geom=[f for fs in keys.values() if len(fs) > 1 for f in fs], context="FACES")
		bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
		caps = close_holes(bm, textures(o))
		bm.to_mesh(o.data)
		bm.free()
		print("DECIMATE", o.name, "kept whole:", n, "faces, caps", caps)
		return
	bpy.context.view_layer.objects.active = o
	with bpy.context.temp_override(object=o, active_object=o):
		bpy.ops.object.mode_set(mode="EDIT")
		bpy.ops.mesh.select_all(action="SELECT")
		bpy.ops.mesh.quads_convert_to_tris()
		bpy.ops.object.mode_set(mode="OBJECT")
	tex = textures(o)
	masks = coverage(o, {m: (t.shape[1], t.shape[0]) for m, t in tex.items()})
	m = o.modifiers.new("dec", "DECIMATE")
	m.ratio = faces / len(o.data.polygons)
	m.use_collapse_triangulate = True
	if symmetric:
		m.use_symmetry = True
		m.symmetry_axis = "X"
	with bpy.context.temp_override(object=o, active_object=o):
		bpy.ops.object.modifier_apply(modifier="dec")
	gutter = over_gutter(o, masks)
	bad_ids = stretched(o)
	bm = bmesh.new()
	bm.from_mesh(o.data)
	bm.faces.ensure_lookup_table()
	uv = bm.loops.layers.uv.active
	for i, q in gutter.items():
		if i not in bad_ids:
			for l in bm.faces[i].loops:
				l[uv].uv = Vector(q)
	bad = {bm.faces[i] for i in bad_ids}
	for comp in islands(bad):
		rim = {g for f in comp for e in f.edges for g in e.link_faces if g not in bad}
		if rim:
			src = max(rim, key=lambda g: g.calc_area())
			mid = sum((l[uv].uv for l in src.loops), Vector((0, 0))) / len(src.loops)
			for f in comp:
				f.material_index = src.material_index
				for l in f.loops:
					l[uv].uv = mid
	weld(bm, 1e-5)
	# Where a collapse folds the surface onto itself two faces end up on the same corners; Blender drops one of them
	# later, which opens the mesh. Take both away and cap the hole.
	keys = {}
	for f in bm.faces:
		keys.setdefault(frozenset(f.verts), []).append(f)
	bmesh.ops.delete(bm, geom=[f for fs in keys.values() if len(fs) > 1 for f in fs], context="FACES")
	caps = close_holes(bm, tex)
	bm.to_mesh(o.data)
	bm.free()
	print("DECIMATE", o.name, "caps", caps, n, "->", len(o.data.polygons), "flat-coloured: smeared", len(bad), "over the atlas background",
		len(gutter), "left", len(over_gutter(o, masks)))


def rebake(o, hi, size):
	"""A new texture for the decimated body, baked from the full mesh: decimation leaves triangles that reach across
	the seams of Tripo's atlas (smeared or flat-coloured patches, hard steps in colour), so the decimated mesh gets its
	own UV layout and one texture of size x size, and each of its texels takes the colour of the full mesh under it."""
	bpy.ops.object.select_all(action="DESELECT")
	o.select_set(True)
	bpy.context.view_layer.objects.active = o
	old_uv = o.data.uv_layers.active.name
	o.data.uv_layers.new(name="baked")
	o.data.uv_layers.active = o.data.uv_layers["baked"]
	with bpy.context.temp_override(object=o, active_object=o):
		bpy.ops.object.mode_set(mode="EDIT")
		bpy.ops.mesh.select_all(action="SELECT")
		bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002, area_weight=0.0, scale_to_bounds=True)
		bpy.ops.uv.pack_islands(margin=0.002, rotate=True)
		bpy.ops.object.mode_set(mode="OBJECT")
	img = bpy.data.images.new(o.name + "_color", size, size, alpha=False)
	src = o.data.materials[0]
	p_old = next(n for n in src.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	mat = bpy.data.materials.new(o.name)
	mat.use_nodes = True
	nodes = mat.node_tree.nodes
	bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
	for k in ("Roughness", "Metallic"):
		bsdf.inputs[k].default_value = p_old.inputs[k].default_value
	tex = nodes.new("ShaderNodeTexImage")
	tex.image = img
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	nodes.active = tex
	# The full mesh shows its base colour as light, so the bake takes the texture as it is.
	for slot in hi.material_slots:
		m = slot.material.copy()
		slot.link = "OBJECT"
		slot.material = m
		t = next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE")
		em = m.node_tree.nodes.new("ShaderNodeEmission")
		m.node_tree.links.new(t.outputs["Color"], em.inputs["Color"])
		out = next(n for n in m.node_tree.nodes if n.type == "OUTPUT_MATERIAL")
		m.node_tree.links.new(em.outputs["Emission"], out.inputs["Surface"])
	o.data.materials.clear()
	o.data.materials.append(mat)
	for poly in o.data.polygons:
		poly.material_index = 0
	sc = bpy.context.scene
	sc.render.engine = "CYCLES"
	sc.cycles.device = "CPU"
	sc.cycles.samples = 1
	sc.render.bake.use_selected_to_active = True
	sc.render.bake.cage_extrusion = 0.01
	sc.render.bake.max_ray_distance = 0.04
	sc.render.bake.margin = 6
	hi.hide_render = False
	hi.select_set(True)
	o.select_set(True)
	bpy.context.view_layer.objects.active = o
	bpy.ops.object.bake(type="EMIT")
	img.pack()
	o.data.uv_layers.remove(o.data.uv_layers[old_uv])
	o.data.uv_layers["baked"].name = "UVMap"
	print("REBAKE", o.name, size, "px from", len(hi.data.polygons), "faces")


# Detail budget (triangles) per part from the class file. Closed meshes keep closed.
BUDGET = CFG.get("budget", {})
BAKE = CFG.get("bake", 2048)
hi = None
if BAKE:
	hi = body.copy()
	hi.data = body.data.copy()
	hi.name = "full_body"
	bpy.context.scene.collection.objects.link(hi)
decimate(body, BUDGET.get("body", 20000), symmetric=bool(KEEP))
for name, o in props.items():
	decimate(o, BUDGET.get(name, 2000))
# Decimating can open a small hole through thin cloth again: look once more.
bm = bmesh.new()
bm.from_mesh(body.data)
TEX = textures(body)
ref = None
if hi:
	ref_bm = bmesh.new()
	ref_bm.from_mesh(hi.data)
	ref = BVHTree.FromBMesh(ref_bm)
	ref_bm.free()
bm = plug_holes(bm, ref)
# Decimating can also cut a thin tip of the hem off into a floating crumb: drop every piece but the body.
crumbs = [f for comp in islands(bm.faces) if len(comp) < 200 for f in comp]
bmesh.ops.delete(bm, geom=crumbs, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
print("BODY crumbs after decimation removed", len(crumbs))
bm.to_mesh(body.data)
bm.free()
if hi:
	rebake(body, hi, BAKE)
for o in list(bpy.data.objects):
	if o is not body and o not in props.values():
		bpy.data.objects.remove(o)


def metal_rough(o):
	"""Tripo's segments come with a colour texture only, so every surface rendered as matte clay (metallic 0, roughness
	0.9) and the steel looked like painted plaster. Each colour texture gets a metallic-roughness texture worked out from
	the colour itself: grey, unsaturated texels are steel (metallic, fairly smooth, rougher where darker or rusty),
	brown and red ones leather, cloth and fur (not metallic, rough). Linked the way glTF expects (green roughness, blue
	metallic), so the game reads it."""
	done = 0
	for mat in o.data.materials:
		if mat is None or not mat.use_nodes:
			continue
		nt = mat.node_tree
		bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
		tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
		if bsdf is None or tex is None or tex.image is None or bsdf.inputs["Metallic"].is_linked:
			continue
		w, h = tex.image.size
		px = np.array(tex.image.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, :, :3]
		mx, mn = px.max(axis=2), px.min(axis=2)
		sat = (mx - mn) / np.maximum(mx, 1e-3)
		warm = np.clip((px[:, :, 0] - px[:, :, 2] - 0.03) / 0.08, 0, 1)
		metal = np.clip((0.24 - sat) / 0.1, 0, 1) * np.clip((mx - 0.12) / 0.1, 0, 1) * (1 - warm)
		# Decided texel by texel the steel came out in camouflage blotches: the mask is blurred over about 1/170 of the
		# texture, so a plate is metal as a whole and only its rusty patches fade out.
		r = max(2, w // 170)
		for axis in (0, 1):
			c = np.cumsum(np.pad(metal, [(r + 1, r) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis=axis)
			metal = (np.take(c, range(2 * r + 1, c.shape[axis]), axis=axis) - np.take(c, range(0, c.shape[axis] - 2 * r - 1), axis=axis)) / (2 * r + 1)
		rough = metal * np.clip(0.6 - 0.3 * mx, 0.35, 0.55) + (1 - metal) * 0.88
		out = np.ones((h, w, 4), dtype=np.float32)
		out[:, :, 1] = rough
		out[:, :, 2] = metal * METAL
		img = bpy.data.images.new(tex.image.name + "_mr", w, h, alpha=False)
		img.colorspace_settings.name = "Non-Color"
		img.pixels = out.ravel()
		img.pack()
		node = nt.nodes.new("ShaderNodeTexImage")
		node.image = img
		sep = nt.nodes.new("ShaderNodeSeparateColor")
		nt.links.new(tex.inputs["Vector"].links[0].from_socket if tex.inputs["Vector"].is_linked else node.inputs["Vector"], node.inputs["Vector"]) if tex.inputs["Vector"].is_linked else None
		nt.links.new(node.outputs["Color"], sep.inputs["Color"])
		nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
		nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
		done += 1
		print("PBR", o.name, mat.name, "%d px, steel %.0f%%" % (w, 100 * metal.mean()))
	return done


METAL = CFG.get("metal", 0.6)  # How metallic the steel is: higher is darker and shinier without reflections around.
if CFG.get("pbr", True):
	for o in [body] + list(props.values()):
		metal_rough(o)


def export(o, name):
	bpy.ops.object.select_all(action="DESELECT")
	o.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), use_selection=True, export_format="GLB")


export(body, "body.glb")
for name, o in props.items():
	export(o, name + ".glb")
for o in [body] + list(props.values()):
	bm = bmesh.new()
	bm.from_mesh(o.data)
	weld(bm, 1e-5)
	print("OUT", o.name, len(o.data.polygons), "faces, open edges", sum(e.is_boundary for e in bm.edges), [round(x, 3) for x in o.dimensions])
	bm.free()
