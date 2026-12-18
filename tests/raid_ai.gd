extends Node

class FlatGround extends Node:
	func height_at(_p: Vector3) -> float:
		return 0.0


class Arena extends Game:
	func _ready() -> void:
		world = _add(World.new(), "World")
		var ground := FlatGround.new()
		ground.name = "Ground"
		world.add_child(ground)
		structures = _add(Structures.new(), "Structures")
		raid = _add(Raid.new(), "Raid")
		shots = _add(Shots.new(), "Shots")
		fx = _add(Fx.new(), "Fx")
		phase = Phase.NIGHT
		set_process(false)
		set_physics_process(false)
		raid.set_physics_process(false)


var g := Arena.new()
var failures := 0


func check(ok: bool, label: String) -> void:
	print(label, " ", ok)
	if not ok:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func remove_enemy(e: Enemy) -> void:
	g.raid.all.erase(e.eid)
	e.free()


func _ready() -> void:
	add_child(g)
	g.structures._spawn(100, "heart", Vector3.ZERO, 0, 1)
	var heart := g.structures.heart()
	var gate: Structure
	for i in 4:
		var rot := Basis(Vector3.UP, PI*0.5*i)
		for j in range(-1, 2):
			var door := i == 2 and j == 0
			var id := g.structures.place("gate" if door else "wall", rot*Vector3(j*2.5, 0, 3.75), PI*0.5*i)
			if door:
				gate = g.structures.all[id]
	gate.set_open(true)
	g.world.invalidate_routes()
	var e := g.raid.spawn_at("ghoul", Vector3(0,0,7))
	await frames(530)
	check(heart.hp < heart.def().hp, "Detour through rear gate reaches heart")
	for s: Structure in g.structures.all.values():
		if s != heart:
			check(s.hp == s.def().hp, "Open route preserves wall")
	remove_enemy(e)
	gate.set_open(false)
	g.world.invalidate_routes()
	g.night = 5 # Test a breaker close to its base damage, outside the introductory raid.
	e = g.raid.spawn_at("brute", Vector3(0,0,7))
	await frames(150)
	var wall := e._blocker
	check(is_instance_valid(wall) and wall.hp < wall.def().hp, "Sealed fort attacked")
	await frames(145)
	check(is_instance_valid(wall) and e._blocker == wall and wall.hp < wall.def().hp - 65, "Same wall hit twice")
	var prior := heart.hp
	await frames(440)
	check(heart.hp < prior, "Enters breach and attacks heart")
	remove_enemy(e)
	e = g.raid.spawn_at("spitter", Vector3(0,0,8))
	prior = heart.hp
	await frames(125)
	check(heart.hp < prior, "Archer hits crystal foundation through breach")
	remove_enemy(e)
	for id in [2,3]:
		var p := Player.new()
		p.setup(id, {"name":"test", "cls":"warrior", "abil":[]})
		p.position = Vector3(id-2,0,12)
		g.add_child(p)
		p.set_physics_process(false)
		p.set_process(false)
		g.players[id] = p
	if g.raid._next % 2 == 0:
		var siege := g.raid.spawn_at("ghoul", Vector3(0,0,18))
		siege.take(1.0, 2)
		check(siege._pick_target() == heart, "Siege ghoul ignores pull")
		remove_enemy(siege)
	e = g.raid.spawn_at("ghoul", Vector3(0,0,18))
	await frames(3)
	check(e._target == g.players[2], "Nearest active player")
	g.players[3].position.z += 0.6
	await frames(28)
	check(e._target == g.players[2], "No target jitter")
	g.players[2].offline = true
	await frames(2)
	check(e._target == g.players[3], "Switch on disconnect")
	remove_enemy(e)
	var p: Player = g.players[3]
	for k in ["brute", "boss", "stalker"]:
		e = g.raid.spawn_at(k, Vector3(0,0,16))
		e.take(1.0, p.pid)
		check(e._pick_target() == (p if k == "stalker" else heart), "Raid role " + k)
		p.position.z = 29
		check(e._pick_target() == heart, "Leash " + k)
		p.position.z = 12
		if k == "stalker":
			e._target = p
			e._chase_time = 10
			e._think(0.02)
			check(e._target == heart, "Hunter gives up even inside perimeter")
		remove_enemy(e)
	p.position = Vector3(0,0,14)
	e = g.raid.spawn_at("spitter", Vector3(0,0,17))
	await frames(40)
	check(e.position.z > 18, "Archer retreats")
	var cover := g.structures.place("wall", Vector3(0,0,16), 0)
	await frames(90)
	check(absf(e.position.x) > 0.9 and g.structures.all[cover].hp == 220, "Flank cover")
	check(e._wind > 0, "Windup after flanking")
	var screen := g.structures.place("wall", Vector3(e.position.x * 0.6,0,17), 0)
	await frames(16)
	check(g.shots.get_child_count() == 0 and g.structures.all[screen].hp == 220, "Cancel shot if new cover appears")
	remove_enemy(e)
	p.position = Vector3(0,0,28)
	var pack: Array[Enemy] = []
	for i in 4:
		pack.append(g.raid.spawn_at("ghoul", Vector3(0,0,20)))
	await frames(60)
	var spread := 0.0
	for a in pack:
		for b in pack:
			spread = maxf(spread, a.position.distance_to(b.position))
	check(spread > 1.5, "Ghouls spread during pursuit")
	p.position.x = -6
	await frames(12)
	check(pack.all(func(a: Enemy) -> bool: return a._target == heart and a.velocity.length() <= 3.101), "Pack abandons distant runner and returns at normal speed")
	g.queue_free()
	await frames(5)
	print("Raid AI failures = ", failures)
	get_tree().quit(1 if failures else 0)
