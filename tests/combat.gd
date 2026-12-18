extends Node
## --headless res://tests/combat.tscn, or pass -- host|client <class> for two ENet processes.
## Add -- capture to solo (with a window) to write the pose sequence to build/combat/.
var failures := 0
var checks := 0
var capture := false
var observed := 0


@rpc("authority", "reliable")
func acknowledge(step: int) -> void:
	observed = step


func _ready() -> void:
	if name != "CombatDriver":
		var driver: Node = get_script().new()
		driver.name = "CombatDriver"
		get_tree().root.add_child.call_deferred(driver)
		return
	Hud.grab_mouse = false
	var args := OS.get_cmdline_user_args()
	capture = "capture" in args
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/combat"))
	if args.size() >= 2:
		await network(args[0], args[1])
		Net.leave_to_menu()
		await frames(6)
	else:
		for cls: String in ["archer", "mage", "warrior"]:
			Net.start_solo()
			await frames(5)
			Net.players[1].cls = cls
			Net.players[1].perks = []
			Net.start_match()
			await frames(10)
			await solo(Game.inst)
			Net.leave_to_menu()
			await frames(6)
	print("RESULT ", checks, " checks, ", failures, " failed")
	get_tree().quit(1 if failures else 0)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func check(success: bool, label: String) -> void:
	checks += 1
	if not success:
		failures += 1
	print("OK " if success else "FAIL ", label)


func shot(label: String) -> void:
	if not capture:
		return
	await frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://build/combat/" + label + ".png")


