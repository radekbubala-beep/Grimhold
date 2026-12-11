class_name Bestiary
## Greybox monsters. goal: heart = artifact first, hunter = players first, breaker = structures first.

static var DB: Dictionary = {
	"ghoul": {"name": "Ghul", "goal": "heart", "hp": 45, "dmg": 9, "speed": 2.7, "range": 1.7, "windup": 0.5, "cd": 1.3,
		"radius": 0.4, "height": 1.8, "color": Color("5d6a58"), "eye": Color("d8e06a")},
	"stalker": {"name": "Łowca", "goal": "hunter", "hp": 28, "dmg": 7, "speed": 4.5, "range": 1.6, "windup": 0.35, "cd": 1.0,
		"radius": 0.35, "height": 1.2, "color": Color("4b4650"), "eye": Color("ff5a4a")},
	"brute": {"name": "Taran", "goal": "breaker", "hp": 160, "dmg": 20, "build_mult": 2.0, "speed": 1.8, "range": 2.1, "windup": 0.9, "cd": 1.8,
		"radius": 0.7, "height": 2.5, "color": Color("6b5a4c"), "eye": Color("ffae4a")},
	"spitter": {"name": "Plujec", "goal": "heart", "hp": 34, "dmg": 10, "speed": 2.4, "range": 13.0, "ranged": true, "windup": 0.7, "cd": 2.4,
		"radius": 0.4, "height": 1.5, "color": Color("53705e"), "eye": Color("7dff9a")},
	"boss": {"name": "Rogaty Kolos", "goal": "heart", "hp": 900, "dmg": 34, "build_mult": 2.0, "speed": 2.0, "range": 3.2, "windup": 1.1, "cd": 2.4,
		"aoe": 4.0, "radius": 1.2, "height": 4.2, "color": Color("4a3344"), "eye": Color("c87bff"), "boss": true},
}


static func hp_for(kind: String, night: int) -> int:
	return roundi(DB[kind].hp * (1.0 + 0.12 * (night - 1)))


static func dmg_mult(night: int) -> float:
	return 1.0 + 0.08 * (night - 1)
