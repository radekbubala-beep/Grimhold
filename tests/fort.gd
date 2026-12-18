extends "res://tests/smoke.gd"


func _run() -> void:
	Net.start_sandbox(42)
	await frames(14)
	var game := Game.inst
	var builds := game.structures
	builds.place("heart", Vector3(0,0,-6), 0)
	await frames(3)
	var p := game.me()
	var origin := Vector3(4,0,4)
	p.position = origin + Vector3(0,0.02,1.3)
	p.yaw = 0
	p.velocity = Vector3.ZERO
	var wall: Structure = builds.all[builds.place("wall", origin, 0)]
	await frames(3)
	var joint := p.builder._joint("ladder", {"collider":wall, "position":origin + Vector3.UP})
	var foot := origin + Vector3.BACK * Parts.LADDER_OFFSET
	ok(joint[0].is_equal_approx(foot), "wall ladder joint")
	var ladder: Structure = builds.all[builds.place("ladder", foot, 0)]
	await frames(2)
	var deck := origin + Vector3(0, Parts.STOREY, -Parts.MODULE/2)
	joint = p.builder._joint("flat_roof", {"collider":ladder, "position":foot + Vector3.UP*2.7})
	ok(joint[0].is_equal_approx(deck), "landing joint")
	ok(builds.check("flat_roof", Transform3D(Basis.IDENTITY,deck)).ok, "supported deck")
	builds.place("flat_roof",deck,0)
	await frames(2)
	ok(builds.taken("floor", Transform3D(Basis.IDENTITY,deck)), "no duplicate floor")
	Input.action_press("move_forward")
	for i in 115:
		await frames(1)
		if p.position.z < origin.z - 0.6:
			break
	Input.action_release("move_forward")
	await frames(8)
	ok(p.position.y > 2.85 and p.is_on_floor(), "ladder ascent " + str(p.position-origin))
	Input.action_press("move_back")
	await frames(42)
	ok(p.position.y > 0.25 and p.position.y < 2.8 and absf(p.velocity.y + 2.6) < 0.1, "ladder descent " + str(p.position-origin))
	await frames(65)
	Input.action_release("move_back")
	ok(p.position.y < 0.25, "ladder exit")
	var floor_tile: Structure = builds.all[builds.place("floor", Vector3(-4, 0, 4), 0)]
	var side_wall: Structure = builds.all[builds.place("wall", Vector3(-2.75, 0, 4), PI / 2)]
	var roof: Structure = builds.all[builds.place("roof", Vector3(-4, Parts.STOREY, 4), PI / 2)]
	var spire: Structure = builds.all[builds.place("spire", Vector3(-6.5, Parts.STOREY + Parts.RISE, 4), 0)]
	await frames(2)
	for dx: float in [-0.39, -0.17, 0.0, 0.13, 0.26]:
		joint = p.builder._joint("stairs", {"collider":floor_tile, "position":floor_tile.position + Vector3(dx, 0.15, 0)})
		ok(joint[0].is_equal_approx(floor_tile.position + Vector3.RIGHT * dx), "stair offset " + str(dx))
	joint = p.builder._joint("stairs", {"collider":floor_tile, "position":floor_tile.position + Vector3.RIGHT})
	ok(is_equal_approx(joint[0].x, -3.71), "stair clearance at side wall")
	joint = p.builder._joint("stairs", {"collider":side_wall, "position":side_wall.position})
	ok(is_equal_approx(joint[0].x, -1.79), "stairs on player's side of wall")
	var upper: Structure = builds.all[builds.place("floor", Vector3(8, Parts.STOREY, 4), 0)]
	joint = p.builder._joint("stairs", {"collider":upper, "position":upper.position + Vector3(0.23, 0, 1.2)})
	ok(joint[0].is_equal_approx(Vector3(8.23, 0, 6.5)), "offset stair landing")
	for side: float in [-1, 1]:
		joint = p.builder._joint("gable", {"collider":roof, "position":roof.to_global(Vector3.RIGHT * side)})
		var xf := Transform3D(Basis(Vector3.UP, joint[1]), joint[0])
		var peak := xf * Vector3(1.25, Parts.RISE, 0)
		ok(peak.is_equal_approx(roof.to_global(Vector3(side * 1.25, Parts.RISE, -1.25))), "gable high corner")
		builds.place("gable", joint[0], joint[1])
	joint = p.builder._joint("half_wall", {"collider":spire, "position":spire.position + Vector3.BACK})
	ok(joint[0].is_equal_approx(Vector3(-6.5, Parts.STOREY, 5.25)), "half wall below cap")
	builds.place("half_wall", joint[0], joint[1])
	for id in ["gable","half_wall","battlement","roof","spire","pillar","flat_roof","ladder"]:
		ok(Structure.TIMBER[id].get_surface_count() == 1 and not Parts.snaps(id).is_empty(),id)
	var at := Vector3(8, 0, -4)
	var turn := Basis(Vector3.UP, PI / 5)
	var cross := Transform3D(turn, at)
	var id := builds.place("stairs", at, PI / 5)
	for part in ["wall", "gate", "door", "wall_stone", "pillar", "floor"]:
		var test := cross
		if part == "floor":
			test.origin.y += 1.0
		ok(not builds.check(part, test).ok, "stairs block " + part)
	builds.remove(id)
	id = builds.place("wall", at, 0)
	ok(not builds.check("stairs", cross).ok, "wall blocks rotated stairs")
	ok(builds.check("stairs", Transform3D(Basis(Vector3.UP, PI/2), at + Vector3.BACK)).ok, "parallel stairs")
	builds.remove(id)
	ok(not builds.check("floor", Transform3D(Basis.IDENTITY, at + Vector3.UP*0.1)).ok, "no floating foundation")
	var left := builds.place("floor", at, 0)
	var seam := at + Vector3(1.25, Parts.BOARD, 0)
	ok(not builds.check("floor", Transform3D(Basis.IDENTITY, seam)).ok, "no stacking half a tile")
	for part in ["chest", "workbench", "forge", "alchemy", "kiln", "loom"]:
		var mesh: Mesh = Structure.TIMBER[part]
		var size: Vector3 = Parts.DB[part].size
		var bounds := AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)
		ok(mesh.get_surface_count() == 1 and bounds.grow(0.001).encloses(mesh.get_aabb()), "mesh fits " + part)
		ok(not builds.check(part, Transform3D(turn, seam)).ok, "no overhang " + part)
		var pos := at + Vector3.UP * Parts.BOARD
		ok(builds.check(part, Transform3D(turn, pos)).ok, "supported " + part)
		id = builds.place(part, pos, PI / 5)
		var above := Transform3D(turn, pos + Vector3.UP * Parts.DB[part].size.y)
		ok(not builds.check("floor", above).ok and not builds.check("chest", above).ok, "no stacking " + part)
		builds.remove(id)
	builds.place("floor", at + Vector3.RIGHT * Parts.MODULE, 0)
	ok(builds.check("workbench", Transform3D(turn, seam)).ok, "two boards carry one bench")
	id = builds.place("workbench", seam, PI/5)
	builds.remove(left)
	ok(not builds.all.has(id), "bench loses half of its base")
	var high := Vector3(-9,Parts.STOREY,-8)
	builds.place("floor", high, 0)
	for shift: float in [0, 1.25, 2.5]:
		var next := Transform3D(Basis.IDENTITY, high + Vector3(2.5, 0, shift))
		ok(builds.check("floor", next).ok == (shift == 0), "shared edge length " + str(2.5-shift))
	print("RESULT ",_checks," checks, ",_fails," failed")
	get_tree().quit(_fails)
