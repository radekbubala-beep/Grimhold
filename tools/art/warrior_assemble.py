"""Step 2 of the warrior model: the rigged body from Tripo, its animations and the props in its hands, as one GLB for Godot.

blender -b --factory-startup -P tools/art/warrior_assemble.py -- <work_dir> <out.glb> [preview_dir]
work_dir holds rigged.glb (Tripo rig), clips/<name>.glb (Tripo retargets, skeleton only) and prep/sword.glb, prep/shield.glb
(from warrior_prep.py). The model is scaled to 1.8 m, faces -Y in Blender (+Z in Godot) and stands on z = 0.
Animations keep the clip file names: idle, walk, run, attack, block, down, show.
With preview_dir it also renders a few frames of every animation there, to check the grip.
"""
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
WORK, OUT = a[0], a[1]
PREVIEW = a[2] if len(a) > 2 else ""
LOOPS = ("idle", "walk", "run", "block")  # Cycles: stay in place, so the game moves the body.
CLIPS = ("idle", "walk", "run", "attack", "block", "down", "show")
SOURCE = {"walk": "walk_plain"}  # The generated "walk with sword and shield" drifts upwards; Tripo's preset walk does not.

bpy.ops.wm.read_factory_settings(use_empty=True)


def imported(path):
	before = set(bpy.data.objects)
	bpy.ops.import_scene.gltf(filepath=path)
	return [o for o in bpy.data.objects if o not in before]


# --- Body ----------------------------------------------------------------------------
objs = imported(os.path.join(WORK, "rigged.glb"))
arm = next(o for o in objs if o.type == "ARMATURE")
for o in objs:
	if o.type == "MESH" and o.parent != arm:
		bpy.data.objects.remove(o)  # Tripo adds a stray sphere next to the model.
meshes = [o for o in arm.children if o.type == "MESH"]
root = arm.parent
bpy.context.view_layer.update()
zs = [(o.matrix_world @ v.co).z for o in meshes for v in o.data.vertices]
k = 1.8 / (max(zs) - min(zs))
root.scale = (k, k, k)
root.location.z -= min(zs) * k
bpy.context.view_layer.update()
print("SCALE", round(k, 3))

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


sword = next(o for o in imported(os.path.join(WORK, "prep", "sword.glb")) if o.type == "MESH")
shield = next(o for o in imported(os.path.join(WORK, "prep", "shield.glb")) if o.type == "MESH")
sword.name, shield.name = "sword", "shield"

# Sword: the blade leaves the fist on the thumb side, the edge in the plane of the fist.
c, (along, wide, flat), pts = axes(sword)
proj = (pts - np.array(c)) @ np.array(along)
if pts[proj.argmax()][2] < pts[proj.argmin()][2]:
	along = -along  # Point from the pommel to the tip (the pommel was the higher end at the hip).
pommel = c + along * float(((pts - np.array(c)) @ np.array(along)).min())
grip = pommel + along * 0.1  # Middle of the grip, a hand's width from the pommel end.
hand, hand_tail = bone_world("R_Hand")
mid = bone_world("R_Mid1")[0]
thumb = bone_world("R_Thumb1")[0]
palm = hand.lerp(mid, 0.55)
knuckle = (mid - hand).normalized()
blade_dir = (thumb - palm)
blade_dir = (blade_dir - knuckle * blade_dir.dot(knuckle)).normalized()
down = blade_dir.cross(knuckle).normalized()
if down.z > 0:
	down = -down
palm = palm + down * 0.02
# Local frame of the sword: x = along the blade, y = across the edge, z = flat side.
src = frame(along, wide, along.cross(wide), grip)
dst = frame(blade_dir, -down, blade_dir.cross(-down), palm)
attach(sword, "R_Hand", dst @ src.inverted() @ sword.matrix_world)

# Shield: strapped to the outer side of the left forearm, the boss facing out.
c, (s1, s2, normal), pts = axes(shield)
depth = (pts - np.array(c)) @ np.array(normal)
if abs(depth.max()) < abs(depth.min()):
	normal = -normal  # Point to the boss side.
fore, _ = bone_world("L_Forearm")
wrist = bone_world("L_Hand")[0]
along_arm = (wrist - fore).normalized()
lmid = bone_world("L_Mid1")[0]
lthumb = bone_world("L_Thumb1")[0]
palm_n = (lmid - wrist).cross(lthumb - wrist).normalized()  # Out of the back of the hand.
if palm_n.z < 0:
	palm_n = -palm_n
out = (palm_n - along_arm * palm_n.dot(along_arm)).normalized()
centre = fore.lerp(wrist, 0.45)
src = frame(s1, normal.cross(s1), normal, c)
dst = frame(along_arm, out.cross(along_arm), out, centre + out * 0.05)
attach(shield, "L_Forearm", dst @ src.inverted() @ shield.matrix_world)

arm.data.pose_position = "POSE"
bpy.context.view_layer.update()

# --- Export --------------------------------------------------------------------------
bpy.ops.object.select_all(action="DESELECT")
for o in [root, arm, sword, shield] + meshes:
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
