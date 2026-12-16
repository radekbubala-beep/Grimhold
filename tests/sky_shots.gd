extends Node
## Deterministic valley and camera marks. Pass an output folder and optionally "bench".

const PHASES := {"dawn": 0.03, "day": 0.48, "dusk": 0.93, "night": -1.0}
const VIEWS := {
	"glade": [Vector3(2, 1.65, 4), Vector3(5, 4, 21)],
	"west": [Vector3(11, 1.65, 17), Vector3(-3, 6, 20)],
	"east": [Vector3(5, 1.7, -7), Vector3(17, 5, -4)],
	"canopy": [Vector3(17, 1.65, -17), Vector3(14, 3.7, -7)],
	"grove": [Vector3(10, 1.7, -22), Vector3(13, 4, -12)],
}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		push_error("Run sky_shots with a graphics device")
		get_tree().quit(1)
		return
	var folder := args[0] if not args.is_empty() else "res://build/sky_shots"
	var bench := args.has("bench")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var sky := SkyCycle.new()
	add_child(sky)
	var world := World.new()
	add_child(world)
	world.generate(452)
	sky.add_grove_mist(world.groves)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 63
	var rid := get_viewport().get_viewport_rid()
	if bench:
		RenderingServer.viewport_set_measure_render_time(rid, true)
	print("Viewport ", get_viewport().size)
	for view: String in VIEWS:
		if bench and view not in ["glade", "grove"]:
			continue
		cam.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
		var times_of_day := {"afternoon": 0.82} if view == "canopy" else PHASES
		for phase: String in times_of_day:
			sky.show_state(phase == "night", times_of_day[phase], "", 4.0)
			for i in (28 if bench else 16):
				await RenderingServer.frame_post_draw
			if bench:
				var times := PackedInt64Array()
				var gpu := PackedFloat32Array()
				for i in 64:
					var tick := Time.get_ticks_usec()
					sky.show_state(phase == "night", times_of_day[phase], "", 1.0 / 60.0)
					await RenderingServer.frame_post_draw
					times.append(Time.get_ticks_usec() - tick)
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				times.sort()
				gpu.sort()
				var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				print("%s %s median %.2f ms p95 %.2f ms GPU %.2f ms draws %d" % [
					view, phase, times[32] / 1000.0, times[60] / 1000.0, gpu[32], draws])
			else:
				var path := folder.path_join(view + "-" + phase + ".png")
				if get_viewport().get_texture().get_image().save_png(path) != OK:
					get_tree().quit(1)
					return
	get_tree().quit()
