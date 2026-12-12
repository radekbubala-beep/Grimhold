class_name Items
## Every item in the prototype. Equipment never wears out (GDD ch. 5).

const RARITY_NAMES: Array[String] = ["Zwykły", "Niezwykły", "Rzadki", "Epicki", "Legendarny"]
const RARITY_COLORS: Array[Color] = [
	Color("b9b3a6"), Color("7fae5c"), Color("5b8fd6"), Color("a56be0"), Color("e0912f"),
]
## Damage multiplier of a weapon / damage reduction of armour, per rarity.
const WEAPON_POWER: Array[float] = [1.0, 1.25, 1.55, 1.9, 2.3]
const ARMOR_POWER: Array[float] = [0.0, 0.12, 0.22, 0.32, 0.42]

static var DB: Dictionary = _build()


static func _build() -> Dictionary:
	var db := {
		"wood": {"name": "Drewno", "kind": "mat", "stack": 50, "icon": "log", "color": Color("a9794a")},
		"stone": {"name": "Kamień", "kind": "mat", "stack": 50, "icon": "rock", "color": Color("9a9c9e")},
		"fiber": {"name": "Włókno", "kind": "mat", "stack": 50, "icon": "leaf", "color": Color("a8b36a")},
		"iron": {"name": "Żelazo", "kind": "mat", "stack": 50, "icon": "ingot", "color": Color("c08a6a")},
		"herb": {"name": "Zioła", "kind": "mat", "stack": 50, "icon": "leaf", "color": Color("6fb07f")},
		"crystal": {"name": "Kryształ", "kind": "mat", "stack": 50, "icon": "crystal", "color": Color("a479e8")},
		"axe": {"name": "Kamienna siekiera", "kind": "tool", "stack": 1, "icon": "axe", "color": Color("d9d0bd"),
			"desc": "Ścina drzewa. Klawisz [2]."},
		"pick": {"name": "Kamienny kilof", "kind": "tool", "stack": 1, "icon": "pick", "color": Color("d9d0bd"),
			"desc": "Kruszy skały i rudę. Klawisz [3]."},
		"hammer": {"name": "Młotek", "kind": "tool", "stack": 1, "icon": "hammer", "color": Color("d9d0bd"),
			"desc": "Stawia i naprawia budowle. Klawisz [4]."},
		"potion_hp": {"name": "Mikstura życia", "kind": "use", "stack": 5, "icon": "flask",
			"color": Color("c8463c"), "heal": 60, "desc": "Przywraca 60 życia."},
		"potion_sta": {"name": "Eliksir wigoru", "kind": "use", "stack": 5, "icon": "flask",
			"color": Color("d9b23f"), "vigor": true, "desc": "Odnawia całą kondycję i manę."},
		"arrow": {"name": "Strzała", "kind": "ammo", "cls": "archer", "stack": 50, "icon": "arrow", "color": Color("d8ccb0"),
			"desc": "Amunicja do łuku."},
		"potion_mana": {"name": "Mikstura many", "kind": "use", "cls": "mage", "stack": 10, "icon": "flask",
			"color": Color("4c7fc9"), "mana": 60, "desc": "Przywraca 60 many. Klawisz [C]."},
		"bomb": {"name": "Bomba ogniowa", "kind": "throw", "stack": 10, "icon": "bomb", "color": Color("ff8a3c"),
			"desc": "Rzut: klawisz [6]."},
		"hook": {"name": "Hak z liną", "kind": "tool", "stack": 1, "icon": "hook", "color": Color("c9c2b0"),
			"desc": "Przyciąga cię do celu. Klawisz [7]."},
		"recall": {"name": "Kamień powrotu", "kind": "use", "stack": 5, "icon": "recall", "color": Color("8fd0ff"),
			"recall": true, "desc": "Przenosi do artefaktu. Prawy przycisk."},
		"phoenix": {"name": "Pióro feniksa", "kind": "charm", "stack": 1, "icon": "feather", "color": Color("ffb35a"),
			"desc": "Noszone ratuje przed śmiercią."},
	}
	var lines := {
		"sword": ["warrior", "sword", ["Wyszczerbiony miecz", "Hartowany miecz", "Miecz strażnika", "Ostrze zmierzchu", "Pogromca klątwy"]],
		"bow": ["archer", "bow", ["Krótki łuk", "Łuk myśliwski", "Łuk strażnika", "Łuk zmierzchu", "Cięciwa losu"]],
		"staff": ["mage", "staff", ["Kij adepta", "Kostur runiczny", "Kostur strażnika", "Kostur zmierzchu", "Berło otchłani"]],
	}
	for line: String in lines:
		for r in 5:
			db["%s_%d" % [line, r]] = {"name": lines[line][2][r], "kind": "weapon", "cls": lines[line][0],
				"stack": 1, "icon": lines[line][1], "rarity": r, "color": RARITY_COLORS[r],
				"desc": "Obrażenia +%d%%." % roundi((WEAPON_POWER[r] - 1.0) * 100.0) if r > 0 else ""}
	var armors := ["Podróżny strój", "Skórzany pancerz", "Kolczuga", "Zbroja zmierzchu", "Zbroja pierwszego strażnika"]
	for r in 5:
		db["armor_%d" % r] = {"name": armors[r], "kind": "armor", "stack": 1, "icon": "armor_%d" % r, "rarity": r,
			"color": RARITY_COLORS[r], "desc": "Otrzymywane obrażenia −%d%%." % roundi(ARMOR_POWER[r] * 100.0) if r > 0 else ""}
	return db


static func get_name_of(id: String) -> String:
	return DB[id].name if DB.has(id) else id


static func stack_of(id: String) -> int:
	return DB[id].stack


static func rarity_of(id: String) -> int:
	return DB[id].get("rarity", 0) if DB.has(id) else 0


## Weapon line used by a class, e.g. "warrior" -> "sword".
static func weapon_line(cls: String) -> String:
	return {"warrior": "sword", "archer": "bow", "mage": "staff"}[cls]
