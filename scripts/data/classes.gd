class_name Classes
## The three prototype classes. `pool` lists abilities in the order class mastery unlocks them (see Progress);
## a player brings at most ABILITY_SLOTS of them.

const ORDER: Array[String] = ["warrior", "archer", "mage"]
const ABILITY_SLOTS := 3

static var DB: Dictionary = {
	"warrior": {
		"name": "Wojownik", "tag": "Trzyma linię tam, gdzie mur już nie trzyma.",
		"icon": "sword", "color": Color("b5503c"), "hp": 200, "mana": 0, "speed": 5.0, "tough": 0.2, "melee": 36, "swing": 8, "block": 9, "reach": 3.0, "pace": 0.55,
		"primary": "Cięcie mieczem", "secondary": "Blok tarczą",
		"bars": {"Życie": 1.0, "Obrażenia": 0.8, "Zasięg": 0.15},
		"level": "Łatwa",
		"pool": ["charge", "whirl", "warcry", "slam"],
	},
	"archer": {
		"name": "Łucznik", "tag": "Im dłużej napina cięciwę, tym krótsza noc.",
		"icon": "bow", "color": Color("7c9a52"), "hp": 100, "mana": 0, "speed": 4.9,
		"primary": "Naciągany strzał", "secondary": "Celowanie",
		"level": "Trudniejsza: robi strzały",
		"bars": {"Życie": 0.55, "Obrażenia": 0.75, "Zasięg": 1.0},
		"pool": ["multishot", "firearrow", "backstep", "snare"],
	},
	"mage": {
		"name": "Mag", "tag": "Zmienia pole bitwy. Nie lubi, gdy ktoś podchodzi blisko.",
		"icon": "staff", "color": Color("5f82c9"), "hp": 85, "mana": 100, "regen": 1.8, "speed": 4.6,
		"primary": "Pocisk magii", "secondary": "Kula ognia",
		"level": "Trudna: robi mikstury many",
		"bars": {"Życie": 0.45, "Obrażenia": 1.0, "Zasięg": 0.8},
		"pool": ["nova", "chain", "healring", "meteor"],
	},
}

## Class extras: tough = part of damage ignored, melee / reach / pace = damage, metres and seconds of a swing, swing / block = stamina they cost,
## regen = mana per second (low on purpose: a mage lives off mana potions).
## cost: "sta" = stamina, "mana" = mana.
static var ABIL: Dictionary = {
	"charge": {"name": "Szarża", "icon": "charge", "cd": 10.0, "sta": 20, "desc": "Rzuca się naprzód, raniąc i odrzucając wrogów."},
	"whirl": {"name": "Wir ostrza", "icon": "whirl", "cd": 8.0, "sta": 25, "desc": "Cięcie dookoła siebie."},
	"warcry": {"name": "Okrzyk bojowy", "icon": "shout", "cd": 20.0, "sta": 10, "desc": "Ściąga wrogów na siebie; przez 6 s obrażenia −40%."},
	"slam": {"name": "Wstrząs", "icon": "slam", "cd": 14.0, "sta": 25, "desc": "Uderza w ziemię i ogłusza wrogów na 2 s."},
	"multishot": {"name": "Wielostrzał", "icon": "multishot", "arrows": 3, "cd": 9.0, "sta": 18, "desc": "Wachlarz pięciu strzał."},
	"firearrow": {"name": "Ognista strzała", "icon": "flame", "arrows": 1, "cd": 12.0, "sta": 15, "desc": "Wybucha i podpala wrogów."},
	"backstep": {"name": "Odskok", "icon": "dash", "cd": 6.0, "sta": 15, "desc": "Szybki skok w tył."},
	"snare": {"name": "Sidła", "icon": "trap", "cd": 12.0, "sta": 15, "desc": "Pułapka unieruchamia pierwszego wroga na 4 s."},
	"nova": {"name": "Lodowa nova", "icon": "frost", "cd": 10.0, "mana": 25, "desc": "Rani i spowalnia wrogów wokół."},
	"chain": {"name": "Łańcuch błyskawic", "icon": "bolt", "cd": 8.0, "mana": 25, "desc": "Przeskakuje między pięcioma wrogami."},
	"healring": {"name": "Krąg leczenia", "icon": "heal", "cd": 20.0, "mana": 35, "desc": "Leczy sojuszników w kręgu przez 5 s."},
	"meteor": {"name": "Meteor", "icon": "meteor", "cd": 24.0, "mana": 45, "desc": "Po chwili spada we wskazane miejsce."},
}


static func unlocked(cls: String, level := 99) -> Array:
	return DB[cls].pool.slice(0, maxi(1, level))


static func default_abilities(cls: String, level := 99) -> Array:
	return unlocked(cls, level).slice(0, ABILITY_SLOTS)


## Cleans a loadout coming from the network.
static func valid_abilities(cls: String, wanted: Array, level := 99) -> Array:
	var out := []
	var known := unlocked(cls, level)
	for a: Variant in wanted:
		if a in known and a not in out and out.size() < ABILITY_SLOTS:
			out.append(a)
	for a: String in known:
		if out.size() < ABILITY_SLOTS and a not in out:
			out.append(a)
	return out
