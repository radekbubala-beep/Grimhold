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


static func _gear(cls: String, _night: int) -> String:
	if randf() < 0.4:
		return Items.armor_id(cls, Items.ARMOR_SLOTS.pick_random(), 1)
	return "%s_1" % Items.lines_of(cls).pick_random()
