extends "res://tests/smoke.gd"
## Run headless with --fixed-fps 60. Hold attack and track each new weak point.


func _run() -> void:
	# Use a fixed map with clear lines of sight to the first two nodes of each kind.
	Net.start_solo()
	await frames(5)
	Net._begin(452, Net.players, 0)
	await frames(15)
	var g := Game.inst
	var stone_times := {}
	var p := g.me()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	for prefix in ["", "iron_"]:
		for tool in ["axe", "pick"]:
			p.inv.give(prefix + tool, 1)
		for kind in ["tree", "rock", "iron"]:
			var n: ResNode
			for candidate in g.world.nodes:
				if candidate.kind == kind and candidate.alive:
					n = candidate
					break
			p.global_position = n.position + Vector3(0, 0.1, 2.45)
			p.act.select(1 if kind == "tree" else 2)
			look_at_point(p, n.position + Vector3.UP * (1.2 if kind == "tree" else 0.55))
			await frames(60)
			p.stamina = 100
			var elapsed := 0.0
			var blows := 0
			var hp := n.hp
			Input.action_press("attack")
			while n.alive and elapsed < 22.0:
				await get_tree().process_frame
				elapsed += get_process_delta_time()
				if hp != n.hp:
					blows += 1
					hp = n.hp
				if n.alive and n.weak.is_finite():
					look_at_point(p, n._mark.global_position)
			Input.action_release("attack")
			var valid := not n.alive
			if prefix == "":
				stone_times[kind] = elapsed
				valid = valid and (elapsed >= 15 and elapsed <= 18 if kind == "iron" else elapsed >= 10 and elapsed <= 12)
			else:
				valid = valid and elapsed < stone_times[kind]
			ok(valid, "%s %s %.2f s, %d hits" % ["stone" if prefix == "" else "iron", kind, elapsed, blows])
	get_tree().quit(int(_fails > 0))
