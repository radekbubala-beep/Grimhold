extends "res://tests/smoke.gd"


func _run() -> void:
	var g := await start("warrior")
	g.hud.visible = false
	g.me().position = Vector3(15, 0, 15)
	var at := Vector3(0, 0, -6)
	for n in g.world.nodes:
		if n.position.distance_to(at) < 7:
			n.deplete(Vector3.ZERO)
	g.structures.place("heart", at, 0)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.current = true
	cam.fov = 40
	var output := OS.get_cmdline_user_args()
	var folder := output[0] if not output.is_empty() else "res://build"
	await frames(60)
	for i in 121:
		var t := i/120.0
		cam.position = at + Vector3(0.86+t*6,2.56+t*3,4.52+t*7)
		cam.look_at(at + Vector3.UP*1.12)
		await RenderingServer.frame_post_draw
		if i in [0,50,120]:
			get_viewport().get_texture().get_image().save_png(folder + "/heart%d.png" % i)
	g.start_night()
	g.raid.stop()
	cam.position = at + Vector3(-1.6,2.45,4.6)
	cam.look_at(at+Vector3.UP*1.12)
	await frames(170)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder+"/heart-night.png")
	get_tree().quit()
