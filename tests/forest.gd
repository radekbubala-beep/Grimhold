extends "res://tests/smoke.gd"
## godot --headless --path . --fixed-fps 60 res://tests/forest.tscn


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 452
	var replay := RandomNumberGenerator.new()
	replay.seed = rng.seed
	var models := {}
	for i in World.COUNTS.tree:
		var tree := ResNode.new()
		tree.setup(i, "tree", rng)
		tree.position.x = 4.0 * i
		add_child(tree)
		replay.randf()
		replay.randf_range(0.85, 1.2)
		replay.randf_range(4.5, 7.0)
		var mi := tree._vis.get_child(0) as MeshInstance3D
		models[mi.mesh] = tree
	ok(rng.state == replay.state, "tree art leaves the world RNG in sync")
	ok(models.size() == 8, "trees share eight meshes")
	await frames(2)
	var space := get_viewport().world_3d.direct_space_state
	for mesh: ArrayMesh in models:
		var tree: ResNode = models[mesh]
		ok(mesh.get("_surfaces")[0].get("lods", []).is_empty(), "bark and foliage stay in the mesh at distance")
		ok(mesh.get_surface_count() == 1 and mesh.surface_get_array_index_len(0) <= 2500 * 3,
				"single surface and triangle budget for tree %d" % tree.rid)
		var near := tree._vis.get_child(0) as MeshInstance3D
		var far := tree._vis.get_child(1) as MeshInstance3D
		ok(far.visibility_range_begin + far.visibility_range_begin_margin <= near.visibility_range_end - near.visibility_range_end_margin
			and far.visibility_range_end == 0.0 and far.scale == near.scale
			and far.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and far.mesh.surface_get_array_index_len(0) * 3 < mesh.surface_get_array_index_len(0),
			"lightweight overlapping horizon for tree %d" % tree.rid)
		ok(_marks(tree, space), "mark sits on bark and accepts a physics hit for tree %d" % tree.rid)
		tree.deplete(tree.position + Vector3.RIGHT)
	await frames(64)
	for tree: ResNode in models.values():
		ok(not tree._mark.visible and tree._vis.global_basis.y.x < -0.9 and not _hit(space, tree),
				"falls away from the cutter and clears collision")
	await frames(55)
	for tree: ResNode in models.values():
		ok(not tree._vis.visible, "felled tree disappears")
		tree.regrow()
	await frames(55)
	for mesh: ArrayMesh in models:
		var tree: ResNode = models[mesh]
		ok(tree._vis.visible and tree._vis.basis.is_equal_approx(Basis.IDENTITY) and _hit(space, tree)
				and tree._vis.get_child(0).mesh == mesh and tree.hp == tree.hits(), "same tree regrows upright")
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)


func _hit(space: PhysicsDirectSpaceState3D, tree: ResNode) -> bool:
	var p := tree.position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.RIGHT, p, Tuning.L_RES)
	return space.intersect_ray(ray).get("collider") == tree


func _marks(tree: ResNode, space: PhysicsDirectSpaceState3D) -> bool:
	var mi := tree._vis.get_child(0) as MeshInstance3D
	var faces := mi.mesh.get_faces()
	for i in 24:
		var a := i * TAU / 24.0 + 0.01
		var d := Vector3(cos(a), 0, sin(a))
		var center: Vector3 = Vector3.UP * [0.8, 1.3, 1.8][i % 3]
		tree.set_weak(Vector2(a, center.y))
		var ray := PhysicsRayQueryParameters3D.create(tree.to_global(center + d), tree.to_global(center), Tuning.L_RES)
		var hit := space.intersect_ray(ray)
		if hit.get("collider") != tree or not tree.on_weak(hit.position) or tree.on_weak(tree.to_global(center - d)):
			return false
		var surface := 0.0
		for j in range(0, faces.size(), 3):
			var point: Variant = Geometry3D.segment_intersects_triangle(center + d, center,
					faces[j] * mi.scale, faces[j + 1] * mi.scale, faces[j + 2] * mi.scale)
			if point != null:
				surface = maxf(surface, center.distance_to(point))
		var gap := center.distance_to(tree._mark.position) - surface
		if gap < 0.0 or gap > 0.02 or absf(surface - 0.4) > 0.05:
			return false
	return true
