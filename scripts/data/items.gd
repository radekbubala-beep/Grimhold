class_name Items
## Every item in the prototype. Equipment never wears out (GDD ch. 5).

const RARITY_NAMES: Array[String] = ["Zwykły", "Niezwykły", "Rzadki", "Epicki", "Legendarny"]
const RARITY_COLORS: Array[Color] = [
	Color("b8b8b8"), Color("7fae5c"), Color("5b8fd6"), Color("a56be0"), Color("e0912f"),
]
const TIERS := 2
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
		"cone": 0.5, "push": 2.4, "names": ["Wyszczerbiony miecz", "Żelazny miecz", "Miecz strażnika", "Ostrze zmierzchu", "Pogromca klątwy"]},
	"waraxe": {"cls": "warrior", "hand": "one", "icon": "waraxe", "melee": 40.0, "pace": 0.66, "swing": 9.0, "reach": 2.8,
		"cone": 0.5, "push": 5.0, "names": ["Wyszczerbiony topór", "Hartowany topór", "Topór strażnika", "Topór zmierzchu", "Rozłupywacz klątw"]},
	"greatsword": {"cls": "warrior", "hand": "two", "icon": "greatsword", "melee": 64.0, "pace": 0.95, "swing": 14.0, "reach": 3.6,
		"cone": 0.2, "push": 7.0, "names": ["Ciężki miecz", "Hartowany dwuręcznik", "Wielki miecz strażnika", "Dwuręcznik zmierzchu", "Kat klątwy"]},
	"shield": {"cls": "warrior", "hand": "off", "icon": "shield",
		"names": ["Deskowa tarcza", "Tarcza z żelaznym okuciem", "Tarcza strażnika", "Tarcza zmierzchu", "Puklerz pierwszego strażnika"]},
	"bow": {"cls": "archer", "hand": "two", "icon": "bow", "names": ["Krótki łuk", "Łuk tropiciela", "Łuk strażnika", "Łuk zmierzchu", "Cięciwa losu"]},
	"staff": {"cls": "mage", "hand": "two", "icon": "staff", "names": ["Różdżka adepta", "Różdżka zaklinacza", "Kostur strażnika", "Kostur zmierzchu", "Berło otchłani"]},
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
const SLOT_NAMES := {"main": "Prawa ręka", "off": "Lewa ręka", "helm": "Głowa", "chest": "Korpus", "hands": "Dłonie",
	"legs": "Nogi i buty"}
const SHARE := {"helm": 0.15, "chest": 0.35, "hands": 0.12, "legs": 0.38}
const ARMOR_POWER: Array[float] = [0.05, 0.15, 0.20, 0.25, 0.30]
const ARMOR_HP: Array[float] = [8.0, 18.0, 23.0, 28.0, 33.0]
const SET_NAMES := ["Szary", "Zielony"]
# Each row follows ARMOR_SLOTS. Keep the original warrior ids for existing shortcuts.
const ARMOR_NAMES := {
	"warrior": [
		["Pikowany czepiec", "Przeszywanica", "Pikowane rękawice", "Pikowane nogawice i buty"],
		["Żelazny hełm", "Żelazny kirys", "Żelazne rękawice", "Żelazne nagolenniki i buty"]],
	"archer": [
		["Płócienny kaptur", "Lekki kaftan", "Rękawiczki strzelca", "Spodnie i trzewiki strzelca"],
		["Kaptur tropiciela", "Kaftan tropiciela", "Karwasze tropiciela", "Spodnie i buty tropiciela"]],
	"mage": [
		["Czapka adepta", "Szata adepta", "Owijki adepta", "Nogawice i ciżmy adepta"],
		["Kapelusz zaklinacza", "Szata zaklinacza", "Rękawice zaklinacza", "Nogawice i buty zaklinacza"]],
}
const DAWN_YIELD := 4
const MATERIALS := {
	"charcoal": ["Węgiel drzewny", "79727c", "Wypal drewno w piecu. Paliwo do wytopu żelaza."],
	"dawn_shard": ["Odłamek świtu", "ffca78", "Ocalony artefakt daje każdemu obrońcy 4 odłamki o świcie."],
	"cloth": ["Tkanina", "dbc8a0", "Płótno na podstawowe ubrania i podszycia."],
	"leather": ["Wyprawiona skóra", "c6814d", "Miękka skóra na lekkie ubrania i do utwardzania."],
	"hardened_leather": ["Utwardzona skóra", "955337", "Żywica usztywnia skórę na pancerz tropiciela."],
	"reinforced_cloth": ["Wzmocniona tkanina", "92aa77", "Gęsty splot na strój i łuk tropiciela."],
	"iron_bar": ["Sztabka żelaza", "adc6d4", "Metal na żelazny rynsztunek i narzędzia."],
	"magic_dust": ["Magiczny pył", "c695fa", "Zmielony kryształ do nasycania tkanin i różdżek."],
	"infused_cloth": ["Nasycona tkanina", "9583e6", "Płótno przesycone magią na szaty zaklinacza."],
}
const IRON_TOOLS := {
	"axe": ["Żelazna siekiera", "Ścinanie drzew +25%."],
	"pick": ["Żelazny kilof", "Wydobycie +25%."],
}


