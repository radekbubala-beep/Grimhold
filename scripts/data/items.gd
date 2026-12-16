class_name Items
## Every item in the prototype. Equipment never wears out (GDD ch. 5).

const RARITY_NAMES: Array[String] = ["Zwykły", "Niezwykły", "Rzadki", "Epicki", "Legendarny"]
const RARITY_COLORS: Array[Color] = [
	Color("b8b8b8"), Color("7fae5c"), Color("5b8fd6"), Color("a56be0"), Color("e0912f"),
]
## Damage multiplier of a weapon per rarity.
const WEAPON_POWER: Array[float] = [1.0, 1.25, 1.55, 1.9, 2.3]

## Hands. A weapon is "one" (either hand the class allows), "two" (both hands) or "off" (the left hand only).
## HANDS says which weapon lines a class may put in each hand.
const HANDS := {
	"warrior": {"main": ["sword", "waraxe", "greatsword"], "off": ["shield", "waraxe"]},
	"archer": {"main": ["bow"], "off": []},
	"mage": {"main": ["staff"], "off": []},
}
## Weapon lines: class, hand, icon, names per rarity. Melee lines carry their own swing (see PlayerActions.melee):
## melee = damage, pace = seconds per swing, swing = stamina per swing, reach = metres, cone = how wide it cuts
## (dot product with the aim, lower is wider), push = knockback. Not a constant: the test range tunes it.
static var LINES := {
	"sword": {"cls": "warrior", "hand": "one", "icon": "sword", "melee": 36.0, "pace": 0.64, "swing": 8.0, "reach": 2.25,
		"cone": 0.5, "push": 2.4, "names": ["Wyszczerbiony miecz", "Hartowany miecz", "Miecz strażnika", "Ostrze zmierzchu", "Pogromca klątwy"]},
	"waraxe": {"cls": "warrior", "hand": "one", "icon": "waraxe", "melee": 40.0, "pace": 0.66, "swing": 9.0, "reach": 2.8,
		"cone": 0.5, "push": 5.0, "names": ["Wyszczerbiony topór", "Hartowany topór", "Topór strażnika", "Topór zmierzchu", "Rozłupywacz klątw"]},
	"greatsword": {"cls": "warrior", "hand": "two", "icon": "greatsword", "melee": 64.0, "pace": 0.95, "swing": 14.0, "reach": 3.6,
		"cone": 0.2, "push": 7.0, "names": ["Ciężki miecz", "Hartowany dwuręcznik", "Wielki miecz strażnika", "Dwuręcznik zmierzchu", "Kat klątwy"]},
	"shield": {"cls": "warrior", "hand": "off", "icon": "shield",
		"names": ["Deskowa tarcza", "Okuta tarcza", "Tarcza strażnika", "Tarcza zmierzchu", "Puklerz pierwszego strażnika"]},
	"bow": {"cls": "archer", "hand": "two", "icon": "bow", "names": ["Krótki łuk", "Łuk myśliwski", "Łuk strażnika", "Łuk zmierzchu", "Cięciwa losu"]},
	"staff": {"cls": "mage", "hand": "two", "icon": "staff", "names": ["Kij adepta", "Kostur runiczny", "Kostur strażnika", "Kostur zmierzchu", "Berło otchłani"]},
}
## Two weapons: each swing comes from the other hand, this much quicker than either weapon alone.
const DUAL_PACE := 0.75
## Share of a blocked blow that a shield stops, per rarity. Parrying with a weapon (no shield) stops PARRY and costs
## PARRY_COST times the stamina of a shield block.
const SHIELD_BLOCK: Array[float] = [0.8, 0.84, 0.87, 0.9, 0.92]
const PARRY := 0.5
const PARRY_COST := 1.5

## Armour: four pieces, each worn on its own. A piece gives only damage reduction and health. A full set gives
## ARMOR_POWER and ARMOR_HP of its tier, split between the pieces by SHARE; pieces of different tiers simply add up.
const ARMOR_SLOTS: Array[String] = ["helm", "chest", "hands", "legs"]
## Everything a player wears, in the order of the equipment slots on the [Tab] screen.
const GEAR_SLOTS: Array[String] = ["main", "off", "helm", "chest", "hands", "legs"]
const SLOT_NAMES := {"main": "Prawa ręka", "off": "Lewa ręka", "helm": "Hełm", "chest": "Napierśnik", "hands": "Rękawice",
	"legs": "Nogi i buty"}
const SHARE := {"helm": 0.15, "chest": 0.35, "hands": 0.12, "legs": 0.38}
const ARMOR_POWER: Array[float] = [0.05, 0.12, 0.22, 0.32, 0.42]
const ARMOR_HP: Array[float] = [8.0, 15.0, 25.0, 35.0, 50.0]
## Warrior only: all four pieces of one tier (from Skórzany up) stop this much more.
const SET_BONUS := 0.05
const SET_NAMES: Array[String] = ["Podróżny", "Skórzany", "Kolczy", "Zmierzchu", "Pierwszego strażnika"]
const ARMOR_NAMES := {
	"helm": ["Kaptur podróżny", "Skórzany kaptur", "Kolczy czepiec", "Hełm zmierzchu", "Koronowany hełm strażnika"],
	"chest": ["Kaftan podróżny", "Skórzany kaftan", "Kolczuga", "Napierśnik zmierzchu", "Napierśnik pierwszego strażnika"],
	"hands": ["Rękawice podróżne", "Skórzane rękawice", "Kolcze rękawice", "Rękawice zmierzchu", "Rękawice pierwszego strażnika"],
	"legs": ["Spodnie i buty podróżne", "Skórzane spodnie", "Kolcze nogawice", "Nagolenniki zmierzchu", "Nagolenniki pierwszego strażnika"],

}

