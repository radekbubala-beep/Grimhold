extends "res://tests/smoke.gd"
## Screenshots of every screen. Needs a window:
##   godot --path . --resolution 1920x1080 res://tests/tour.tscn -- <output folder>

var _out := "user://"


func _ready() -> void:
	if get_parent() != get_tree().root or name != "TourDriver":
		var me: Node = get_script().new()
		me.name = "TourDriver"
		get_tree().root.add_child.call_deferred(me)
		return
	if not OS.get_cmdline_user_args().is_empty():
		_out = OS.get_cmdline_user_args()[0] + "/"
	Hud.grab_mouse = false
	_tour()


func shot(n: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + n + ".png")
	print("shot ", n)


func fort(g: Game, c: Vector3) -> void:
	for i in 4:
		for j in 4:
			g.structures.place("floor", c + Vector3(i - 1.5, 0, j - 1.5) * Parts.MODULE, 0.0)
	for side in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		for i in 4:
			var part := "gate" if side == 0 and i == 1 else ("wall_stone" if side % 2 == 1 else "wall")
			var at := c + rot * Vector3(i - 1.5, 0, 2) * Parts.MODULE
			g.structures.place(part, at, side * PI / 2.0)
			if side != 0:
				g.structures.place("wall", at + Vector3.UP * Parts.STOREY, side * PI / 2.0, 0.85)
	for x: float in [-3.0, 3.0]:
		g.structures.place("turret", c + Vector3(x, 0.15, -2.6), 0.0)
		g.structures.place("torch", c + Vector3(x, 0.15, 3.2), 0.0)
		g.structures.place("torch", c + Vector3(x, 0, 7.5), 0.0)
		g.structures.place("spikes", c + Vector3(x * 1.4, 0, 9), 0.0)
	g.structures.place("workbench", c + Vector3(-2.6, 0.15, 0), PI / 2)
	g.structures.place("forge", c + Vector3(2.6, 0.15, 0.6), -PI / 2)
	g.structures.place("chest", c + Vector3(2.6, 0.15, -1.2), -PI / 2)
	g.structures.place("stairs", c + Vector3(0, 0, -1.5 * Parts.MODULE), 0.0)


func begin(cls: String) -> Game:
	var g := await start(cls, Classes.default_abilities(cls, Mastery.path_nodes(cls, 0)))
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	await frames(2)
	return g


