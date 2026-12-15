extends "res://tests/smoke.gd"
## godot --headless --path . --fixed-fps 60 res://tests/forage.tscn


func _run() -> void:
	var g := await start("warrior", false)
	var p := g.me()
	var space := get_viewport().world_3d.direct_space_state
	for kind: String in ["branch", "herb", "bush"]:
		var models := {}
		var total := 0
		for n in g.world.nodes:
			if n.kind != kind:
				continue
			total += 1
			var mi := n._vis.get_child(0) as MeshInstance3D
			models[mi.mesh] = n
			ok(n.collision_layer == Tuning.L_ITEM and _hit(space, n) and mi.mesh.get_surface_count() == 1,
					"%s %d: walk-through pickup and single surface" % [kind, n.rid])
		ok(total == World.LITTER.get(kind, World.COUNTS.get(kind)) and models.size() == 6, kind + " population and variants")
		var sample: ResNode = models.values()[0]
		var item: String = ResNode.KINDS[kind].item
		var amount := p.inv.box.count(item)
		p.global_position = sample.position + Vector3(0, 0.1, 1)
		sample.interact(p)
		await frames(24)
		ok(not sample.alive and not sample._vis.visible and not _hit(space, sample), kind + " disappears")
		ok(p.inv.box.count(item) == amount + int(ResNode.KINDS[kind].n), kind + " inventory reward")
		sample.regrow()
		await frames(55)
		ok(sample.alive and sample._vis.visible and _hit(space, sample), kind + " regrowth")
	Net.leave_to_menu()
	await frames(5)
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)


func _hit(space: PhysicsDirectSpaceState3D, n: ResNode) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(n.position + Vector3.UP, n.position, Tuning.L_ITEM)
	return space.intersect_ray(ray).get("collider") == n
