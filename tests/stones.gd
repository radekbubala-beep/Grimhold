extends "res://tests/smoke.gd"
## godot --headless --path . --fixed-fps 60 res://tests/stones.tscn


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 452
	var replay := RandomNumberGenerator.new()
	replay.seed = rng.seed
	var models := {}
	var rocks: Array[ResNode] = []
	for kind: String in ["rock", "iron", "crystal", "pebble"]:
		for i in 12:
			var n := ResNode.new()
			n.setup(i, kind, rng)
			n.position.x = rocks.size() * 5.0
			add_child(n)
			rocks.append(n)
			replay.randf()
			replay.randf_range(0.85, 1.2)
			var mesh: ArrayMesh = n._vis.get_child(0).mesh
			models[mesh] = n
	ok(rng.state == replay.state, "unchanged world RNG")
	ok(models.size() == 24, "six shared meshes per resource")
	await frames(3)
	var space := get_viewport().world_3d.direct_space_state
	for mesh: ArrayMesh in models:
		var n: ResNode = models[mesh]
		ok(mesh.get("_surfaces")[0].get("lods", []).is_empty(), "cracks, moss and minerals stay in the mesh at distance")
		var tris := mesh.surface_get_array_index_len(0) / 3
		ok(mesh.get_surface_count() == 1 and tris <= 600, "%s %d: one surface, %d triangles" % [n.kind, n.rid, tris])
	for n in rocks:
		if n.is_big():
			ok(_aim(n, space), "mining rays: %s %d" % [n.kind, n.rid])
		else:
			ok(n.collision_layer == Tuning.L_ITEM and _hit(n, space), "walk-through pickup")
		n.deplete(Vector3.ZERO)
	await frames(25)
	for n in rocks:
		ok(not n._vis.visible and not _hit(n, space), "depletion clears collision")
		n.regrow()
	await frames(55)
	for n in rocks:
		ok(n._vis.visible and n.hp == n.hits() and _hit(n, space), "regrowth restores collision and HP")
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)


func _hit(n: ResNode, space: PhysicsDirectSpaceState3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(n.position + Vector3.UP * 3, n.position, n.collision_layer)
	return space.intersect_ray(ray).get("collider") == n


func _aim(n: ResNode, space: PhysicsDirectSpaceState3D) -> bool:
	for i in 48:
		for y: float in [0.3, 0.53, 0.75]:
			var w := Vector2(TAU * i / 48, y)
			n.set_weak(w)
			var face := n._mark.global_position
			var out := (face - n.position).slide(Vector3.UP).normalized()
			var eye := face + out * 1.8
			eye.y = 1.65
			var ray := PhysicsRayQueryParameters3D.create(eye, face + (face - eye).normalized() * 0.3, Tuning.L_RES)
			var hit := space.intersect_ray(ray)
			if hit.get("collider") != n or not n.on_weak(hit.position):
				print("miss ", w, " ", face, " ", hit)
				return false
	return true
