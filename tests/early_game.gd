extends "res://tests/smoke.gd"
## Run at --fixed-fps 60 in an isolated user directory. The route is an estimate,
## based on measured weak-point times. Host state tests use live game systems.

func _fresh_game(cls: String) -> Game:
	Net.start_solo()
	await frames(5)
	Net.players[1].cls = cls
	Net.players[1].perks = []
	Net.players[1].tree = []
	Net.start_match()
	await frames(12)
	return Game.inst


func _run() -> void:
	Settings.profile = Settings.empty_profile()
	seed(452)
	var g := await _fresh_game("warrior")
	ok(g.tempo().day == 900 and g.tempo().night == 300, "900/300")
	var p := g.me()
	var st := g.structures
	st.place("heart", Vector3(0,0,-5), 0)
	p.position = Vector3.ZERO
	p.inv.give("wood", 100)
	p.inv.give("hammer", 1)
	p.inv.give("iron", 2)
	p.inv.give("rawhide", 1)
	p.inv.give("fiber", 2)
	await frames(5)
	for i in 30:
		st.req_place("wall", Vector3(3,0,2.5*(i%2)),0)
	ok(st.all.size() == 2 and p.inv.box.count("wood") == 76, "30 clicks, one wall and immediate payment")
	var wall: Structure = st.all.values().back()
	ok(wall.blocks() and wall.collision_layer == Tuning.L_BUILD, "wall blocks during assembly")
	await frames(65)
	st.req_place("wall", Vector3(3,0,2.5),0)
	ok(st.all.size() == 2 and st.build_lock.has(p.pid), "cannot spam during recovery")
	await frames(6)
	st.req_place("wall", Vector3(3,0,2.5),0)
	ok(st.all.size() == 3 and p.inv.box.count("wood") == 52, "next placement after 1.15 s")
	var a := st.place("kiln", Vector3(-2,0,0), 0)
	var b := st.place("kiln", Vector3(-2,0,2), 0)
	var loom := st.place("loom", Vector3(0,0,3), 0)
	p.inv.req_craft("iron_bar", a)
	ok(not st.production.has(a), "iron needs fuel")
	for sid in [a,a,b]:
		p.inv.req_craft("charcoal",sid)
	p.inv.req_craft("cloth",loom)
	p.inv.req_craft("leather",loom)
	var fire := st.all[a].get_node("WorkSound") as AudioStreamPlayer3D
	var bench := st.all[loom].get_node("WorkSound") as AudioStreamPlayer3D
	ok(fire.playing and fire.stream.resource_path.ends_with("kiln_coals.mp3"), "charcoal loop")
	ok(bench.playing and bench.stream.resource_path.ends_with("loom_cloth.mp3"), "weaving loop")
	g.start_night()
	p.position = Vector3(10,0,0)
	await frames(602)
	ok(st.all.size() == 6 and not st.build_lock.has(p.pid) and p.inv.box.count("wood") == 46, "wall built before dusk survives the transition")
	ok(st.production[a].ready.charcoal == 1 and st.production[b].ready.charcoal == 1, "two kilns in parallel, night, owner absent")
	p.inv.req_collect(a)
	ok(p.inv.box.count("charcoal") == 0, "no remote collection")
	p.position = Vector3.ZERO
	p.inv.req_collect(a)
	p.inv.req_collect(a)
	ok(p.inv.box.count("charcoal") == 1, "collect once while next batch runs")
	p.inv.req_craft("iron_bar",a)
	ok(p.inv.box.count("charcoal") == 0 and p.inv.box.count("iron") == 0, "ore and charcoal debited")
	st.advance_production(10)
	ok(st.production[a].ready.charcoal == 1 and not st.production[a].ready.has("iron_bar") and st.production[loom].ready.cloth == 1, "FIFO and cloth after 20 s")
	ok(fire.stream.resource_path.ends_with("kiln_iron.mp3") and bench.stream.resource_path.ends_with("loom_hide.mp3"), "switch sound with job")
	st.advance_production(18)
	ok(st.production[a].ready.iron_bar == 1 and not st.production[loom].ready.has("leather"), "bar 18 s")
	st.advance_production(7)
	ok(not fire.playing and not bench.playing, "silent when ready")
	ok(st.production[loom].ready.leather == 1, "leather 25 s")
	for i in 20:
		p.inv.req_craft("charcoal",b)
	ok(st.production[b].jobs.size() == 16 and p.inv.box.count("wood") == 14, "queue full, no excess debit")
	st.remove(b)
	var recovered := {}
	for drop in g.drops.all.values():
		recovered[drop.item] = drop.n
	ok(not st.production.has(b) and recovered.get("wood") == 32 and recovered.get("charcoal") == 1, "collapse releases ready and reserved goods")
	g.raid.kill_all()
	g.end_night()
	ok(g.phase == Game.Phase.NIGHT, "cannot end raid early")
	await frames(3)
	ok(g.phase == Game.Phase.NIGHT and g.raid.all.size() >= 1, "immediate reinforcements")
	g.clock = 0.02
	await frames(210)
	ok(g.phase == Game.Phase.DAY and g.raid.all.is_empty(), "raid cleared at dawn")
	ok(st.production[a].ready.iron_bar == 1, "unclaimed products persist at dawn")
	g.pick_reward(0)
	g.hud._reward.hide()
	var chest := st.place("chest", Vector3(-3,0,-2), 0)
	st.boxes[chest].add("wood", 17)
	st.boxes[chest].slots[1] = {"id":"dawn_shard","n":4} # Legacy save
	p.position = Vector3.ZERO
	p.inv.req_craft("charcoal",a)
	st.advance_production(3.0)
	var time := g.clock
	ok(Game.RunSave.suspend(g), "suspend solo with a partial batch")
	await frames(8)
	ok(Game.RunSave.available() and Game.RunSave.resume_day(), "load from disk")
	await frames(15)
	g = Game.inst
	st = g.structures
	p = g.me()
	ok(not Game.RunSave.available() and g.night == 1 and absf(time-g.clock)<1, "one-shot resume with same clock")
	ok(st.boxes[chest].slots[1] == null, "obsolete currency removed from legacy chest")
	ok(st.boxes[chest].count("wood") == 17 and p.inv.has_tool("hammer"), "chest and inventory restored")
	ok(st.production[a].ready.iron_bar == 1 and absf(st.production[a].left-7.0)<1, "station id, ready output and progress restored")
	ok(st.all[a].get_node("WorkSound").playing, "working kiln audible after resume")
	st.advance_production(7.0)
	p.inv.req_collect(a)
	ok(p.inv.box.count("iron_bar") == 1 and p.inv.box.count("charcoal") == 2, "one delivery after resume")
	await _assembly(g)
	for map_seed in [452, 231, 719]:
		Net.start_solo()
		await frames(5)
		Net._begin(map_seed, Net.players, 0)
		await frames(12)
		for cls in Classes.ORDER:
			_budget(cls, map_seed)
	var saved := Settings._load_profile(Settings.PROFILE_PATH)
	ok(saved.best == 1 and saved.runs.front().nights == 1 and saved.currency == Tuning.currency_for(1), "profile history and one payout after reload")
	for recipe: Dictionary in Recipes.LIST:
		if Items.rarity_of(recipe.id) == 1:
			ok(not recipe.cost.has("dawn_shard") and not recipe.cost.is_empty(), "green cost " + recipe.id)
	for cls in Classes.ORDER:
		await _progression(cls)
	print("RESULT %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(int(_fails > 0))


func _progression(cls: String) -> void:
	var ids := [Items.weapon_line(cls) + "_1"]
	if cls == "warrior":
		ids.append("shield_1")
	for slot in Items.ARMOR_SLOTS:
		ids.append(Items.armor_id(cls,slot,1))
	Settings.profile = Settings.empty_profile()
	var game := await _fresh_game(cls)
	var inv := game.me().inv
	game.structures.place("heart", Vector3(0,0,-5), 0)
	for station in ["forge","workbench","alchemy"]:
		game.structures.place(station, Vector3(2,0,-3), 0)
	for reward in Rewards.roll(cls, 1):
		ok(Items.rarity_of(reward.id) == 0, "supply reward")
	for id in ids:
		var recipe := Recipes.find(id)
		for mat in recipe.cost:
			inv.give(mat, recipe.cost[mat])
		var sid := _station_for(id)
		inv.req_craft(id, sid)
		game.structures.advance_production(20.0)
		inv.req_collect(sid)
		ok(game.night == 0 and inv.gear.values().has(id), cls + " crafts from materials alone " + id)


func _sum(dst: Dictionary, cost: Dictionary, times := 1) -> void:
	for id in cost:
		dst[id] = dst.get(id, 0) + cost[id] * times


func _budget(cls: String, map_seed: int) -> void:
	# Hand tools from litter before placing the artifact. Start the day with
	# a loom and cloth order. Gather the remaining materials while it runs.
	var speed: float = Classes.DB[cls].speed
	var nodes := Game.inst.world.nodes.duplicate()
	var first := {"tree":2, "bush":10}
	var start := _route(nodes, first, speed) + 3.0
	var cost := {}
	var build := 0.0 # Recovery overlaps aiming at the next piece.
	var parts := {"wall":11, "spikes":2, "workbench":1, "alchemy":1, "loom":1}
	if cls == "warrior":
		parts.forge = 1
	for part in parts:
		_sum(cost,Parts.DB[part].cost,parts[part])
		build += parts[part]*maxf(3.0, Parts.build_seconds(part))
	var jobs := {Items.weapon_line(cls)+"_0":1,"potion_hp":2}
	match cls:
		"warrior": jobs.shield_0 = 1
		"mage": jobs.potion_mana = 4
		"archer": jobs.arrow = ceili(140.0 / Recipes.find("arrow").n)
	for slot in Items.ARMOR_SLOTS:
		jobs[Items.armor_id(cls,slot,0)] = 1
	var station_times := {}
	for id in jobs:
		var recipe := Recipes.find(id)
		_sum(cost,recipe.cost,jobs[id])
		station_times[recipe.station] = station_times.get(recipe.station,0.0) + jobs[id]*Recipes.seconds(id)
	_sum(cost,Recipes.find("cloth").cost,cost.cloth)
	var pending := {"tree":ceili(float(cost.wood)/ResNode.KINDS.tree.n)-2,"rock":ceili(float(cost.stone)/ResNode.KINDS.rock.n),"bush":ceili(float(cost.fiber)/ResNode.KINDS.bush.n)-10,"herb":cost.herb}
	var gathering := _route(nodes,pending,speed)
	var wall_time := 11*maxf(3.0, Parts.build_seconds("wall"))
	var other: float = build - wall_time - 3.0
	var ready := start + maxf(cost.cloth*Recipes.seconds("cloth"),gathering+other) + maxf(wall_time,station_times.values().max()) + 25.0
	var second_trees := ceili(20.0 * Parts.DB.wall.cost.wood / ResNode.KINDS.tree.n)
	var second := ready + _route(nodes,{"tree":second_trees},speed) + 20*maxf(3.0, Parts.build_seconds("wall"))
	print("map ",map_seed," ",cls," wood ",cost.wood," stone ",cost.stone," fiber ",cost.fiber," herbs ",cost.herb," hammer ",build," day ",roundi(ready)," two rings ",roundi(second))
	ok(ready < 900 and second > 900, cls + " small fort only")


func _route(nodes: Array, need: Dictionary, speed: float) -> float:
	var pos := Vector3.ZERO
	var t := 0.0
	while true:
		var best: ResNode
		var distance := INF
		for node: ResNode in nodes:
			if need.get(node.kind,0) <= 0:
				continue
			var d := pos.distance_to(node.position)
			if d < distance:
				distance = d
				best = node
		if not best:
			break
		need[best.kind] -= 1
		nodes.erase(best)
		t += distance/speed + 1.25 + float({"tree":10.65,"rock":11.30}.get(best.kind,0))
		pos = best.position
	if need.values().max() > 0:
		return INF
	return t + pos.length()/speed


func _assembly(g: Game) -> void:
	var samples := {}
	for part: String in Parts.DB:
		var s := Structure.new()
		s.setup(1000 + samples.size(), part)
		s.position = Vector3(30, 20, samples.size() * 4)
		g.add_child(s)
		var original := {}
		for mi: MeshInstance3D in s._vis.find_children("*", "MeshInstance3D", true, false):
			original[mi] = mi.mesh
		samples[s] = original
		s.pop()
		if part in ["gate", "door"]:
			s.set_open(true)
		if Structure.TIMBER.has(part):
			var first: MeshInstance3D = original.keys()[0]
			ok(first.mesh != original[first] and first.mesh.surface_get_array_index_len(0) == original[first].surface_get_array_index_len(0), part + " assembles all triangles")
	await frames(96)
	for s: Structure in samples:
		var original: Dictionary = samples[s]
		var complete := original.size() == s._vis.find_children("*", "MeshInstance3D", true, false).size()
		for mi: MeshInstance3D in original:
			complete = complete and is_instance_valid(mi) and mi.mesh == original[mi] and mi.is_visible_in_tree()
		if s.part in ["door", "gate"]:
			complete = complete and s.is_open and s._door_col.disabled
		ok(complete, s.part + " final model restored")
		s.queue_free()
