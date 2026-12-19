extends Node3D
## Standalone art review. Use the same valley and daylight as the game.
## Drag to orbit, scroll to zoom, press Home to reset or Escape to close.

const START := Vector3(-6, 0, -6)
const BASE_DISTANCE := 4.12
var camera := Camera3D.new()
var distance := BASE_DISTANCE
var yaw := 0.0
var elevation := 0.05


func _ready() -> void:
	Sfx.set_process(false)
	var sky := SkyCycle.new()
	var world := World.new()
	add_child(sky)
	add_child(world)
	world.generate(42)
	sky.add_grove_mist(world.groves)
	sky.show_state(false, 0.25, "", 8)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var error := doc.append_from_file("res://art/base_man/Grimhold.glb", state)
	if error != OK:
		push_error(error_string(error))
		get_tree().quit(1)
		return
	var model := doc.generate_scene(state) as Node3D
	add_child(model)
	model.position = START
	model.rotation.y = 0.4
	# Runtime GLB loading can return the top level only, even for a mipmapped sampler.
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(index) as StandardMaterial3D
			if not material or not material.albedo_texture:
				continue
			var img := material.albedo_texture.get_image()
			if not img.has_mipmaps():
				img.convert(Image.FORMAT_RGBA8)
				img.generate_mipmaps()
				material.albedo_texture = ImageTexture.create_from_image(img)
	add_child(camera)
	camera.current = true
	camera.fov = 31
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_update_camera()
	if "--captures" in OS.get_cmdline_user_args():
		await _captures()


func _update_camera() -> void:
	var t := smoothstep(1.2, 3.9, distance)
	var focus := START + Vector3.UP * lerpf(1.663, 0.91, t)
	var offset := Vector3.BACK.rotated(Vector3.RIGHT, -elevation).rotated(Vector3.UP, yaw)
	camera.position = focus + offset * distance
	camera.look_at(focus)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.006
		elevation = clampf(elevation + event.relative.y * 0.004, -0.10, 0.78)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.90, 0.68)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance / 0.90, 6.35)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			get_tree().quit()
		elif event.keycode == KEY_HOME:
			distance = BASE_DISTANCE
			yaw = 0.0
			elevation = 0.05
	_update_camera()


func _captures() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/base_man")
	for i in 61:
		distance = lerpf(0.84, 6.35, smoothstep(0, 60, i))
		_update_camera()
		if i == 0:
			for j in 10:
				await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if i in [0, 9, 17, 26, 34, 45, 60]:
			var path := "res://build/base_man/zoom-%d.png" % i
			var err := get_viewport().get_texture().get_image().save_png(path)
			if err != OK:
				push_error(error_string(err))
				get_tree().quit(1)
				return
			print(path)
	get_tree().quit()
