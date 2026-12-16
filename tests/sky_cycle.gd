extends "res://tests/smoke.gd"
## Exercise the presentation clock separately from raids and player saves.

func _run() -> void:
	var sky := SkyCycle.new()
	add_child(sky)
	var vault := sky.env.sky.sky_material as ShaderMaterial
	sky.show_state(false, 0.0, "", 0.016)
	var dawn := sky.env.fog_light_color
	var morning := sky.sun.basis.z
	ok(sky.env.background_mode == Environment.BG_SKY and sky.sun.shadow_enabled, "sky and shadows")
	ok(sky.env.fog_depth_begin > Tuning.REACH, "distance fog leaves pickups clear")
	var continuous := true
	var aligned := true
	for i in 1001:
		var prev := sky.sun.basis.z
		var energy := sky.sun.light_energy
		sky.show_state(false, i / 1000.0, "", 0.016)
		continuous = continuous and prev.distance_to(sky.sun.basis.z) < 0.004 and absf(energy - sky.sun.light_energy) < 0.01
		aligned = aligned and sky.sun.basis.z.is_equal_approx(vault.get_shader_parameter("solar"))
		if i == 500:
			ok(sky.sun.basis.z.y > morning.y and sky.env.fog_depth_end > 100.0, "daylight opens the valley")
	ok(continuous and aligned, "smooth arc with the disc following the light")
	ok(morning.x > 0 and sky.sun.basis.z.x < 0, "compass sunrise east, sunset west")
	ok(sky.env.fog_light_color.r > dawn.r, "warm sunset opposite dawn")
	for event in ["", "mist", "blood", "unknown"]:
		var swap_energy := 0.0
		for i in 240:
			var prev := sky.sun.basis.z
			sky.show_state(true, 0.0, event, 1.0 / 60.0)
			if prev.distance_to(sky.sun.basis.z) > 0.1:
				swap_energy = sky.sun.light_energy
		ok(swap_energy < 0.05 and sky.sun.basis.z.is_equal_approx(vault.get_shader_parameter("lunar")), "moon takes over in dim light")
		match event:
			"mist":
				ok(sky.env.fog_depth_end < 50.0, "magic mist shortens visibility")
			"blood":
				ok(sky.sun.light_color.r > sky.sun.light_color.b, "blood moon")
			_:
				ok(sky.sun.light_color.b > sky.sun.light_color.r and sky.sun.light_energy > 0.0, "cool moonlight")
		for i in 240:
			sky.show_state(false, 0.0, "", 1.0 / 60.0)
		ok(sky.env.fog_light_color.is_equal_approx(dawn) and sky.sun.basis.z.is_equal_approx(morning), "return to dawn")
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)
