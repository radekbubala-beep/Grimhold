extends Node
## Run with --fixed-fps 30. Add --write-movie build/harvest.avi for the comparison.
func _ready() -> void:
	if name != "HarvestDriver":
		var driver: Node = get_script().new()
		driver.name = "HarvestDriver"
		get_tree().root.add_child.call_deferred(driver)
		return
	Hud.grab_mouse = false
	Net.start_solo()
	for i in 5:
		await get_tree().process_frame
	Net.players[1].cls = "warrior"
	Net._begin(147, Net.players, 0)
	for i in 18:
		await get_tree().process_frame
	var g := Game.inst
	g.hud.hide()
	var p := g.me()
	p.inv.full_kit()
	p.builder.set_physics_process(false)
	p.builder._show_ghost("")
	p.set_physics_process(false)
	p.act.set_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 458
	g.world._rng.seed = 47
	g.world._node("tree", Vector2(0, -2), rng)
	g.world._node("rock", Vector2(2, 0), rng)
	var tree := g.world.nodes[-2]
	var rock := g.world.nodes[-1]
	print("START ", Engine.get_process_frames(), " ", get_viewport().size)
	var checks := 0
	var failures := 0
	var aim := Vector2.ZERO
	var previous := {}
	var peak := 0.0
	var spans := Vector2.ZERO
	var tip_path: Array[Vector3] = []
	for f in 360:
		var speed := 0.0 if f < 25 or f >= 95 else (3.0 if f < 65 else 6.0)
		p.velocity = Vector3.FORWARD * speed
		p.position = Vector3(0, 0, maxf(0, 65 - maxf(f, 25)) * 0.1 + clampf(95 - f, 0, 30) * 0.2)
		var yaw := -PI * 0.5 * smoothstep(208, 238, f)
		var pitch := -1.42 * smoothstep(10, 45, f) + 2.67 * smoothstep(73, 98, f) - 1.44 * smoothstep(98, 125, f) - 0.35 * smoothstep(208, 238, f)
		var target := tree if f < 208 else rock
		if target.weak.is_finite() and (f < 208 or f >= 244):
			var dir := (target.to_global(target.weak_spot(target.weak)) - p.eye()).normalized()
			aim = aim.lerp(Vector2(atan2(-dir.x, -dir.z), asin(dir.y)), 0.26)
		else:
			aim = Vector2(yaw, pitch) if f < 208 else aim.lerp(Vector2(yaw, pitch), 0.32)
		p.yaw = aim.x
		p.pitch = aim.y
		p.rotation.y = p.yaw
		p.head.rotation.x = p.pitch
		if f in [109, 215, 325]:
			p.act.select(1 if f == 109 else (2 if f == 215 else 0))
		if f in [132, 153, 174, 195, 244, 265, 286, 307]:
			p.act.swing_tool()
		await get_tree().process_frame
		var v := p.view
		if f >= 45 and f < 73:
			for h: FPHand in v.hands.values():
				var joint := v.to_local(h._skel.to_global(h._skel.get_bone_global_pose(h._bones[2]).origin))
				peak = maxf(peak, joint.distance_to(previous.get(h.side, joint)))
				previous[h.side] = joint
		if v.held() in ["axe", "pick"]:
			# Measure the second stroke from the ready pose to contact.
			if f in [153, 265]:
				tip_path.clear()
			if (f >= 153 and f <= 159) or (f >= 265 and f <= 271):
				var pick := v.held() == "pick"
				var tip := Vector3(0, 0.455, -0.288) if pick else Vector3(0, 0.49, -0.226)
				var point := v.to_local(v._rp.to_global(tip))
				tip_path.append(point)
				if f in [159, 271]:
					for sample in tip_path:
						spans[int(pick)] = maxf(spans[int(pick)], sample.distance_to(point))
			for h: FPHand in v.hands.values():
				var palm := h.model.find_child("grip_" + h.side, true, false) as Node3D
				var center := v._rp.to_local(palm.to_global(Vector3.RIGHT * HandGrip.palm_side(h.side) * h.radius))
				var socket := Vector3.ZERO if h.side == "R" else Vector3.DOWN * 0.26
				checks += 1
				if not h.visible or center.distance_to(socket) > 0.002 or not is_equal_approx(h.radius, 0.022):
					failures += 1
	print("Axe and pick spans ", spans)
	print("HP ", tree.hp, " ", rock.hp, " peak elbow step ", peak, " grip checks ", checks, " failed ", failures)
	get_tree().quit(int(spans.x < 1.10 or spans.y < 0.70 or failures > 0 or checks < 400 or peak > 0.05 or tree.hp >= 14 or rock.hp >= 17))
