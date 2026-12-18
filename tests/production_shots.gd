extends "res://tests/early_game.gd"


func _run() -> void:
	var g := await _fresh_game("warrior")
	g.me().inv.full_kit()
	var folder := OS.get_cmdline_user_args()[0]
	g.hud.visible = false
	g.me().position = Vector3(6,0,0)
	g.structures.place("heart", Vector3(-5,0,5), 0)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.current = true
	cam.fov = 40
	cam.position = Vector3(1.7,2.1,5.75)
	cam.look_at(Vector3.UP*1.35)
	await frames(24)
	var wall := g.structures.place("wall", Vector3(-1.25,0,0), 0)
	await _capture(folder,0,22)
	var door := g.structures.place("door", Vector3(1.25,0,0), 0)
	await _capture(folder,22,44)
	g.structures.all[door].set_open(true)
	await _capture(folder,66,21)
	g.structures.all[wall].queue_free()
	g.structures.all[door].queue_free()
	g.structures.all.erase(wall)
	g.structures.all.erase(door)
	cam.position = Vector3(0.52,1.56,3.54)
	cam.look_at(Vector3.UP*0.88)
	var a := g.structures.place("kiln", Vector3(-1,0,0), 0)
	await _capture(folder,87,17)
	g.structures.place("loom", Vector3(1,0,0), 0)
	await _capture(folder,104,48)
	for i in 121:
		var t := i/120.0
		cam.position = Vector3(0.52+t*3,1.56+t*3,3.54+t*8)
		cam.look_at(Vector3.UP*0.88)
		await RenderingServer.frame_post_draw
		if i in [0,45,120]:
			get_viewport().get_texture().get_image().save_png(folder + "/stations%d.png" % i)
	g.me().position = Vector3(0,0,2.4)
	cam.position = Vector3(0,1.7,3.5)
	cam.look_at(Vector3.UP*0.88)
	g.me().inv.give("wood",10)
	for i in 3:
		g.me().inv.req_craft("charcoal",a)
	g.structures.advance_production(13)
	g.hud.visible = true
	g.hud.open_inventory(-1,a)
	await frames(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder + "/production.png")
	get_tree().quit()


func _capture(folder: String, first: int, n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(folder + "/step%03d.jpg" % (first+i), 0.94)
		await RenderingServer.frame_post_draw