static func armor_id(cls: String, slot: String, tier: int) -> String:
	return ("" if cls == "warrior" else cls + "_") + "%s_%d" % [slot, tier]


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
		"iron": {"name": "Ruda żelaza", "kind": "mat", "stack": 50, "icon": "rock", "color": Color("c08a6a")},
		"herb": {"name": "Zioła", "kind": "mat", "stack": 50, "icon": "leaf", "color": Color("6fb07f")},
		"crystal": {"name": "Kryształ", "kind": "mat", "stack": 50, "icon": "crystal", "color": Color("a479e8")},
		"axe": {"name": "Kamienna siekiera", "kind": "tool", "stack": 1, "icon": "axe", "color": Color("d9d0bd"),
			"desc": "Ścina drzewa. Klawisz [2]."},
		"pick": {"name": "Kamienny kilof", "kind": "tool", "stack": 1, "icon": "pick", "color": Color("d9d0bd"),
			"desc": "Kruszy skały i rudę. Klawisz [3]."},
		"hammer": {"name": "Kamienny młotek", "kind": "tool", "stack": 1, "icon": "hammer", "color": Color("d9d0bd"),
			"desc": "Budowanie i naprawa (20% wytrzymałości). Klawisz [4]."},
		"potion_hp": {"name": "Mikstura życia", "kind": "use", "stack": 5, "icon": "flask",
			"color": Color("c8463c"), "heal": 35, "cooldown": 12.0, "desc": "Przywraca 35 życia. Kolejna dawka po 12 s."},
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
	for id: String in MATERIALS:
		var mat: Array = MATERIALS[id]
		db[id] = {"name": mat[0], "kind": "mat", "stack": 50, "icon": id, "color": Color(mat[1]), "desc": mat[2]}
	for tool: String in IRON_TOOLS:
		var id := "iron_" + tool
		db[id] = {"name": IRON_TOOLS[tool][0], "kind": "tool", "stack": 1, "icon": id,
			"rarity": 1, "color": RARITY_COLORS[1], "desc": IRON_TOOLS[tool][1]}
	for line: String in LINES:
		var l: Dictionary = LINES[line]
		for r in TIERS:
			db["%s_%d" % [line, r]] = {"name": l.names[r], "kind": "weapon", "cls": l.cls, "line": line, "hand": l.hand,
				"stack": 1, "icon": l.icon if r == 0 else "green_" + line, "rarity": r, "color": RARITY_COLORS[r], "desc": _weapon_desc(line, r)}
	for slot: String in ARMOR_SLOTS:
		for r in TIERS:
			var cut := armor_of(slot, r)
			var hp := hp_of(slot, r)
			for cls: String in ARMOR_NAMES:
				var id := armor_id(cls, slot, r)
				db[id] = {"name": ARMOR_NAMES[cls][r][ARMOR_SLOTS.find(slot)], "kind": "armor", "cls": cls,
					"slot": slot, "stack": 1, "icon": "kit_%s_%s_%d" % [cls, slot, r], "rarity": r,
					"color": RARITY_COLORS[r], "armor": cut, "hp": hp,
					"desc": "%s · obrażenia −%s%%, życie +%d." % [Classes.DB[cls].name, _pct(cut), hp]}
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
		return "%s. Blok zatrzymuje %d%% obrażeń. Blok w porę ogłusza zwykłych wrogów w zwarciu." % [hand, roundi(SHIELD_BLOCK[r] * 100.0)]
	var out: String = hand + "."
	if r == 1:
		out += " " + {"sword": "Ostrze z żelaza.", "bow": "Łęczysko z dębu.", "staff": "Dąb nasycony pyłem."}.get(line, "")
	if l.has("melee"):
		out += " Cios %d co %s s." % [roundi(l.melee * WEAPON_POWER[r]), String.num(l.pace, 2).replace(".", ",")]
	elif r > 0:
		out += " Obrażenia +%d%%." % roundi((WEAPON_POWER[r] - 1.0) * 100.0)
	return out