func solo(g: Game) -> void:
	var p := g.me()
	var v := p.view
	g.hud.hide()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	p.inv.full_kit()
	p.yaw = 0.0
	p.pitch = -0.07
	await frames(18)
	p.act.set_process(false)
	v.set_process(false)
	v._process(0.3)
	check(v.held() == "weapon" and v.hands.R.visible, p.cls + " equipped")
	check(not p.cam.is_position_in_frustum(v._rp.global_position), p.cls + " clear horizon")
	await shot(p.cls + "_idle")
	p.pitch = -1.18
	p.head.rotation.x = p.pitch
	v._process(0.3)
	check(p.cam.is_position_in_frustum(v._rp.global_position), p.cls + " visible at hip")
	await shot(p.cls + "_down")
	p.pitch = -0.07
	p.head.rotation.x = p.pitch
	v._process(0.3)
	var aim := p.aim_dir()
	match p.cls:
		"archer":
			check(not v.hands.L.visible and not v._arrow.visible, "one-handed carry")
			var ammo := p.act.arrows()
			Input.action_press("attack")
			for i in 60:
				p.act._weapon_input(1.0 / 60)
				v._process(1.0 / 60)
				var feed := v._arrow.position - v._bow.nock
				check(v._arrow.visible and v.hands.L.visible and v._bow.to_local(v._left.global_position).distance_to(v._bow.finger_point() + feed) < 0.001, "arrow and hand %d" % i)
				if i == 9:
					check(feed.is_zero_approx(), "seated before minimum release")
					await shot("archer_start")
				if i == 26:
					await shot("archer_half")
				if i == 48:
					check(v._bow.flash > 0 and Sfx._streams.has("sfx/full"), "one full draw cue")
					await shot("archer_flash")
			check(v._bow.flash < 0.06 and p.act.charge == 1, "full draw does not retrigger")
			await shot("archer_full")
			v._process(0.08)
			p.cam.fov = Settings.fov * 0.62
			await shot("archer_zoom")
			p.cam.fov = Settings.fov
			Input.action_release("attack")
			p.act._weapon_input(0.016)
			v._process(0.04)
			check(not v._arrow.visible and p.act.arrows() == ammo - 1 and p.act._cd == 0.25, "release")
			await shot("archer_loose")
			v._process(0.14)
			await shot("archer_feed")
			v._process(0.08)
			check(v._arrow.visible and v._arrow.position.is_equal_approx(v._bow.nock), "nocked by cooldown")
			await shot("archer_ready")
			v._process(1.0)
			check(v._arrow.visible and v.hands.L.visible, "ready between shots")
			v._process(1.6)
			v._process(0.4)
			check(not v.hands.L.visible and not v._arrow.visible, "back to carry")
			p.cam.fov = Settings.fov * 0.62
			v._process(0.2)
			check(v._arrow.visible and v.hands.L.visible, "zoom prepares bow")
			await shot("archer_aim")
			p.cam.fov = Settings.fov
			p.act.charge = 0.15
			p.act.release_arrow()
			v._process(0.16)
			check(v._arrow.visible and p.act.arrows() == ammo - 1, "cancel before minimum draw")
			p.act.charge = 1.0
			p.stamina = 0.0
			p.act.release_arrow()
			v._process(0.16)
			check(p.act.arrows() == ammo - 1 and v._swing == 1, "no release without stamina")
			p.inv.box.take("arrow", ammo - 1)
			v._process(0.1)
			check(not v._arrow.visible and not v.hands.L.visible, "no phantom arrow")
		"mage":
			for action: String in ["attack", "alt_attack"]:
				Input.action_press(action)
				p.act._weapon_input(0.016)
				Input.action_release(action)
				v._process(0.035)
				check(v._focus.energy > 0.8 and v._fire == (action == "alt_attack"), action + " surge")
				var missile := g.shots.get_child(-1) as Shots.Shot
				check(missile.trail != null and missile.position.distance_to(p.eye()) < 0.01, "visual launch preserves ray")
				check(missile.trail.times.size() == 1, "trail seeded at launch")
				await shot("mage_" + action)
				v._process(0.12)
				await shot("mage_" + action + "_thrust")
				v._process(0.51)
				check(v._swing == 1.0, "staff recovered")
		"warrior":
			for strike in 2:
				v.swing()
				v.begin_cut(Items.LINES.sword.pace)
				for i in 64:
					v._process(0.01)
					if i in [13, 24, 31, 44]:
						await shot("cut_%d_%d" % [strike, i])
					if i == 24:
						check(v._trail.times.size() > 1, "blade trail")
						var at := v._swing
						v.impact()
						v._process(0.032)
						check(v._swing == at and Engine.time_scale == 1, "local hitstop")
				check(absf(p.cam.rotation.z) < 0.002, "camera settles")
			p.blocking = true
			v._process(0.15)
			await shot("guard")
			v.guard_recoil = 1.0
			v._process(0.016)
			await shot("guard_hit")
			check(v._guard == 1 and v._left.position.z > -0.53, "shield yields")
			p.blocking = false
	check(p.aim_dir().is_equal_approx(aim), "aim preserved")
	var rest := v._right.position
	p.yaw += 0.20
	v._process(0.016)
	check(v._lag.length() > 0.1 and v._right.position.distance_to(rest) > 0.001, "turn inertia")
	v._process(0.6)
	check(v._lag.length() < 0.01, "inertia settles")
	v._process(2.5)
	v._process(0.45)
	check(not p.cam.is_position_in_frustum(v._rp.global_position), p.cls + " lowered after combat")
	p.act.select(1)
	v._process(0.055)
	check(v._lower > 0.0, "lower before switching")
	v._process(0.05)
	v._process(0.15)
	check(v.held() == "axe" and v._raise == 1, "equip by existing cooldown")
	check(not p.cam.is_position_in_frustum(v._rp.global_position), "axe at rest")
	p.act.select(0)
	v._process(0.1)
	v._process(0.17)
	check(v.held() == "weapon", "weapon restored")
	if p.cls == "warrior":
		for cue: String in ["equip", "hit", "full", "mine", "rock_break", "hammer"]:
			var clip := Sfx._stream("sfx/" + cue)
			check(clip is AudioStreamMP3 and clip.get_length() > 0.1, cue + " sample")
		var rocks := g.world.nodes.filter(func(n: ResNode): return n.kind == "rock" and n.alive)
		check(not rocks.is_empty(), "mining fixture")
		if not rocks.is_empty():
			var rock: ResNode = rocks[0]
			p.global_position = rock.global_position + Vector3.RIGHT * 2.0
			rock.hp = 2
			Sfx._last.clear()
			g.world.req_hit_at(rock.rid, "pick", rock.global_position)
			check(Sfx._last.keys() == ["mine"], "single mining impact")
			Sfx._last.clear()
			g.world.req_hit_at(rock.rid, "pick", rock.global_position)
			check(Sfx._last.keys() == ["rock_break"], "single fracture without pickup or collapse")


func wait_for(predicate: Callable, label: String, timeout := 12.0) -> bool:
	var start := Time.get_ticks_msec()
	while not predicate.call() and Time.get_ticks_msec() - start < timeout * 1000:
		await frames(1)
	var passed := bool(predicate.call())
	check(passed, label)
	return passed


