class_name Recipes
## Instant crafting. `station` must stand within STATION_RANGE; chests within CHEST_RANGE feed the cost.

const STATION_RANGE := 5.0
const CHEST_RANGE := 12.0

static var LIST: Array = _build()


static func _build() -> Array:
	# By hand, from what lies on the ground.
	var out := [
		{"id": "axe", "n": 1, "station": "", "cost": {"wood": 4, "stone": 3}},
		{"id": "pick", "n": 1, "station": "", "cost": {"wood": 4, "stone": 4}},
		{"id": "hammer", "n": 1, "station": "", "cost": {"wood": 3, "stone": 2}},
		{"id": "sword_0", "n": 1, "station": "", "cost": {"wood": 3, "stone": 4}},
		{"id": "bow_0", "n": 1, "station": "", "cost": {"wood": 5, "fiber": 4}},
		{"id": "staff_0", "n": 1, "station": "", "cost": {"wood": 5, "stone": 2}},
		{"id": "potion_hp", "n": 1, "station": "alchemy", "cost": {"herb": 3}},
		{"id": "potion_sta", "n": 1, "station": "alchemy", "cost": {"herb": 2, "fiber": 2}},
		{"id": "armor_1", "n": 1, "station": "workbench", "cost": {"fiber": 10, "wood": 4}},
		{"id": "armor_2", "n": 1, "station": "forge", "cost": {"iron": 10, "fiber": 6}},
		{"id": "armor_3", "n": 1, "station": "forge", "cost": {"iron": 14, "crystal": 6}},
	]
	for line: String in ["sword", "bow", "staff"]:
		out.append({"id": line + "_1", "n": 1, "station": "workbench", "cost": {"wood": 10, "fiber": 6}})
		out.append({"id": line + "_2", "n": 1, "station": "forge", "cost": {"iron": 8, "wood": 8}})
		out.append({"id": line + "_3", "n": 1, "station": "forge", "cost": {"iron": 10, "crystal": 8}})
	return out


## Recipes a given class can use (other classes' weapons are hidden).
static func for_class(cls: String) -> Array:
	return LIST.filter(func(r: Dictionary) -> bool:
		return Items.DB[r.id].get("cls", cls) == cls)


static func find(id: String) -> Dictionary:
	for r: Dictionary in LIST:
		if r.id == id:
			return r
	return {}
