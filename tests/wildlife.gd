extends "res://tests/smoke.gd"
## --headless --fixed-fps 60 res://tests/wildlife.tscn
## For co-op run twice without fixed FPS, appending -- host and -- client.
const Wildlife := Game.Wildlife
const PATCH := Vector3(0, 0, -9.4)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		for cls in ["warrior", "archer", "mage"]:
			Net.start_solo()
			await frames(5)
			Net.players[1].cls = cls
			Net._begin.rpc(452, Net.players, 0)
			await frames(12)
			var g := Game.inst
			g.me().inv.full_kit()
			g.structures.req_place.rpc_id(1, "heart", Vector3(4, 0, 4), 0.0)
			await frames(3)
			if cls == "warrior":
				await _solo(g)
				await _timber(g)
			else:
				await _ranged(g, cls)
			Net.leave_to_menu()
			await frames(4)
	elif args[0] == "host":
		await _host_run()
	else:
		await _client_run()
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)


func _solo(g: Game) -> void:
	ok(g.phase == Game.Phase.DAY, "first day")
	var herd := g.wildlife.herd
	var p := g.me()
	ok(herd.size() == 12 and herd.filter(func(a): return a.boar).size() == 6, "six pairs of deer and boars")
	ok(herd[0].boar and herd[0].position.length() < 36.0, "boars near the starting clearing")
	var surfaces := {}
	var valid := true
	for a in herd:
		var mesh: ArrayMesh = a.rig.get_child(0).mesh
		surfaces[mesh] = true
		valid = valid and a.position.length() > World.START_CLEAR and not g.world.nav.is_point_solid(g.world.cell(a.position))
		valid = valid and is_equal_approx(a.position.y, g.wildlife._ground.height_at(a.position))
		valid = valid and mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) < 2500
		var indices := mesh.surface_get_array_index_len(0)
		valid = valid and indices > 0 and indices < 7500
		valid = valid and mesh.get("_surfaces")[0].get("lods", []).is_empty()
	ok(valid and surfaces.size() == 2, "free ground, shared single surfaces and no detail cuts")
	var deer := herd[2]
	var start_pos := deer.position
	p.position = start_pos + Vector3.RIGHT * 6.0
	await frames(19)
	ok(deer.state == Wildlife.ALERT, "deer raises its head at a distance")
	await frames(62)
	ok(deer.state == Wildlife.FLEE and deer.position.distance_to(start_pos) > 0.3, "deer bolts")
	var a := herd[0]
	a.reset_at(PATCH, 0)
	p.position = Vector3(0, 0, -4.5)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	await frames(12)
	ok(a.state == Wildlife.ALERT, "boar pauses")
	p.act.req_melee.rpc_id(1, Vector3.FORWARD)
	ok(a.hp == 32.0, "out-of-reach swing rejected")
	Input.action_press("move_forward")
	await frames(40)
	Input.action_press("attack")
	await frames(18)
	Input.action_release("attack")
	Input.action_release("move_forward")
	await frames(22)
	ok(a.hp == 0.0 and a.collision_layer == 0, "solo warrior walks in and strikes with ordinary sword")
	g.wildlife.hit(a, p, 100)
	ok(p.inv.box.count("rawhide") == 2 and g.drops.all.is_empty(), "exactly one automatic pickup")
	ok(g.stats.kills == 0 and g.raid.all.is_empty(), "no raid credit")
	g.wildlife.dawn(1)
	ok(a.hp == 0.0, "no early respawn")
	g.wildlife.dawn(2)
	ok(a.life == 1 and a.hp > 0 and a.visible and a.position.distance_to(p.position) > 10, "safe dawn return")
	await frames(100)
	ok(a.visible and a.rig.position == Vector3.ZERO, "old fall cannot hide the new animal")
	var wall := StaticBody3D.new()
	wall.collision_layer = Tuning.L_BUILD
	wall.position = PATCH + Vector3(0, 1, 0.8)
	Grey.col_box(wall, Vector3(3, 2, 0.2), Vector3.ZERO)
	g.add_child(wall)
	a.reset_at(PATCH, 0)
	p.position = PATCH + Vector3.BACK * 1.65
	await frames(3)
	p.act.req_melee.rpc_id(1, Vector3.FORWARD)
	ok(a.hp == 32.0, "wall blocks a melee hit")
	wall.queue_free()


