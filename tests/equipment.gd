extends "res://tests/smoke.gd"
## Full production paths from a solo player's harvest, through host crafting and wear.
const HARVEST := {
	"warrior": {"wood": 16, "iron": 16, "resin": 2, "fiber": 8, "hardwood": 4},
	"archer": {"rawhide": 2, "resin": 2, "fiber": 15, "hardwood": 4},
	"mage": {"crystal": 8, "fiber": 10, "hardwood": 4},
}


func _make(inv: PlayerInventory, id: String) -> void:
	var r := Recipes.find(id)
	for mat: String in r.cost:
		var missing: int = r.cost[mat] - inv.box.count(mat)
		if missing > 0 and not Recipes.find(mat).is_empty():
			for i in missing:
				_make(inv, mat)
	ok(Recipes.available(r, inv.player, inv.sources()), "available " + id)
	var sid := _station_for(id)
	inv.req_craft(id, sid)
	Game.inst.structures.advance_production(Recipes.seconds(id))
	if sid > 0:
		inv.req_collect(sid)


func _appearance(body: ClassBody, untouched_only := false) -> Dictionary:
	var result := {}
	for mi: MeshInstance3D in Skins.parts(body.model):
		if untouched_only and preload("res://scripts/player/outfit.gd").slot_of(Skins.slot_of(mi)) != "":
			continue
		var state := [mi.mesh, mi.visible]
		for surface in mi.mesh.get_surface_count():
			state.append(mi.get_active_material(surface))
		result[mi.name] = state
	return result


func _run() -> void:
	Settings.profile = Settings.empty_profile()
	for cls: String in HARVEST:
		var game := await start(cls, [], false)
		var p := game.me()
		var inv := p.inv
		for station in ["workbench", "forge", "alchemy", "kiln", "loom"]:
			game.structures.place(station, p.position + Vector3(0, 0, -3), 0.0)
		for kind: String in Parts.STATION_NAMES:
			var sid := -1 if kind == "" else _station_for({"workbench": "arrow", "forge": "iron_axe", "kiln": "iron_bar", "loom": "cloth", "alchemy": "potion_hp"}[kind])
			var rows := Recipes.for_player(p, sid)
			ok(not rows.is_empty() and rows.all(func(r: Dictionary) -> bool: return r.station == kind), "isolated recipes " + kind)
		inv.give("herb", 4)
		inv.req_craft("potion_hp", _station_for("iron_bar"))
		ok(inv.box.count("herb") == 4, "forge rejects alchemy with nearby table")
		_make(inv, "potion_hp")
		ok(inv.box.count("potion_hp") == 1, "alchemy accepts potion")
		var body := ClassBody.make(cls)
		add_child(body)
		var original := _appearance(body)
		var untouched := _appearance(body, true)
		inv.give("fiber", 16)
		for tier in 2:
			if tier == 1:
				inv.give("dawn_shard", 7 * Items.DAWN_YIELD)
				for raw in HARVEST[cls]:
					inv.give(raw, HARVEST[cls][raw])
				for line in (["sword", "shield"] if cls == "warrior" else [Items.weapon_line(cls)]):
					_make(inv, line + "_1")
			for slot in Items.ARMOR_SLOTS:
				var id := Items.armor_id(cls, slot, tier)
				_make(inv, id)
				if tier == 1:
					var i := inv.box.slots.find_custom(func(s: Variant) -> bool: return s != null and s.id == id)
					ok(inv.wear(inv.box, i, slot), "upgrade " + id)
				ok(inv.gear[slot] == id, "wear " + id)
				for other in HARVEST:
					if other != cls:
						ok(not inv.fits(Items.armor_id(other, slot, tier), slot), "class restriction")
			inv.push()
			body.dress(inv.appearance())
			ok(_appearance(body, true) == untouched, "preserve body and accessories " + cls)
			ok(_appearance(body) != original, "visible armour " + cls)
			body.dress({})
			ok(_appearance(body) == original, "restore original meshes and materials " + cls)
			body.dress(inv.appearance())
			await frames(3)
			ok(inv.armor_hp() == Items.ARMOR_HP[tier] and is_equal_approx(inv.armor_cut(), Items.ARMOR_POWER[tier]), "full stats")
			for mat in Items.DB:
				if Items.DB[mat].kind == "mat":
					ok(inv.box.count(mat) == 0, "exact budget " + mat)
		body.queue_free()
		inv.give("wood", 20)
		inv.give("iron", 8)
		inv.give("dawn_shard", 8)
		inv.give("stone", 3)
		_make(inv, "hammer")
		ok(inv.has_tool("hammer") and not inv.improved("hammer"), "basic hammer")
		ok(not Items.DB.has("iron_hammer") and Recipes.find("iron_hammer").is_empty(), "single hammer")
		ok(not ToolProps.upgraded("hammer", {"main":"sword_1","hammer":true}), "hammer ignores gear tier")
		for tool in Items.IRON_TOOLS:
			_make(inv, "iron_" + tool)
			ok(inv.has_tool(tool) and inv.improved(tool), "auto " + tool)
		ok(inv.iron_damage("pick", 3) + inv.iron_damage("pick", 1) == 5, "25% pick")
		ok(inv.iron_damage("axe", 8) == 10, "25% axe")
		var sid := game.structures.place("workbench", p.position + Vector3.RIGHT * 2, 0.0)
		var bench: Structure = game.structures.all[sid]
		bench.hp = 5.0
		inv.give("wood", 1)
		game.structures.req_repair(sid)
		ok(is_equal_approx(bench.hp, 5.0 + bench.def().hp * 0.2), "20% repair")
		if cls == "archer":
			inv.give("leather", 1)
			inv.give("cloth", 1)
			inv.req_craft("archer_chest_0", sid)
			ok(inv.box.count("leather") == 0 and inv.box.count("cloth") == 0, "leather substitute")
		await frames(4)
	for id in Items.DB:
		ok(Items.rarity_of(id) <= 1, "tier cap " + id)
	print("RESULT %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails else 0)
