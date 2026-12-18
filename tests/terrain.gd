extends "res://tests/smoke.gd"
## Headless: --fixed-fps 60 res://tests/terrain.tscn
## Screenshots and timing: --disable-vsync --resolution 1600x900 res://tests/terrain.tscn -- <folder>

const VIEWS := [
	[Vector3(0, 1.65, 0), Vector3(0, 1.65, -100)],
	[Vector3(-285, 6, 285), Vector3(275, 4, -275)],
	[Vector3(4, 12, 12), Vector3(0, 0, -4)],
	[Vector3(2, 1.65, 3), Vector3(-1, -0.5, -4)],
	[Vector3(23, 5, 23), Vector3(18, 0, 14)],
]


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		await _shots(OS.get_cmdline_user_args()[0])
		get_tree().quit()
		return
	_check_regions()
	Net.start_sandbox(452)
	await frames(14)
	var game := Game.inst
	var world := game.world
	ok(game.me().cam.far > Tuning.MAP_HALF * 2.83 + 20.0, "camera reaches the opposite cliffs")
	var ground := world.get_node("Ground")
	var map_bodies := world.get_children().filter(func(child: Node) -> bool: return child is StaticBody3D and not child is ResNode)
	ok(map_bodies.size() == 4, "only the four invisible map barriers remain; no rectangular ruin blocks")
	var space := world.get_world_3d().direct_space_state
	var misses := 0
	var high := 0
	var counts := {}
	for n in world.nodes:
		counts[n.kind] = counts.get(n.kind, 0) + 1
		var hit := _ray(space, n.position)
		if not hit or absf(hit.position.y - n.position.y) > 0.001:
			misses += 1
		if n.position.y > 0.05:
			high += 1
	var expected := World.COUNTS.duplicate()
	expected.merge(World.LITTER)
	ok(counts == expected, "resource counts " + str(counts))
	ok(misses == 0 and high > 0, "resource height mismatches %d, raised %d" % [misses, high])
	var cover := ground.get_node("Understory")
	var pickups := {}
	for n in world.nodes:
		if not n.is_big():
			var cell := Vector2i(floori(n.position.x), floori(n.position.z))
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var key := cell + Vector2i(dx, dz)
					if not pickups.has(key):
						pickups[key] = []
					pickups[key].append(n)
	for c in world.clearings:
		ok(world.nodes.all(func(n: ResNode) -> bool: return Vector2(n.position.x, n.position.z).distance_to(c) >= 11.0)
			and ground.height_at(Vector3(c.x, 0, c.y)) == 0.0, "open level clearing " + str(c))
	ok(world.nodes.all(func(n: ResNode) -> bool:
		return n.position.length() >= {"iron": World.IRON_MIN, "crystal": World.CRYSTAL_MIN}.get(n.kind, 0.0)), "ore distances")
	var crowded := 0
	# The headless renderer returns identity for MultiMesh transforms.
	var sample := preload("res://scripts/world/understory.gd").new()
	sample._scatter(ground, 452, world.nodes)
	var root: Vector3 = sample._groups[sample.FERN][0].origin
	for group: Array in sample._groups.values():
		for xf: Transform3D in group:
			var p := xf.origin
			p.y = 0
			if p.length() < World.START_CLEAR:
				crowded += 1
			for pickup: ResNode in pickups.get(Vector2i(floori(p.x), floori(p.z)), []):
				if p.distance_squared_to(pickup.position * Vector3(1, 0, 1)) < 0.88 ** 2:
					crowded += 1
	ok(cover.get_child_count() > 8 and sample._groups.size() == 8 and crowded == 0, "sector batches clear of spawn and hand pickups " + str(crowded))
	sample.free()
	var contacts := 0
	var branch: ResNode
	var textures := {}
	for n in world.nodes:
		if n.kind != "branch":
			continue
		branch = n
		var contact := n._vis.get_child(0).get_node("GroundContact") as Decal
		if contact and not contact.distance_fade_enabled and contact.cull_mask == 1 << 19:
			contacts += 1
			textures[contact.texture_albedo] = true
	ok(contacts == World.LITTER.branch and textures.size() == 6, "all branches share six persistent ground contact textures")
	var contact := branch._vis.get_child(0).get_node("GroundContact") as Decal
	branch.deplete(Vector3.ZERO)
	await frames(25)
	ok(not contact.is_visible_in_tree(), "gathered branch leaves no contact imprint")
	branch.regrow()
	await frames(55)
	ok(contact.is_visible_in_tree(), "regrown branch restores contact imprint")
	var errors := 0
	for z in range(1 - Tuning.MAP_HALF, Tuning.MAP_HALF, 4):
		for x in range(1 - Tuning.MAP_HALF, Tuning.MAP_HALF, 4):
			var p := Vector3(x + 0.25, 0, z + 0.39)
			var hit := _ray(space, p)
			if not hit:
				errors += 1
			elif ground.is_ancestor_of(hit.collider):
				var y: float = ground.height_at(p)
				if absf(hit.position.y - y) > 0.001 or y < 0 or y >= 0.25 or hit.normal.y < 0.96:
					errors += 1
				if maxf(absf(p.x), absf(p.z)) < 18 and y != 0:
					errors += 1
	ok(errors == 0, "terrain sampling errors across full map: " + str(errors))
	game.structures.place("heart", Vector3(0,0,-6), 0)
	await frames(3)
	var player := game.me()
	player.position = Vector3(0, 0.15, -16)
	player.yaw = 0
	player.velocity = Vector3.ZERO
	await frames(20)
	Input.action_press("move_forward")
	var airborne := 0
	var peak := 0.0
	for i in 170:
		await frames(1)
		if not player.is_on_floor():
			airborne += 1
		peak = maxf(peak, player.position.y)
	Input.action_release("move_forward")
	ok(airborne == 0 and peak > 0.05 and player.position.z < -27, "walk over seam and hill %s peak %.3f airborne %d" % [player.position, peak, airborne])
	var site := Vector3(0, 0, -24)
	site.y = ground.height_at(site)
	var xf := Transform3D(Basis.IDENTITY, site)
	var result := game.structures.check("floor", xf)
	ok(result.ok and result.support == 1.0 and site.y > 0.0, "supported floor %s %s" % [site, result])
	var floor_id := game.structures.place("floor", site, 0.0)
	var wall_id := game.structures.place("wall", site + Vector3.RIGHT * 1.25, PI / 2)
	var edge := site + Vector3.RIGHT * 1.25
	await frames(3)
	ok(ground._fill.mesh != null and _wear(ground, edge) > 64, "bank and overlapping footprints")
	var along := _wear(ground, edge + Vector3.BACK)
	game.structures.remove(floor_id)
	await frames(24)
	ok(ground._fill.mesh == null and _wear(ground, site) == 0, "raised floor removed")
	ok(_wear(ground, edge + Vector3.BACK) == 64 and along > 64, "rotated wall still grounded")
	game.structures.remove(wall_id)
	await frames(24)
	ok(_wear(ground, edge) == 0, "soil recovers after demolition")
	var roof_id := game.structures.place("flat_roof", site + Vector3.UP * Parts.STOREY, 0.0)
	ok(_wear(ground, site) == 0, "upper storey does not wear the soil")
	game.structures.remove(roof_id)
	var fern := cover.find_child("Fern*", false, false) as MultiMeshInstance3D
	var bench := game.structures.place("workbench", root, PI / 4)
	await frames(3)
	var mask: ImageTexture = fern.material_override.get_shader_parameter("wear")
	ok(mask == ground._texture and _wear(ground, root) == 64, "rotated workbench masks the fern")
	game.structures.remove(bench)
	await frames(24)
	ok(_wear(ground, root) == 0, "demolishing the workbench uncovers the fern")
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)


