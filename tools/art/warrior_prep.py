"""Step 1 of the warrior model: splits Tripo's segmented model into body, sword and shield.

blender -b --factory-startup -P tools/art/warrior_prep.py -- <segmented.glb> <out_dir>
Writes body.glb (for rigging in Tripo), sword.glb and shield.glb, all facing -Y (Blender), feet at z = 0, 1.8 m tall.
"""
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = a[0], a[1]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
parts = {o.name.split("_")[-1]: o for o in bpy.context.scene.objects if o.type == "MESH"}

# Bake every transform into the meshes, turn the model from +X to -Y and scale it to 1.8 m.
for o in parts.values():
	o.data.transform(o.matrix_world)
	o.parent = None
	o.matrix_world = Matrix.Identity(4)
turn = Matrix.Rotation(math.radians(-90), 4, "Z")
height = max(v.co.z for o in parts.values() for v in o.data.vertices)
low = min(v.co.z for o in parts.values() for v in o.data.vertices)
scale = Matrix.Scale(1.8 / (height - low), 4)
lift = Matrix.Translation((0, 0, -low))
for o in parts.values():
	o.data.transform(scale @ turn @ lift)
for o in list(bpy.context.scene.objects):
	if o.type != "MESH":
		bpy.data.objects.remove(o)


def merge_seams(o):
	bm = bmesh.new()
	bm.from_mesh(o.data)
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
	bm.to_mesh(o.data)
	bm.free()


# The sword hangs at the right hip in part 0: everything close to the line of its blade.
legs = parts["0"]
f = 1.8 / (height - low)
hilt, tip = Vector((0.11, 0.62)) * f, Vector((-0.27, 0.13)) * f  # (forward, up) before the turn


def off_blade(p):
	q = Vector((-p.y, p.z))  # after the turn forward is -Y
	t = max(0.0, min(1.0, (q - hilt).dot(tip - hilt) / (tip - hilt).length_squared))
	return (hilt + (tip - hilt) * t - q).length


bm = bmesh.new()
bm.from_mesh(legs.data)
blade = [fc for fc in bm.faces if all(v.co.x < -0.12 * f and off_blade(v.co) < 0.04 * f for v in fc.verts)]
sword_me = bpy.data.meshes.new("sword")
sbm = bmesh.new()
vmap = {}
for fc in blade:
	vs = []
	for v in fc.verts:
		if v not in vmap:
			vmap[v] = sbm.verts.new(v.co)
		vs.append(vmap[v])
	nf = sbm.faces.new(vs)
	nf.material_index = fc.material_index
uv_src = bm.loops.layers.uv.active
uv_dst = sbm.loops.layers.uv.new("UVMap")
for fc, nf in zip(blade, sbm.faces):
	for l_src, l_dst in zip(fc.loops, nf.loops):
		l_dst[uv_dst].uv = l_src[uv_src].uv
sbm.to_mesh(sword_me)
sbm.free()
bmesh.ops.delete(bm, geom=blade, context="FACES")
bm.to_mesh(legs.data)
bm.free()
sword = bpy.data.objects.new("sword", sword_me)
bpy.context.scene.collection.objects.link(sword)
sword_me.materials.append(legs.data.materials[0])
print("SWORD faces", len(sword_me.polygons))

shield = parts["2"]
shield.name = "shield"
body_parts = [parts[k] for k in ("0", "1", "3", "4", "5")]


def decimate(o, faces):
	n = len(o.data.polygons)
	if n > faces:
		m = o.modifiers.new("dec", "DECIMATE")
		m.ratio = faces / n
		bpy.context.view_layer.objects.active = o
		with bpy.context.temp_override(object=o):
			bpy.ops.object.modifier_apply(modifier="dec")


# Detail budget: about 20k triangles for the body, a few thousand for the props.
total = sum(len(o.data.polygons) for o in body_parts)
for o in body_parts:
	decimate(o, int(len(o.data.polygons) * 20000 / total))
decimate(shield, 2500)
decimate(sword, 1200)

bpy.ops.object.select_all(action="DESELECT")
for o in body_parts:
	o.select_set(True)
bpy.context.view_layer.objects.active = body_parts[0]
bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
body.name = "warrior"
merge_seams(body)


def export(objs, name):
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), use_selection=True, export_format="GLB")


export([body], "body.glb")
export([sword], "sword.glb")
export([shield], "shield.glb")
for o in (body, sword, shield):
	print("OUT", o.name, len(o.data.polygons), [round(x, 3) for x in o.dimensions])
