class_name Recipes
## Instant crafting. `station` must stand within STATION_RANGE; chests within CHEST_RANGE feed the cost.

const STATION_RANGE := 5.0
const CHEST_RANGE := 12.0

static var LIST: Array = _build()


static func _build() -> Array:
	# By hand, from what lies on the ground.
	var out := [
		{"id": "axe", "n": 1, "station": "", "cost": {"wood": 5, "stone": 4}},
		{"id": "pick", "n": 1, "station": "", "cost": {"wood": 5, "stone": 5}},
		{"id": "hammer", "n": 1, "station": "", "cost": {"wood": 4, "stone": 3}},
		{"id": "sword_0", "n": 1, "station": "", "cost": {"wood": 5, "stone": 6}},
		{"id": "bow_0", "n": 1, "station": "", "cost": {"wood": 8, "fiber": 6}},
		{"id": "staff_0", "n": 1, "station": "", "cost": {"wood": 8, "stone": 4}},
		{"id": "arrow", "n": 10, "station": "", "cost": {"wood": 2, "stone": 1, "fiber": 1}},
		{"id": "potion_mana", "n": 1, "station": "", "cost": {"herb": 1, "fiber": 2}},
		{"id": "potion_hp", "n": 1, "station": "alchemy", "cost": {"herb": 4}},
		{"id": "potion_sta", "n": 1, "station": "alchemy", "cost": {"herb": 3, "fiber": 3}},
		{"id": "bomb", "n": 2, "station": "alchemy", "node": "bomb", "cost": {"stone": 4, "fiber": 3, "herb": 2}},
		{"id": "recall", "n": 1, "station": "alchemy", "node": "recall", "cost": {"herb": 2, "crystal": 1}},
		{"id": "phoenix", "n": 1, "station": "alchemy", "node": "phoenix", "cost": {"herb": 8, "crystal": 6}},
		{"id": "hook", "n": 1, "station": "workbench", "node": "hook", "cost": {"wood": 6, "fiber": 12, "iron": 3}},
		{"id": "armor_1", "n": 1, "station": "workbench", "cost": {"fiber": 16, "wood": 8}},
		{"id": "armor_2", "n": 1, "station": "forge", "cost": {"iron": 14, "fiber": 10}},
		{"id": "armor_3", "n": 1, "station": "forge", "cost": {"iron": 16, "crystal": 8}},
	]
	for line: String in ["sword", "bow", "staff"]:
		out.append({"id": line + "_1", "n": 1, "station": "workbench", "cost": {"wood": 16, "fiber": 10}})
		out.append({"id": line + "_2", "n": 1, "station": "forge", "cost": {"iron": 12, "wood": 12}})
		out.append({"id": line + "_3", "n": 1, "station": "forge", "cost": {"iron": 14, "crystal": 10}})
	return out


## Recipes a player can use: weapons of other classes and locked recipes are hidden.
static func for_player(p: Player) -> Array:
	return LIST.filter(func(r: Dictionary) -> bool:
		return Items.DB[r.id].get("cls", p.cls) == p.cls and (not r.has("node") or p.knows(r.node)))


static func find(id: String) -> Dictionary:
	for r: Dictionary in LIST:
		if r.id == id:
			return r
	return {}