func _timber(g: Game) -> void:
	var p := g.me()
	for i in 4:
		var n := g.world.nodes[i]
		p.position = n.position + Vector3.RIGHT
		for j in n.hits() + 1:
			g.world.req_hit.rpc_id(1, n.rid, "axe")
		ok(not n.alive and p.inv.box.count("wood") == (i + 1) * 16, "ordinary wood once per tree")
		ok(p.inv.box.count("resin") == mini(2, i + 1) * 2 and p.inv.box.count("hardwood") == (4 if i >= 2 else 0),
			"species yield " + ResNode.ForestTree.NAMES[n.species])
	g.world.regrow_due(2)
	ok(g.world.nodes[2].alive and g.world.nodes[2].species == ResNode.ForestTree.OAK, "oak returns as oak")


func _ranged(g: Game, cls: String) -> void:
	var p := g.me()
	var deer := g.wildlife.herd[2]
	deer.reset_at(PATCH, 0.0)
	p.inv.box.add("stone", 1000)
	await frames(2)
	var kind := "arrow" if cls == "archer" else "fireball"
	p.act.req_shot.rpc_id(1, kind, p.eye(), (deer.center() - p.eye()).normalized(), 1.0)
	await frames(34)
	ok(deer.hp == 0.0 and g.drops.all.size() == 1, cls + " projectile leaves deer hide")
	p.position = PATCH
	await frames(19)
	ok(g.drops.all.size() == 1 and p.inv.box.count("rawhide") == 0, "full backpack keeps loot in world")
	p.inv.box.take("stone", 100)
	await frames(20)
	ok(g.drops.all.is_empty() and p.inv.box.count("rawhide") == 3, cls + " collects hide")


func _host_run() -> void:
	ok(Net.host() == OK, "listening")
	await until(func(): return Net.players.size() == 2, 15)
	await secs(0.5)
	Net._begin.rpc(452, Net.players, 0)
	await until(func(): return Game.inst and Game.inst.started, 15)
	var g := Game.inst
	var remote: Player
	for p: Player in g.players.values():
		if not p.local:
			remote = p
	var a := g.wildlife.herd[0]
	a.reset_at(PATCH, 0.0)
	g.structures.req_place.rpc_id(1, "heart", Vector3(4, 0, 4), 0.0)
	remote.inv.full_kit()
	await until(func(): return remote.inv.box.count("rawhide") == 2, 10)
	ok(a.hp == 0.0 and remote.inv.box.count("rawhide") == 2, "host awards only one hide stack to client")
	await until(func(): return remote.inv.box.count("resin") == 2, 8)
	ok(not g.world.nodes[0].alive and remote.inv.box.count("resin") == 2, "host fells conifer")
	g.wildlife.dawn(2)
	await secs(1.0)
	ok(a.life == 1 and a.hp > 0, "host respawn")


func _client_run() -> void:
	ok(Net.join("127.0.0.1") == OK, "joining")
	await until(func(): return Game.inst and Game.inst.started, 15)
	var g := Game.inst
	var p := g.me()
	var a := g.wildlife.herd[0]
	await until(func(): return a.position.distance_to(PATCH) < 0.1 and p.inv.main() == "sword_0", 5)
	ok(a.position.distance_to(PATCH) < 0.1, "client converges on host position")
	p.position = PATCH + Vector3.BACK * 1.1
	await until(func(): return a.state == Wildlife.ALERT, 3)
	ok(a.state == Wildlife.ALERT, "client sees boar react")
	await secs(0.25)
	for i in 2:
		p.act.req_melee.rpc_id(1, Vector3.FORWARD)
	await until(func(): return p.inv.box.count("rawhide") == 2, 4)
	ok(a.hp == 0.0 and p.inv.box.count("rawhide") == 2, "death and unique loot on client")
	var tree := g.world.nodes[0]
	p.position = tree.position + Vector3.RIGHT * 1.5
	await secs(0.6)
	for i in tree.hits():
		g.world.req_hit.rpc_id(1, tree.rid, "axe")
	await until(func(): return a.life == 1, 5)
	ok(not tree.alive and p.inv.box.count("resin") == 2, "client receives resin")
	ok(a.life == 1 and a.hp > 0 and a.visible, "client sees return")
	var stale := PackedFloat32Array()
	stale.resize(g.wildlife.herd.size() * 7)
	stale[6] = 1.0
	g.wildlife._snapshot(stale)
	ok(a.hp == 32.0 and a.net_pos.length() > World.START_CLEAR, "late packet from previous life ignored")
	await secs(0.3)
