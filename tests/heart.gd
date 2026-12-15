extends "res://tests/smoke.gd"


func _run() -> void:
	Net.start_sandbox(42)
	await frames(14)
	var g := Game.inst
	var st := g.structures
	for id in st.all.keys():
		st._drop_piece(id)
	await frames(20)
	var p := g.me()
	p.position = Vector3(18, 0, 18)
	for n in g.world.nodes:
		if n.position.length() < 15:
			n.deplete(Vector3.ZERO)
	await frames(3)
	for yaw: float in [0, PI / 12, PI / 4, PI / 2]:
		g.phase = Game.Phase.SETUP
		var center := Vector3(0, 0, -6)
		var xf := Transform3D(Basis(Vector3.UP, yaw), center)
		ok(st.check("heart", xf).ok, "heart site " + str(yaw) + str(st.check("heart", xf)))
		var obstacle := StaticBody3D.new()
		obstacle.collision_layer = Tuning.L_RES
		g.add_child(obstacle)
		obstacle.position = xf * Vector3(1.3, 0, 0)
		Grey.col_box(obstacle, Vector3(0.2, 1, 0.2), Vector3.UP * 0.5)
		await frames(2)
		ok(not st.check("heart", xf).ok, "reserve room beyond core footprint")
		obstacle.queue_free()
		await frames(2)
		var h: Structure = st.all[st.place("heart", center, yaw)]
		await frames(2)
		ok(h.prompt(p).is_empty() and not Progress.TREE.has("wrath") and Progress.RETIRED.wrath == 55, "retired wrath")
		var walls := []
		for i in 4:
			var turn := yaw + i * PI / 2
			var pos := center + Basis(Vector3.UP, turn) * Vector3(0, 0, Parts.MODULE / 2)
			var pose := Transform3D(Basis(Vector3.UP, turn), pos)
			var joint := p.builder._joint("wall", {"collider": h, "position": pos + Vector3.UP})
			ok(not joint.is_empty() and joint[0].is_equal_approx(pos) and Basis(Vector3.UP,joint[1]).is_equal_approx(pose.basis), "heart wall snap " + str(i))
			ok(st.check("wall", pose).ok and st.check("wall_stone", pose).ok, "free bay side " + str(i))
			var raised := pose.translated(Vector3.UP * Parts.BOARD)
			ok(st.check("wall", raised).ok, "foundation carries wall above ground")
			walls.append(st.place("wall", pos, turn))
		await frames(2)
		ok(st.check("flat_roof", Transform3D(xf.basis, center + Vector3.UP * Parts.STOREY)).ok, "closed room can have ceiling")
		for id in walls:
			st.remove(id)
		ok(st.all.has(h.sid), "demolition preserves heart")
		st._drop_piece(h.sid)
		await frames(2)
	print("RESULT ", _checks, " checks, ", _fails, " failed")
	get_tree().quit(_fails)