func _wear(ground: Node, p: Vector3) -> int:
	var pixel: Vector2i = Vector2i((Vector2(p.x, p.z) * ground.DENSITY).floor()) + Vector2i.ONE * ground.EXTENT
	return roundi(ground._wear.get_pixelv(pixel).r)


func _ray(space: PhysicsDirectSpaceState3D, p: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, Tuning.L_WORLD))


func _shots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var sky := SkyCycle.new()
	add_child(sky)
	sky.show_state(false, 0.45, "", 2.0)
	var world := World.new()
	add_child(world)
	var start := Time.get_ticks_msec()
	world.generate(452)
	print("generation ms ", Time.get_ticks_msec() - start)
	var total := 0
	for batch in world.get_node("Ground/Understory").get_children():
		total += batch.multimesh.instance_count
	print("resources ", world.nodes.size(), " understory ", total)
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 65
	camera.far = Tuning.VIEW_FAR
	var file := FileAccess.open(folder.path_join("resources.txt"), FileAccess.WRITE)
	for n in world.nodes:
		file.store_line(str(n.kind, " ", n.position.x, " ", n.position.z))
	for i in VIEWS.size():
		camera.look_at_from_position(VIEWS[i][0], VIEWS[i][1])
		for j in 35:
			await RenderingServer.frame_post_draw
		var times := []
		for j in 100:
			var tick := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			times.append(Time.get_ticks_usec() - tick)
		times.sort()
		print("view ", i, " median ms ", times[50] / 1000.0, " p95 ", times[95] / 1000.0,
			" primitives ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			" draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		get_viewport().get_texture().get_image().save_png(folder.path_join("%d.png" % i))

	# Smooth pullback through the forest into a distant part of the valley.
	sky.add_grove_mist(world.groves)
	sky.show_state(false, 0.0, "", 2.0)
	camera.look_at_from_position(VIEWS[0][0], VIEWS[0][1])
	for i in 35:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("dawn.png"))
	sky.show_state(false, 0.45, "", 2.0)
	var grove := world.groves[80]
	var focus := Vector3(grove.x, 1.6, grove.y)
	var retreat := Vector3(-grove.x, 34.0, -grove.y).normalized()
	var travel := []
	for i in 360:
		var tick := Time.get_ticks_usec()
		var t := i / 359.0
		camera.look_at_from_position(focus + retreat * (3.0 + 170.0 * t), focus)
		await RenderingServer.frame_post_draw
		travel.append(Time.get_ticks_usec() - tick)
		if i in [0, 60, 180, 359]:
			get_viewport().get_texture().get_image().save_png(folder.path_join("zoom%d.png" % i))
	travel.sort()
	print("travel median ms ", travel[180] / 1000.0, " p95 ms ", travel[342] / 1000.0)


