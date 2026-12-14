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
	for id in ["battlement","roof","spire","pillar","flat_roof","ladder"]:
		ok(Structure.TIMBER[id].get_surface_count() == 1 and not Parts.snaps(id).is_empty(),id)
	print("RESULT ",_checks," checks, ",_fails," failed")
	get_tree().quit(_fails)
