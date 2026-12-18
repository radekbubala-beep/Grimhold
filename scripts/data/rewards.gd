class_name Rewards
## Dawn reward: each player picks one of three. Deliberately too small to replace gathering (GDD ch. 5).
## No finished gear here. The heart grants crafting shards separately before the choice.

const SUPPLIES := [{"id": "wood", "n": 12}, {"id": "stone", "n": 10}, {"id": "fiber", "n": 8}, {"id": "iron", "n": 3}]
const SPECIALS := [{"id": "potion_hp", "n": 1}, {"id": "potion_sta", "n": 1}, {"id": "crystal", "n": 2}, {"id": "herb", "n": 4}]


static func roll(cls: String, _night: int) -> Array:
	var supplies: Array = SUPPLIES.duplicate()
	supplies.shuffle()
	var own := {"archer": {"id": "arrow", "n": 15}, "mage": {"id": "potion_mana", "n": 2}}
	var special: Dictionary = own[cls] if own.has(cls) and randf() < 0.4 else SPECIALS.pick_random()
	return [supplies[0], special, supplies[1]]