func _check_regions() -> void:
	for seed_value in [452, 0, 1, 773, 19823, 2147483647]:
		var w := World.new()
		var h := Tuning.MAP_HALF
		w.nav.region = Rect2i(-h, -h, h * 2, h * 2)
		w.nav.update()
		w._append_ring(seed_value, 0)
		var core := w.nodes.duplicate()
		var branch := w._where("branch")
		var pebble := w._where("pebble")
		ok(branch.size() >= 4 * 14 and pebble.size() >= 4 * 12, "four tool sets in core %d" % seed_value)
		core[0].alive = false
		for ring in range(1, Tuning.REGIONS):
			w._append_ring(seed_value, ring)
		ok(w.nodes.slice(0, core.size()) == core and not w.nodes[0].alive, "immutable core IDs and depletion")
		var expected := World.COUNTS.duplicate()
		expected.merge(World.LITTER)
		var counts := {}
		for n in w.nodes:
			counts[n.kind] = counts.get(n.kind, 0) + 1
		ok(counts == expected and w.groves.size() == World.GROVES and w.outcrops.size() == World.OUTCROPS,
			"complete populations %d %s" % [seed_value, counts])
		w.free()
	var legacy := World.new()
	legacy.legacy_core = true
	legacy.nav.region = Rect2i(-80, -80, 160, 160)
	legacy.nav.update()
	legacy._append_ring(452, 0)
	var layout := ""
	for n in legacy.nodes:
		layout += str(n.kind, " ", n.position.x, " ", n.position.z, "\n")
	# Captured before expansion using the resource export in _shots.
	ok(layout.sha256_text() == "e599feda8d1c4731ccf5d4f52b98cb4edcd2efdf35fd63e0fa08e9b9297239d2", "legacy layout and IDs")
	legacy.free()