func _tour() -> void:
	seed(5)
	for cls in Classes.ORDER:
		Settings.profile.mastery[cls] = 900
		Settings.profile.perks[cls] = []
	get_tree().change_scene_to_file(Net.MENU)
	await secs(1.5)
	await shot("01_menu")
	get_tree().current_scene._show_coop()
	await shot("02_coop")
	Net.start_solo()
	await secs(2.2)  # The warrior raises its sword on the stage.
	await shot("03_lobby_warrior")
	await secs(3.0)
	await shot("03a_lobby_warrior_ready")
	var screen := MasteryScreen.new()
	get_tree().current_scene.add_child(screen)
	await shot("03b_mastery_classes")
	for cls in Classes.ORDER:
		screen.open(cls)
		await shot("03c_mastery_" + cls)
		for id: String in Mastery.path_nodes(cls, 0).slice(0, 2):
			Settings.buy_perk(cls, id)
		screen.picked = Mastery.path_nodes(cls, 0)[3]
		screen._refresh()
		await shot("03d_mastery_" + cls)
	screen.queue_free()
	get_tree().current_scene._select("archer")
	await shot("04_lobby_archer")
	add_classes(12)
	Net.start_solo()
	await secs(0.4)
	await shot("04b_lobby_12_classes")
	screen = MasteryScreen.new()
	get_tree().current_scene.add_child(screen)
	await shot("04c_mastery_12_classes")
	remove_classes()

	var g := await start("warrior", Classes.default_abilities("warrior", Mastery.path_nodes("warrior", 0)))
	var p := g.me()
	look_at_point(p, Vector3(0, 0, -5))
	await secs(1.0)
	await shot("05_setup")
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	await secs(0.4)
	for id: String in ["wood", "stone", "fiber", "iron", "herb"]:
		p.inv.give(id, 24)
	p.act.select(1)
	var tree: ResNode = g.world.nodes[0]
	p.global_position = tree.position + Vector3(0.6, 0.1, 2.2)
	look_at_point(p, tree.position + Vector3(0, 1.5, 0))
	await secs(0.6)
	await shot("06_chop")
	p.global_position = Vector3(0, 0.1, 1)
	fort(g, Vector3(0, 0, -6))
	p.act.select(3)
	look_at_point(p, Vector3(5, 0.5, -2.5))
	await secs(4.0)
	await shot("07_build_ghost")
	g.hud.open_build()
	await shot("08_build_menu")
	g.hud._build.visible = false
	p.global_position = Vector3(0, 0.3, -3.5)
	await secs(0.5)
	# A few armour pieces, so the worn slots are not empty on the screenshot.
	for slot: String in Items.ARMOR_SLOTS:
		p.inv.put_on(Items.armor_id(p.cls, slot, 0))
	g.hud.open_inventory(-1)
	await shot("09_inventory")
	g.hud.open_inventory(g.structures.boxes.keys()[0])
	await shot("10_chest")
	g.hud._inventory.visible = false
	p.global_position = Vector3(-9, 0.1, 6)
	p.act.select(0)
	look_at_point(p, Vector3(0, 1.5, -6))
	await secs(1.0)
	await shot("11_fort_day")
	g.clock = g.tempo().day * 0.08
	await secs(3.5)
	await shot("12_dusk")

	g.start_night()
	await secs(5.0)
	for i in 5:
		g.raid.spawn(["ghoul", "stalker", "brute", "spitter", "ghoul"][i], 0.0)
	await frames(2)
	var k := 0
	for e: Enemy in g.raid.all.values():
		e.global_position = Vector3(-3 + k * 2.2, 0, 6 + (k % 2) * 1.5)
		k += 1
	p.global_position = Vector3(0, 0.1, 14)
	look_at_point(p, Vector3(1, 1, 5))
	await secs(1.2)
	p.act.melee()
	await secs(0.12)
	await shot("13_night_warrior")
	p.hurt(95, Vector3.ZERO)
	await secs(0.15)
	await shot("14_hurt")
	g.raid.spawn("boss", 0.0)
	await frames(2)
	for e: Enemy in g.raid.all.values():
		if e.kind == "boss":
			e.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -7)
	await secs(0.3)
	await shot("15_boss")
	g.raid.kill_all()
	g.clock = 0.01
	await secs(1.0)
	await shot("16_reward")
	g.hud._reward.visible = false
	g.hud._toggle_pause()
	await secs(0.2)
	await shot("17_pause")
	g.hud._toggle_pause()
	g.start_night()
	await frames(3)
	p.hurt(9999, Vector3.ZERO)
	await secs(0.5)
	await shot("18_game_over")

	for cls: String in ["archer", "mage"]:
		Net.leave_to_menu()
		await secs(0.3)
		g = await begin(cls)
		p = g.me()
		fort(g, Vector3(0, 0, -6))
		g.start_night()
		g.raid.stop()
		await secs(4.0)
		for i in 5:
			g.raid.spawn(["ghoul", "stalker", "ghoul", "spitter", "ghoul"][i], 0.0)
		await frames(2)
		k = 0
		p.global_position = Vector3(0, 0.1, 4)
		p.yaw = PI
		p.pitch = -0.05
		for e: Enemy in g.raid.all.values():
			e.global_position = Vector3(-4 + k * 2.0, 0, 12 + (k % 2) * 2)
			k += 1
		await secs(0.8)
		if cls == "archer":
			p.abil[0] = "multishot"
			p.act.use_ability(0)
			await secs(0.1)
		else:
			p.act.use_ability(1)
			await secs(0.08)
		await shot("19_night_" + cls)
		if cls == "mage":
			p.act.use_ability(0)
			await secs(0.15)
			await shot("20_mage_nova")
	get_tree().quit()
