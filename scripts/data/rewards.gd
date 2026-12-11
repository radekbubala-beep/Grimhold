class_name Rewards
## Dawn reward: each player picks one of three. Deliberately too small to replace gathering (GDD ch. 5).


static func roll(cls: String, night: int) -> Array:
	var supplies: Dictionary = [
		{"id": "wood", "n": 20}, {"id": "stone", "n": 18}, {"id": "fiber", "n": 14}, {"id": "iron", "n": 6},
	].pick_random()
	var special: Dictionary = [
		{"id": "potion_hp", "n": 2}, {"id": "potion_sta", "n": 2}, {"id": "crystal", "n": 3}, {"id": "herb", "n": 8},
	].pick_random()
	return [supplies, special, {"id": _gear(cls, night), "n": 1}]


## Rarity drifts upwards with the nights survived.
static func _gear(cls: String, night: int) -> String:
	var r := 1
	var luck := randf() + night * 0.06
	if luck > 0.75:
		r = 2
	if luck > 1.1:
		r = 3
	if luck > 1.45:
		r = 4
	var line := "armor" if randf() < 0.4 else Items.weapon_line(cls)
	return "%s_%d" % [line, r]
