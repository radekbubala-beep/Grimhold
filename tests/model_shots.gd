extends "res://tests/tour.gd"
## Screenshots of a class model in the game world, lit like the game, from several sides in chosen frames of each
## animation (the model stands still at that frame). Needs a window:
##   godot --path . --resolution 1280x1280 res://tests/model_shots.tscn -- <output folder> [class] [clips] [views]
## clips, if given, replaces CLIPS: "attack:0.15,0.25;show:0.25"; views picks views by name: "front,br,shoulder".
## Files: <clip>_<frame%>_<view>.png. Views: whole body from the front, front-left, left, back and back-right, and close
## ups of the hips (front, side, back), of the back of the shoulders, the head, the shoulders and the feet.

const CLIPS := [["idle", [0.3]], ["ready", [0.3]], ["walk", [0.25]], ["run", [0.3]], ["block", [0.5]],
	["attack", [0.3, 0.5, 0.7]], ["show", [0.6]]]
const VIEWS := [["front", 0.0, 1.0, 0.1, 2.8], ["fl", 40.0, 1.0, 0.1, 2.8], ["left", 90.0, 1.0, 0.1, 2.8],
	["back", 180.0, 1.0, 0.1, 2.8], ["br", -140.0, 1.0, 0.1, 2.8], ["hipf", 15.0, 0.75, 0.0, 1.1],
	["hips", 75.0, 0.75, 0.0, 1.1], ["hipb", 170.0, 0.75, 0.0, 1.1], ["cape", 165.0, 1.35, 0.35, 1.0],
	["head", 30.0, 1.66, 0.05, 0.75], ["shoulder", 35.0, 1.4, 0.15, 1.0], ["shoulderb", -150.0, 1.4, 0.15, 1.0],
	["feet", 45.0, 0.12, 0.25, 1.0]]


func _tour() -> void:
	var args := OS.get_cmdline_user_args()
	var cls: String = args[1] if args.size() > 1 else "warrior"
	var g := await begin(cls)
	g.hud.visible = false
	var p := g.me()
	var body := ClassBody.make(cls)
	g.add_child(body)
	var at := _clear_spot(p.global_position)
	body.global_position = at
	body.set_armed(true)
	await frames(5)
	body.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.fov = 40.0
	g.add_child(cam)
	cam.current = true
	var face := -body.global_basis.z  # Towards the model's front.
	var clips := CLIPS
	if args.size() > 2 and args[2] != "":
		clips = []
		for part: String in args[2].split(";"):
			var frs := []
			for f: String in part.get_slice(":", 1).split(","):
				frs.append(f.to_float())
			clips.append([part.get_slice(":", 0), frs])
	var views := VIEWS
	if args.size() > 3:
		views = VIEWS.filter(func(v: Array) -> bool: return v[0] in args[3].split(","))
	for c: Array in clips:
		var clip: String = c[0]
		if not body.anim.has_animation(clip):
			continue
		for fr: float in c[1]:
			body.anim.play(clip)
			body.anim.seek(body.anim.current_animation_length * fr, true)
			body.anim.pause()
			for v: Array in views:
				var dir := face.rotated(Vector3.UP, deg_to_rad(v[1]))
				var target := at + Vector3(0, v[2], 0)
				cam.global_position = target + dir * v[4] + Vector3(0, v[3] * v[4], 0)
				cam.look_at(target)
				await shot("%s_%02d_%s" % [clip, roundi(fr * 100), v[0]])
	get_tree().quit()


## A place away from the artefact and its purple light with nothing standing within 4 m (trees and rocks hid the model).
func _clear_spot(from: Vector3) -> Vector3:
	var space := get_tree().root.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 4.0
	q.shape = ball
	for r: float in [7.0, 10.0, 13.0, 16.0]:
		for k in 12:
			var spot := from + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * k / 12.0)
			q.transform = Transform3D(Basis(), spot + Vector3(0, 4.5, 0))
			if space.intersect_shape(q, 1).is_empty():
				return spot
	return from + Vector3(7, 0, 2)
