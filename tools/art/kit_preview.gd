extends Node3D

# Capture production props at both ends of a continuous zoom.
const FRAMES := {
	"axe": [0.115, 1.12, 0.486, 0.46, 0.071],
	"pick": [0.1, 1.1, 0.488, 0.69, 0.0],
	"hammer": [0.1, 0.82, 0.36, 0.4, 0.0],
	"sword": [0.33, 1.06, 0.125, 0.37, 0.0],
	"shield": [0.0, 0.76, 0.02, 0.42, 0.0],
	"bow": [0.0, 1.43, 0.175, 0.57, 0.0],
	"staff": [-0.16, 2.26, 0.65, 0.56, 0.0]
}


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1050, 1200)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe9db")
	env.ambient_light_energy = 0.57
	cam.environment = env
	for dir: Vector3 in [Vector3(-3, 5, 4), Vector3(3, 2, -3), Vector3(2, -2, 2)]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.look_at(-dir)
		light.light_energy = 1.36 if dir.x < 0 else (1.7 if dir.z < 0 else 0.37)
		light.shadow_enabled = dir.x < 0
		light.directional_shadow_max_distance = 5.0
		light.light_color = Color("ffe3c3") if dir.x < 0 else Color("bed9ff")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/kit"))
	for key: String in FRAMES:
		var f: Array = FRAMES[key]
		for tier in (1 if key == "hammer" else 2):
			var prop := Node3D.new()
			vp.add_child(prop)
			ToolProps.build(prop, key, tier == 1)
			prop.rotation.y = -2.94 if key == "shield" else -1.32
			if key == "staff":
				prop.rotation.y = 0.35
			if key == "bow":
				prop.rotation.y = -1.09
			for i in 17:
				var u := smoothstep(0, 16, i)
				cam.size = lerpf(f[3], f[1], u)
				var target := Vector3(lerpf(f[4], 0.07 if key == "axe" else (-0.08 if key == "bow" else 0.0), u), lerpf(f[2], f[0], u), 0)
				cam.position = target + Vector3(0, 0.43, 3)
				cam.look_at(target)
				await RenderingServer.frame_post_draw
				if i in [0, 8, 16]:
					var path := "res://build/kit/%s_%d_%d.png" % [key, tier, i]
					vp.get_texture().get_image().save_png(path)
			# Shorten long shafts in the inventory thumbnails for small HUD slots.
			var tilt := 0.0 if key == "shield" else 0.69
			var extent := float(f[1])
			var centre := float(f[0])
			if key == "staff":
				extent = 1.15
				centre = 0.29
			if key == "bow":
				tilt = -0.65
			cam.position = Vector3(0, centre, 3)
			cam.rotation = Vector3(0, 0, tilt)
			cam.size = extent * (1.09 if key == "shield" else 0.96)
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img = img.get_region(img.get_used_rect())
			var factor := 192.0 / maxi(img.get_width(), img.get_height())
			img.resize(roundi(img.get_width()*factor), roundi(img.get_height()*factor), Image.INTERPOLATE_LANCZOS)
			img.fix_alpha_edges()
			img.generate_mipmaps()
			var prefix := "iron_" if key in ["axe", "pick"] else "green_"
			var icon := (prefix if tier == 1 else "") + key
			var tex := ImageTexture.create_from_image(img)
			var err := ResourceSaver.save(tex, "res://models/kit/icon_" + icon + ".res", ResourceSaver.FLAG_COMPRESS)
			assert(err == OK)
			img.save_png("res://build/kit/icon_" + icon + ".png")
			prop.free()
	get_tree().quit()
