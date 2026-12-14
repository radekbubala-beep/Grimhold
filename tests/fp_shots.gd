extends "res://tests/tour.gd"
## First-person screenshots: every class with each thing it holds, looking ahead and down, and pressed against another
## character (the weapon must not go into it). Needs a window:
##   godot --path . --resolution 1280x720 res://tests/fp_shots.tscn -- <output folder> [class ...]
## Files: <class>_<tool>_<view>.png, views ahead, down, close (another warrior right in front), swing (mid-swing).

const TOOLS := ["weapon", "axe", "pick", "hammer", "fists"]


func _tour() -> void:
	var args := OS.get_cmdline_user_args()
	var classes: Array = args.slice(1) if args.size() > 1 else Classes.ORDER
	for cls: String in classes:
		var g := await begin(cls)
		g.hud.visible = false
		var p := g.me()
		await frames(5)
		var other := ClassBody.make("warrior")
		g.add_child(other)
		other.set_armed(true)
		other.visible = false
		for t: String in TOOLS:
			p.view.show_tool(t)
			for v: Array in [["ahead", 0.0], ["down", -0.6], ["close", 0.0], ["swing", 0.0]]:
				other.visible = v[0] == "close"
				p.pitch = v[1]
				if other.visible:
					# Face to face, as near as the bodies let them stand (the capsules touch).
					other.global_position = p.global_position - p.head.global_basis.z.slide(Vector3.UP).normalized() * 0.55
					other.look_at(p.global_position, Vector3.UP, true)
				await secs(0.4)
				if v[0] == "swing":  # Half way through the swing, the hand furthest out.
					p.view.swing()
					await secs(0.19)
				await shot("%s_%s_%s" % [cls, t, v[0]])
		other.queue_free()
		Net.leave_to_menu()
		await secs(0.5)
	get_tree().quit()
