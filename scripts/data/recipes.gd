class_name Recipes
## Timed crafting. `station` must stand within STATION_RANGE; chests within CHEST_RANGE feed the cost.

const STATION_RANGE := 5.0
const CHEST_RANGE := 12.0

static var LIST: Array = _build()


static func _build() -> Array:
	# By hand, from what lies on the ground.
	var out := [
		{"id": "axe", "n": 1, "station": "", "cost": {"wood": 5, "stone": 4}},
		{"id": "pick", "n": 1, "station": "", "cost": {"wood": 5, "stone": 5}},
		{"id": "hammer", "n": 1, "station": "", "cost": {"wood": 4, "stone": 3}},
		# Station equipment and supplies.
		{"id": "sword_0", "n": 1, "station": "forge", "cost": {"wood": 5, "stone": 6}},
		{"id": "bow_0", "n": 1, "station": "workbench", "cost": {"wood": 8, "fiber": 6}},
		{"id": "staff_0", "n": 1, "station": "workbench", "cost": {"wood": 8, "stone": 4}},
		{"id": "arrow", "n": 20, "station": "workbench", "cost": {"wood": 2, "stone": 1, "fiber": 1}},
		{"id": "potion_mana", "n": 1, "station": "alchemy", "cost": {"herb": 1, "fiber": 2}},
		{"id": "potion_hp", "n": 1, "station": "alchemy", "cost": {"herb": 4}},
		{"id": "potion_sta", "n": 1, "station": "alchemy", "cost": {"herb": 3, "fiber": 3}},
		{"id": "bomb", "n": 2, "station": "alchemy", "node": "bomb", "cost": {"stone": 4, "fiber": 3, "herb": 2}},
		{"id": "recall", "n": 1, "station": "alchemy", "node": "recall", "cost": {"herb": 2, "crystal": 1}},
		{"id": "phoenix", "n": 1, "station": "alchemy", "node": "phoenix", "cost": {"herb": 8, "crystal": 6}},
		{"id": "hook", "n": 1, "station": "workbench", "node": "hook", "cost": {"wood": 6, "fiber": 12, "iron": 3}},
	]
	out.append({"id": "shield_0", "n": 1, "station": "workbench", "cost": {"wood": 8, "fiber": 3}})
	out.append({"id": "waraxe_0", "n": 1, "station": "forge", "cost": {"wood": 5, "stone": 6}})
	out.append({"id": "greatsword_0", "n": 1, "station": "forge", "cost": {"wood": 6, "stone": 10}})
	var add := func(id: String, cost: Dictionary, station := "workbench") -> void:
		out.append({"id": id, "n": 1, "station": station, "cost": cost})
	add.call("cloth", {"fiber": 2}, "loom")
	add.call("leather", {"rawhide": 1}, "loom")
	add.call("hardened_leather", {"leather": 1, "resin": 1}, "loom")
	add.call("reinforced_cloth", {"cloth": 1, "fiber": 1}, "loom")
	add.call("charcoal", {"wood": 2}, "kiln")
	add.call("iron_bar", {"iron": 2, "charcoal": 1}, "kiln")
	add.call("magic_dust", {"crystal": 1}, "alchemy")
	add.call("infused_cloth", {"cloth": 1, "magic_dust": 1}, "alchemy")
	for tool: String in Items.IRON_TOOLS:
		add.call("iron_" + tool, {"iron_bar": 2, "wood": 4}, "forge")
	add.call("waraxe_1", {"iron_bar": 2, "resin": 1}, "forge")
	add.call("greatsword_1", {"iron_bar": 3, "resin": 2}, "forge")
	add.call("sword_1", {"iron_bar": 2, "resin": 1}, "forge")
	add.call("shield_1", {"iron_bar": 1, "hardwood": 4, "resin": 1}, "forge")
	add.call("bow_1", {"hardwood": 4, "reinforced_cloth": 1})
	add.call("staff_1", {"hardwood": 4, "magic_dust": 2}, "alchemy")
	# The warrior splits the same total between six pieces, the other classes between five.
	var green := {
		"warrior": [{"iron_bar": 1, "cloth": 1}, {"iron_bar": 2, "cloth": 1},
			{"iron_bar": 1, "cloth": 1}, {"iron_bar": 1, "cloth": 1}],
		"archer": [{"reinforced_cloth": 1}, {"reinforced_cloth": 1, "hardened_leather": 1},
			{"reinforced_cloth": 1}, {"reinforced_cloth": 1, "hardened_leather": 1}],
		"mage": [{"infused_cloth": 1}, {"infused_cloth": 2, "magic_dust": 1},
			{"infused_cloth": 1}, {"infused_cloth": 1}],
	}
	for cls: String in green:
		for i in Items.ARMOR_SLOTS.size():
			var slot := Items.ARMOR_SLOTS[i]
			var count: int = [1, 3, 1, 3][i]
			add.call(Items.armor_id(cls, slot, 0), {"cloth": count})
			if cls == "archer" and count == 3:
				out.back()["alternative"] = {"cloth": 1, "leather": 1}
			add.call(Items.armor_id(cls, slot, 1), green[cls][i], "forge" if cls == "warrior" else "workbench")
	for r: Dictionary in out:
		if Items.rarity_of(r.id) != 1:
			continue
		var item: Dictionary = Items.DB[r.id]
		var shards := 4
		if item.kind == "armor":
			var index := Items.ARMOR_SLOTS.find(item.slot)
			shards = [5, 5, 4, 5][index] if item.cls == "warrior" else [5, 7, 6, 6][index]
		elif r.id == "shield_1":
			shards = 5
		r.cost.dawn_shard = shards
	return out


static func seconds(id: String) -> float:
	match id:
		"axe", "pick", "hammer": return 2.5
		"charcoal": return 10.0
		"iron_bar": return 18.0
		"cloth": return 20.0
		"leather": return 25.0
		"hardened_leather", "reinforced_cloth", "infused_cloth", "magic_dust": return 15.0
		"arrow": return 5.0
		"potion_hp", "potion_mana", "potion_sta": return 7.0
	return 20.0 if Items.rarity_of(id) == 1 else 8.0


static func cost_for(r: Dictionary, sources: Array) -> Dictionary:
	if r.has("alternative") and not ItemBox.can_pay(sources, r.cost) and ItemBox.can_pay(sources, r.alternative):
		return r.alternative
	return r.cost


## Missing materials disable crafting but leave the recipe visible.
static func available(r: Dictionary, p: Player, sources: Array) -> bool:
	return visible_to(r, p) and ItemBox.can_pay(sources, cost_for(r, sources))


static func visible_to(r: Dictionary, p: Player) -> bool:
	return not r.is_empty() and Items.DB.has(r.id) and Items.DB[r.id].get("cls", p.cls) == p.cls \
		and (not r.has("node") or p.knows(r.node)) and p.inv.station_near(r.station)


static func for_player(p: Player, station_sid := -1) -> Array:
	var station := p.inv.station_at(station_sid)
	return LIST.filter(func(r: Dictionary) -> bool: return r.station == station and visible_to(r, p))


static func find(id: String) -> Dictionary:
	for r: Dictionary in LIST:
		if r.id == id:
			return r
	return {}
