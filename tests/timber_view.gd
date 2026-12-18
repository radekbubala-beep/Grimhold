extends "res://tests/smoke.gd"

const M := Parts.MODULE
const H := Parts.STOREY


func piece(id: String, x: float, y: float, z: float, turn := 0) -> void:
	var node := Node3D.new()
	Game.inst.add_child(node)
	node.position = Vector3(x*M, y*H, z*M)
	node.rotation.y = turn * PI/2
	Structure.build_visual(node, id)


func _run() -> void:
	Net.start_sandbox(42)
	await frames(18)
	var g := Game.inst
	for layer in get_tree().root.find_children("*","CanvasLayer",true,false):
		layer.hide()
	for resource in g.world.nodes:
		if resource.position.z > 0 and resource.position.length() < 28:
			resource.hide()
	g.me().position = Vector3(0,0,-3)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	for x in range(-2,3):
		for z in range(-2,3):
			piece("floor", x, 0, z)
			if abs(x)==2 or abs(z)==2:
				piece("flat_roof", x, 1, z)
			if abs(x)==2 and abs(z)==2:
				for side in 4:
					var d := Vector3.BACK.rotated(Vector3.UP, side*PI/2)*0.5
					piece("slit", x+d.x, 1, z+d.z, side)
				piece("spire", x, 2, z)
	for side in 4:
		for i in range(-2,3):
			var p := Vector3(i,0,2.5).rotated(Vector3.UP, side*PI/2)
			piece("gate" if side==0 and i==0 else "wall", p.x, 0, p.z, side)
			if abs(i)<2:
				piece("battlement", p.x, 1, p.z, side)
	for sign_x in [-1,1]:
		g.structures.place("torch", Vector3(sign_x*1.52,0.65,6.65),0)
		g.structures.place("torch", Vector3(sign_x*5, H,6.66),0)
	piece("stairs", 0, 0, -1)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.current = true
	cam.fov = 39
	DirAccess.make_dir_recursive_absolute("res://build/timber")
	var args := OS.get_cmdline_user_args()
	var tag := args[0].get_file() if args.size() else "fort"
	for night in [false,true]:
		g.sky.show_state(night,0.42,"",8)
		for i in range(61):
			var t := smoothstep(0,60,i)
			cam.position = Vector3(1.0,0.54,7.36).lerp(Vector3(10,8,23),t)
			cam.look_at(Vector3(1.18,0.45,6.25).lerp(Vector3(0,3.15,0),t))
			if i==0:
				for j in 8:
					await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if i in [0,10,20,30,40,50,60]:
				var path := "res://build/timber/%s-%s-%d.png" % [tag,"night" if night else "day",i]
				get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