static var DB: Dictionary = _build()


static func _build() -> Dictionary:
	var db := {
		"wood": {"name": "Drewno", "kind": "mat", "stack": 50, "icon": "log", "color": Color("a9794a")},
		"rawhide": {"name": "Surowa skóra", "kind": "mat", "stack": 50, "icon": "rawhide", "color": Color("c4885c"),
			"desc": "Z jeleni na skraju lasu i dzików w zagajnikach."},
		"hardwood": {"name": "Twarde drewno", "kind": "mat", "stack": 50, "icon": "hardwood", "color": Color("c5844f"),
			"desc": "Rdzeń rozłożystego dębu o złotozielonej koronie."},
		"resin": {"name": "Żywica", "kind": "mat", "stack": 50, "icon": "resin", "color": Color("f5ac37"),
			"desc": "Bursztynowe krople ze ściętych sosen i świerków."},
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
	for line: String in LINES:
		var l: Dictionary = LINES[line]
		for r in 5:
			db["%s_%d" % [line, r]] = {"name": l.names[r], "kind": "weapon", "cls": l.cls, "line": line, "hand": l.hand,
				"stack": 1, "icon": l.icon, "rarity": r, "color": RARITY_COLORS[r], "desc": _weapon_desc(line, r)}
	for slot: String in ARMOR_SLOTS:
		for r in 5:
			var cut := armor_of(slot, r)
			var hp := hp_of(slot, r)
			db["%s_%d" % [slot, r]] = {"name": ARMOR_NAMES[slot][r], "kind": "armor", "slot": slot, "stack": 1,
				"icon": "armor_%d" % r if slot == "chest" else slot, "rarity": r, "color": RARITY_COLORS[r],
				"armor": cut, "hp": hp, "desc": "Obrażenia −%s%%, życie +%d." % [_pct(cut), hp]}
	return db


static func get_name_of(id: String) -> String:
	return DB[id].name if DB.has(id) else id


static func stack_of(id: String) -> int:
	return DB[id].stack


static func rarity_of(id: String) -> int:
	return DB[id].get("rarity", 0) if DB.has(id) else 0


## Weapon lines for each hand of a class; none for a class without weapons yet (tests add such classes).
static func hands_of(cls: String) -> Dictionary:
	return HANDS.get(cls, {"main": [], "off": []})


## The first weapon line of a class (the one its starting weapon comes from), e.g. "warrior" -> "sword".
static func weapon_line(cls: String) -> String:
	var main: Array = hands_of(cls).main
	return main[0] if not main.is_empty() else ""


## Every weapon line a class can use.
static func lines_of(cls: String) -> Array:
	var out: Array = []
	for line: String in hands_of(cls).main + hands_of(cls).off:
		if line not in out:
			out.append(line)
	return out


static func line_of(id: String) -> String:
	return DB[id].get("line", "") if DB.has(id) else ""


## Damage reduction and health of one armour piece.
static func armor_of(slot: String, r: int) -> float:
	return ARMOR_POWER[r] * SHARE[slot]


static func hp_of(slot: String, r: int) -> int:
	# Assign the rounding remainder to the combined piece at every rarity.
	if slot == "legs":
		return int(ARMOR_HP[r]) - hp_of("helm", r) - hp_of("chest", r) - hp_of("hands", r)
	return roundi(ARMOR_HP[r] * SHARE[slot])


static func _pct(x: float) -> String:
	var p := x * 100.0
	return str(roundi(p)) if absf(p - roundf(p)) < 0.05 or p >= 10.0 else String.num(p, 1).replace(".", ",")


static func _weapon_desc(line: String, r: int) -> String:
	var l: Dictionary = LINES[line]
	var hand: String = {"one": "Jednoręczna", "two": "Oburęczna", "off": "Tylko lewa ręka"}[l.hand]
	if line == "shield":
		return "%s. Blok zatrzymuje %d%% obrażeń. Unieś tarczę tuż przed ciosem wręcz z przodu, by ogłuszyć wroga i uniknąć obrażeń. Nie działa na bossów." % [hand, roundi(SHIELD_BLOCK[r] * 100.0)]
	var out: String = hand + "."
	if l.has("melee"):
		out += " Cios %d co %s s." % [roundi(l.melee * WEAPON_POWER[r]), String.num(l.pace, 2).replace(".", ",")]
	elif r > 0:
		out += " Obrażenia +%d%%." % roundi((WEAPON_POWER[r] - 1.0) * 100.0)
	return out
