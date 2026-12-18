class_name Bestiary
## Monsters. goal: heart = artifact first, hunter = players first, breaker = structures first.

static var DB: Dictionary = {
	"ghoul": {"name": "Ghul", "goal": "heart", "hp": 70, "dmg": 24, "build_mult": 0.8, "speed": 3.1, "range": 1.8, "windup": 0.5, "cd": 1.2,
		"radius": 0.4, "height": 1.8, "color": Color("77866a"), "eye": Color("d8e06a")},
	"stalker": {"name": "Wilk", "goal": "hunter", "hp": 36, "dmg": 16, "build_mult": 0.65, "speed": 5.0, "range": 1.7, "windup": 0.35, "cd": 1.0,
		"radius": 0.35, "height": 1.2, "color": Color("4b4650"), "eye": Color("ff5a4a")},
	"brute": {"name": "Taran", "goal": "breaker", "hp": 230, "dmg": 34, "build_mult": 1.65, "speed": 2.2, "range": 2.2, "windup": 0.8, "cd": 1.6,
		"radius": 0.7, "height": 2.5, "color": Color("6b5a4c"), "eye": Color("ffae4a")},
	"spitter": {"name": "Szkielet łucznik", "goal": "heart", "hp": 65, "dmg": 18, "speed": 2.8, "range": 14.0, "ranged": true, "windup": 0.6, "cd": 2.0,
		"radius": 0.4, "height": 1.8, "color": Color("e7d4a3"), "eye": Color("6ae4df")},
	"boss": {"name": "Rogaty Kolos", "goal": "heart", "hp": 1500, "dmg": 48, "build_mult": 1.5, "speed": 2.0, "range": 3.2, "windup": 1.1, "cd": 2.4,
		"aoe": 4.0, "radius": 1.2, "height": 4.2, "color": Color("4a3344"), "eye": Color("c87bff"), "boss": true},
}


static func hp_for(kind: String, night: int) -> int:
	if night <= 5:
		if kind in ["ghoul", "spitter"]:
			return (56 if kind == "ghoul" else 52) + 6 * (night - 1)
		if kind == "boss":
			return 500 + 200 * night
	return roundi(DB[kind].hp * (1.0 + 0.06 * mini(night - 1, 8) + 0.02 * sqrt(maxi(0, night - 9))))


static func dmg_mult(night: int) -> float:
	if night <= 7:
		return 0.50 + 0.13 * (night - 1)
	return 1.0 + 0.07 * mini(night - 1, 10) + 0.025 * sqrt(maxi(0, night - 11))
