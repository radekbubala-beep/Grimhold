extends Node

const Avatar := preload("res://scripts/player/avatar.gd")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] in ["host", "client", "inventory"]:
		if name != "ProfileDriver":
			var driver: Node = get_script().new()
			driver.name = "ProfileDriver"
			get_tree().root.add_child.call_deferred(driver)
			return
		if args[0] == "inventory":
			Avatar.current = Avatar.DEFAULT.duplicate()
			Net._begin(412, {1: Net._fresh_info()}, 0)
			await get_tree().scene_changed
			for i in 20:
				await get_tree().process_frame
			var game := Game.inst
			var inv := game.me().inv
			game.hud.open_inventory(-1)
			for tier in [-1, 0, 1]:
				if tier >= 0:
					for slot in Items.ARMOR_SLOTS:
						inv.gear[slot] = Items.armor_id("warrior", slot, tier)
					inv.push()
				game.hud._inventory.refresh()
				for frame in 6:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("res://build/inventory%d.png" % tier)
			get_tree().quit()
			return
		var host: bool = args[0] == "host"
		var a := [0, 1, 0, 2, 4]
		var b := [1, 3, 3, 0, 2]
		Avatar.current = a if host else b
		var err := Net.host() if host else Net.join("127.0.0.1")
		for i in 150:
			await get_tree().create_timer(0.1).timeout
			if Net.players.size() == 2:
				break
		var passed := err == OK and Net.players.size() == 2
		for id in Net.players:
			passed = passed and Net.players[id].avatar == (a if id == 1 else b)
		print("Avatar sync ", args[0], " ", passed)
		await get_tree().create_timer(0.5).timeout
		get_tree().quit(0 if passed else 1)
		return
	if DisplayServer.get_name() == "headless":
		_check_parts()
		return
	Avatar.current = Avatar.DEFAULT.duplicate()
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	menu._show_avatar()
	for i in 12:
		await get_tree().process_frame
	var stage: ShowStage = menu._preview
	stage._turn = PI - 0.26
	stage._pivot.rotation.y = stage._turn
	for i in 4:
		if i == 1:
			menu._cycle_avatar(0, 1)
		if i == 2:
			stage._turn = PI
			stage._zoom = 1.0
			for step in 30:
				stage._process(0.03)
		if i == 3:
			menu._cycle_avatar(0, 1)
		for frame in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://build/avatar%d.png" % i)
	stage._zoom = 0.0
	for i in 20:
		stage._process(0.02)
		await get_tree().process_frame
		if i in [1, 5, 15]:
			get_viewport().get_texture().get_image().save_png("res://build/zoom%d.png" % i)
	stage._portrait = false
	var cam := stage._view.get_camera_3d()
	cam.position = Vector3(0, 1.25, 5.6)
	cam.look_at(Vector3(0, 0.98, 0))
	for cls in ClassBody.MODELS:
		stage.body.free()
		stage.body = ClassBody.make(cls)
		stage.body.set_armed(false)
		stage.body.profile = [1, 2, 1, 0, 0]
		cam.fov = 24
		stage._pivot.add_child(stage.body)
		for tier in Items.TIERS:
			var gear := {}
			for slot in Items.ARMOR_SLOTS:
				gear[slot] = Items.armor_id(cls, slot, tier)
			stage.body.dress(gear)
			for frame in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("res://build/%s%d.png" % [cls, tier])
	menu.queue_free()
	await get_tree().process_frame
	get_tree().quit()


func _check_parts() -> void:
	var count := 0
	for cls in ClassBody.MODELS:
		var body := ClassBody.make(cls)
		add_child(body)
		for sex in 2:
			body.profile = [sex, 3, 2, 0, 4]
			for mask in 16:
				for tier in Items.TIERS:
					var gear := {}
					for i in 4:
						var slot := Items.ARMOR_SLOTS[i]
						if mask & (1 << i):
							gear[slot] = Items.armor_id(cls, slot, tier)
					body.dress(gear)
					var shown := {}
					for mi in Skins.parts(body.model):
						if mi.visible:
							shown[Skins.slot_of(mi)] = true
					for i in 4:
						var bare: String = ["crop", "womanTop" if sex else "manTop", "palm_R", "baseLegs"][i]
						var worn: String = [{"warrior":"helmet","mage":"hat","archer":"hood"}[cls], "torso", "hand_R", "boots"][i]
						if shown.has(bare) == shown.has(worn) or shown.has(worn) != gear.has(Items.ARMOR_SLOTS[i]):
							push_error(str([cls, sex, mask, tier, bare, worn, shown]))
							get_tree().quit(1)
							return
						count += 1
		body.free()
	print("Avatar slots OK ", count)
	get_tree().quit()