func network(role: String, cls: String) -> void:
	if role == "host":
		check(Net.host() == OK, "host")
		if not await wait_for(func(): return Net.players.size() == 2, "client joined"):
			return
		await get_tree().create_timer(0.5).timeout
		var id: int = multiplayer.get_peers()[0]
		Net.players[id].cls = cls
		Net.players[id].ready = true
		Net.players[id].perks = []
		Net.start_match()
		if not await wait_for(func(): return Game.inst != null and Game.inst.started, "match loaded", 30):
			return
		var g := Game.inst
		var other: Player = g.players[id]
		var b := other._body
		other.inv.full_kit()
		g.structures.place("heart", Vector3(0, 0, -6), 0.0)
		g.hud.hide()
		var camera := Camera3D.new()
		g.add_child(camera)
		camera.position = Vector3(1.86, 1.55, 0.18)
		camera.look_at(Vector3(0, 1.24, 2))
		camera.fov = 54
		camera.cull_mask &= ~ViewModel.LAYER
		camera.make_current()
		await frames(24)
		acknowledge.rpc_id(id, 1)
		check(b.cls == cls and b.main_line == Items.weapon_line(cls), "remote gear")
		match cls:
			"archer":
				await wait_for(func(): return b._draw >= 0.4, "partial draw")
				await shot("peer_half")
				await wait_for(func(): return b._draw >= 0.99, "full draw")
				await frames(3)
				check(b._bow.arrow.visible and b._bow.to_global(b._bow.nock).distance_to(b._grip.global_position) < 0.04, "arrow meets pulling hand")
				check(b._left_grip.global_position.x > b._grip.global_position.x, "bow in visible right hand")
				check(b.guard.aim_pitch > 0.1, "remote pitch")
				await shot("peer_archer")
				acknowledge.rpc_id(id, 2)
				await wait_for(func(): return b._loose > 0, "release")
				await frames(3)
				check(not b._bow.arrow.visible, "arrow leaves bow")
			"mage":
				await wait_for(func(): return b._cast < 0.42 and not b._fire, "bolt cast")
				await get_tree().create_timer(0.12).timeout
				await shot("peer_mage")
				await wait_for(func(): return b._cast < 0.42 and b._fire, "fire cast")
				await get_tree().create_timer(0.15).timeout
				await shot("peer_fire")
			"warrior":
				await wait_for(func(): return b.state == "attack" and b._trail.times.size() >= 2, "sword trail")
				await shot("peer_warrior")
				print("swing frame ", b.state, " time remaining ", b._busy, " offline ", other.offline)
				await wait_for(func(): return b.state == "block", "guard")
				await get_tree().create_timer(0.27).timeout
				await shot("peer_guard")
				other.hurt(10.0, other.global_position + Vector3.FORWARD)
				await wait_for(func(): return b.guard.recoil > 0.0, "replicated shield recoil", 1.0)
		acknowledge.rpc_id(id, 3)
		await wait_for(func(): return b.held == "axe", "remote equip axe")
		acknowledge.rpc_id(id, 4)
		await wait_for(func(): return b.held == "weapon", "remote equip weapon")
		check(b.state != "draw" and b._draw == 0.0, "no stale draw")
	else:
		check(Net.join("127.0.0.1") == OK, "join")
		if not await wait_for(func(): return Game.inst != null and Game.inst.started, "client loaded", 25):
			return
		var p := Game.inst.me()
		await wait_for(func(): return p.inv.has_tool("axe") and p.inv.main() != "", "loadout")
		p.yaw = 0.0
		p.act.set_process(false)
		if not await wait_for(func(): return observed == 1, "observer ready", 25):
			return
		await get_tree().create_timer(0.35).timeout
		match cls:
			"archer":
				for i in 45:
					p.pitch = 0.17
					p.act.charge = (i + 1) / 45.0
					await get_tree().create_timer(0.02).timeout
				await wait_for(func(): return observed >= 2, "draw observed")
				p.act.release_arrow()
			"mage":
				for action: String in ["attack", "alt_attack"]:
					Input.action_press(action)
					p.act._weapon_input(0.016)
					Input.action_release(action)
					await get_tree().create_timer(0.85).timeout
			"warrior":
				p.act.melee()
				await get_tree().create_timer(0.85).timeout
				p.blocking = true
				await wait_for(func(): return observed >= 3, "guard observed")
				p.blocking = false
		await wait_for(func(): return observed >= 3, "attack observed")
		await get_tree().create_timer(0.35).timeout
		p.act.select(1)
		await wait_for(func(): return observed >= 4, "axe observed")
		await get_tree().create_timer(0.35).timeout
		p.act.select(0)
		await get_tree().create_timer(0.6).timeout
