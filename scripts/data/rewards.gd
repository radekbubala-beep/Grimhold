class_name Rewards
## Dawn reward: each player picks one of three. Deliberately too small to replace gathering (GDD ch. 5).


static func roll(cls: String, night: int) -> Array:
	var supplies: Dictionary = [
		{"id": "wood", "n": 12}, {"id": "stone", "n": 10}, {"id": "fiber", "n": 8}, {"id": "iron", "n": 3},
	].pick_random()
	var own := {"archer": {"id": "arrow", "n": 15}, "mage": {"id": "potion_mana", "n": 2}}
	var special: Dictionary = own[cls] if own.has(cls) and randf() < 0.4 else [
		{"id": "potion_hp", "n": 1}, {"id": "potion_sta", "n": 1}, {"id": "crystal", "n": 2}, {"id": "herb", "n": 4},
	].pick_random()
	return [supplies, special, {"id": _gear(cls, night), "n": 1}]


## Rarity drifts upwards with the nights survived.
static func _gear(cls: String, night: int) -> String:
	var r := 1
	var luck := randf() + night * 0.06
	if luck > 0.9:
		r = 2
	if luck > 1.2:
		r = 3
	if luck > 1.5:
		r = 4
	var line: String = Items.ARMOR_SLOTS.pick_random() if randf() < 0.4 else Items.lines_of(cls).pick_random()
	return "%s_%d" % [line, r]
