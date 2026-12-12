"""A tool held in the hand (axe, pickaxe, hammer) from a Tripo model, ready for ToolProps in Godot.

blender -b --factory-startup -P tools/art/tool_prep.py -- tools/art/tools.json [tool ...]
tools.json names, per tool, the Tripo GLB, its length in metres, where the hand holds the handle (share of the length
from the bottom) and the triangle budget. Writes models/tools/<tool>.glb in ToolProps' frame: in Godot the handle runs
along +Y with the grip at the origin and the head points to -Z (in Blender: handle along +Z, head to +Y).

The handle is the long axis of the model. The head is at the end that is wider across, and its blade (or the longer
spike of a pickaxe) shows which way -Z goes: the side where the head reaches farther from the handle.
"""
import bpy, bmesh, sys, os, json
import numpy as np
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
CFG = json.load(open(a[0], encoding="utf-8"))
ONLY = a[1:] or list(CFG)
OUT = "models/tools"
os.makedirs(OUT, exist_ok=True)


def prepare(name, spec):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	bpy.ops.import_scene.gltf(filepath=spec["src"])
	meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
	bpy.ops.object.select_all(action="DESELECT")
	for o in meshes:
		o.select_set(True)
	bpy.context.view_layer.objects.active = meshes[0]
	if len(meshes) > 1:
		bpy.ops.object.join()
	o = bpy.context.view_layer.objects.active
	bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	for x in list(bpy.context.scene.objects):
		if x is not o:
			bpy.data.objects.remove(x)
	o.name = name
	bm = bmesh.new()
	bm.from_mesh(o.data)
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
	bm.to_mesh(o.data)
	bm.free()

	pts = np.array([v.co for v in o.data.vertices])
	c = pts.mean(axis=0)
	_, _, vt = np.linalg.svd(pts - c, full_matrices=False)
	ax = vt[0]
	t = (pts - c) @ ax
	span = t.max() - t.min()
	# The head is at the end that is wider across the handle.
	def width(lo, hi):
		m = (t >= lo) & (t <= hi)
		q = pts[m] - c - np.outer(t[m], ax)
		return np.linalg.norm(q, axis=1).max() if m.any() else 0.0
	if width(t.min(), t.min() + 0.2 * span) > width(t.max() - 0.2 * span, t.max()):
		ax, t = -ax, -t
	# Handle axis: the line through the bottom half (the head would pull a fit of the whole model off the handle).
	low = t < t.min() + 0.5 * span
	q = pts[low] - c - np.outer(t[low], ax)
	off = q.mean(axis=0)
	head = t > t.max() - 0.25 * span
	reach = pts[head] - c - off - np.outer(t[head], ax)
	far = reach[np.argmax(np.linalg.norm(reach, axis=1))]
	side = Vector(far).normalized()  # Where the head reaches farthest: -Z in Godot, +Y in Blender.
	z = Vector(ax)
	y = (side - z * side.dot(z)).normalized()
	x = y.cross(z)
	rot = Matrix((x, y, z)).to_4x4()  # Rows: world -> tool frame.
	k = spec["length"] / span
	grip = spec.get("grip", 0.12)
	origin = Vector(c + off) + z * float(t.min() + grip * span)
	o.data.transform(Matrix.Scale(k, 4) @ rot @ Matrix.Translation(-origin))

	budget = spec.get("budget", 1500)
	if len(o.data.polygons) > budget:
		bpy.context.view_layer.objects.active = o
		m = o.modifiers.new("dec", "DECIMATE")
		m.ratio = budget / len(o.data.polygons)
		m.use_collapse_triangulate = True
		with bpy.context.temp_override(object=o, active_object=o):
			bpy.ops.object.modifier_apply(modifier="dec")
	bpy.ops.object.select_all(action="DESELECT")
	o.select_set(True)
	path = os.path.join(OUT, name + ".glb")
	bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB")
	zs = [v.co.z for v in o.data.vertices]
	print("TOOL", name, len(o.data.polygons), "faces, length", round(max(zs) - min(zs), 3), "grip at", round(-min(zs), 3), "->", path)


for name in ONLY:
	prepare(name, CFG[name])
