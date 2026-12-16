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
		# Station equipment and supplies.
		{"id": "sword_0", "n": 1, "station": "forge", "cost": {"wood": 5, "stone": 6}},
		{"id": "bow_0", "n": 1, "station": "workbench", "cost": {"wood": 8, "fiber": 6}},
		{"id": "staff_0", "n": 1, "station": "workbench", "cost": {"wood": 8, "stone": 4}},
		{"id": "arrow", "n": 10, "station": "workbench", "cost": {"wood": 2, "stone": 1, "fiber": 1}},
		{"id": "potion_mana", "n": 1, "station": "alchemy", "cost": {"herb": 1, "fiber": 2}},
		{"id": "potion_hp", "n": 1, "station": "alchemy", "cost": {"herb": 4}},
		{"id": "potion_sta", "n": 1, "station": "alchemy", "cost": {"herb": 3, "fiber": 3}},
		{"id": "bomb", "n": 2, "station": "alchemy", "node": "bomb", "cost": {"stone": 4, "fiber": 3, "herb": 2}},
		{"id": "recall", "n": 1, "station": "alchemy", "node": "recall", "cost": {"herb": 2, "crystal": 1}},
		{"id": "phoenix", "n": 1, "station": "alchemy", "node": "phoenix", "cost": {"herb": 8, "crystal": 6}},
		{"id": "hook", "n": 1, "station": "workbench", "node": "hook", "cost": {"wood": 6, "fiber": 12, "iron": 3}},
	]
	# Warrior weapons; the greatsword takes more of everything, the shield is mostly wood.
	out.append({"id": "waraxe_0", "n": 1, "station": "forge", "cost": {"wood": 5, "stone": 6}})
	out.append({"id": "shield_0", "n": 1, "station": "workbench", "cost": {"wood": 8, "fiber": 3}})
	out.append({"id": "greatsword_0", "n": 1, "station": "forge", "cost": {"wood": 6, "stone": 10}})
	for line: String in Items.LINES:
		var k: float = {"greatsword": 1.5}.get(line, 1.0)
		var tiers: Array = [{"wood": 16, "fiber": 10}, {"iron": 12, "wood": 12}, {"iron": 14, "crystal": 10}]
		if line == "shield":
			tiers = [{"wood": 18, "fiber": 6}, {"iron": 10, "wood": 14}, {"iron": 12, "crystal": 8}]
		for r in 3:
			out.append({"id": "%s_%d" % [line, r + 1], "n": 1, "station": "workbench" if r == 0 else "forge", "cost": _scaled(tiers[r], k)})
	# Armour: a whole set costs about a quarter more than the one-piece armour did; each piece pays its share.
	var sets: Array = [["workbench", {"fiber": 14, "wood": 4}], ["workbench", {"fiber": 20, "wood": 10}],
		["forge", {"iron": 18, "fiber": 12}], ["forge", {"iron": 20, "crystal": 10}]]
	for slot: String in Items.ARMOR_SLOTS:
		for r in sets.size():
			out.append({"id": "%s_%d" % [slot, r], "n": 1, "station": sets[r][0], "cost": _scaled(sets[r][1], Items.SHARE[slot])})
	return out


static func _scaled(cost: Dictionary, k: float) -> Dictionary:
	var out := {}
	for id: String in cost:
		out[id] = maxi(1, roundi(cost[id] * k))
	return out


## Missing materials disable crafting but leave the recipe visible.
static func available(r: Dictionary, p: Player, sources: Array) -> bool:
	return visible_to(r, p) and ItemBox.can_pay(sources, r.cost)


static func visible_to(r: Dictionary, p: Player) -> bool:
	return not r.is_empty() and Items.DB.has(r.id) and Items.DB[r.id].get("cls", p.cls) == p.cls \
		and (not r.has("node") or p.knows(r.node)) and p.inv.station_near(r.station)


static func for_player(p: Player) -> Array:
	return LIST.filter(func(r: Dictionary) -> bool: return visible_to(r, p))


static func find(id: String) -> Dictionary:
	for r: Dictionary in LIST:
		if r.id == id:
			return r
	return {}
