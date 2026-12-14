class_name Classes
## The three prototype classes. `pool` lists every ability: the others are nodes of the class mastery tree (see Mastery), the
## first one comes with the first node bought. A new player starts with no ability at all. A player brings at most
## ABILITY_SLOTS of them.

## Order on every class list. The screens hold 12 classes without scrolling; a new one needs no change there.
## Not a constant, so tests can add classes.
static var ORDER: Array[String] = ["warrior", "archer", "mage"]
const ABILITY_SLOTS := 3

static var DB: Dictionary = {
	"warrior": {
		"name": "Wojownik", "tag": "Trzyma linię tam, gdzie mur już nie trzyma.",
		"icon": "sword", "color": Color("b5503c"), "hp": 200, "mana": 0, "speed": 5.0, "tough": 0.2, "block": 9,
		"primary": "Cios bronią", "secondary": "Blok tarczą albo parowanie",
		"bars": {"Życie": 1.0, "Obrażenia": 0.8, "Zasięg": 0.15},
		"level": "Łatwa",
		"pool": ["charge", "warcry", "slam", "whirl", "frenzy"],
	},
	"archer": {
		"name": "Łucznik", "tag": "Im dłużej napina cięciwę, tym krótsza noc.",
		"icon": "bow", "color": Color("7c9a52"), "hp": 100, "mana": 0, "speed": 4.9,
		"primary": "Naciągany strzał", "secondary": "Celowanie",
		"level": "Trudniejsza: robi strzały",
		"bars": {"Życie": 0.55, "Obrażenia": 0.75, "Zasięg": 1.0},
		"pool": ["multishot", "pierce", "backstep", "mark", "snare", "firearrow"],
	},
	"mage": {
		"name": "Mag", "tag": "Zmienia pole bitwy. Nie lubi, gdy ktoś podchodzi blisko.",
		"icon": "staff", "color": Color("5f82c9"), "hp": 85, "mana": 100, "regen": 1.8, "speed": 4.6,
		"primary": "Pocisk magii", "secondary": "Kula ognia",
		"level": "Trudna: robi mikstury many",
		"bars": {"Życie": 0.45, "Obrażenia": 1.0, "Zasięg": 0.8},
		"pool": ["nova", "chain", "meteor", "blizzard", "icetomb"],
	},
}

## Class extras: tough = part of damage ignored, block = stamina a shield block costs (a warrior's swing comes from the
## weapon in hand, see Items.LINES),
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
	"frenzy": {"name": "Szał krwi", "icon": "sword", "cd": 24.0, "sta": 10, "desc": "Przez 8 s tniesz dwa razy szybciej i bez kondycji, ale ciosy wrogów bolą o 30% mocniej."},
	"pierce": {"name": "Strzał przebijający", "icon": "pierce", "arrows": 1, "cd": 8.0, "sta": 18, "desc": "Ciężka strzała przechodzi przez wszystkie potwory."},
	"mark": {"name": "Znamię", "icon": "target", "cd": 14.0, "sta": 10, "desc": "Przez 8 s wskazany potwór dostaje od całej drużyny o połowę więcej obrażeń."},
	"nova": {"name": "Lodowa nova", "icon": "frost", "cd": 10.0, "mana": 25, "desc": "Rani i spowalnia wrogów wokół."},
	"chain": {"name": "Łańcuch błyskawic", "icon": "bolt", "cd": 8.0, "mana": 25, "desc": "Przeskakuje między pięcioma wrogami."},
	# healring and barrier wait for the support role; no class has them now.
	"healring": {"name": "Krąg leczenia", "icon": "heal", "cd": 20.0, "mana": 35, "desc": "Leczy sojuszników w kręgu przez 5 s."},
	"barrier": {"name": "Bariera", "icon": "barrier", "cd": 24.0, "mana": 30, "desc": "Przez 10 s tarcza magii pochłania 60 obrażeń każdemu sojusznikowi do 8 m."},
	"blizzard": {"name": "Zamieć", "icon": "blizzard", "cd": 18.0, "mana": 35, "desc": "Przez 7 s śnieżyca w promieniu 5 m rani i spowalnia potwory we wskazanym miejscu."},
	"icetomb": {"name": "Lodowy grobowiec", "icon": "icetomb", "cd": 16.0, "mana": 30, "desc": "Zamraża na 4 s wskazanego potwora i stojących tuż obok niego."},
	"meteor": {"name": "Meteor", "icon": "meteor", "cd": 24.0, "mana": 45, "desc": "Po chwili spada we wskazane miejsce."},
}


## perks: nodes of the mastery tree the player owns. Nothing at the start; the first node also teaches the class's first
## ability (Szarża, Wielostrzał, Lodowa nova).
static func unlocked(cls: String, perks: Array) -> Array:
	var own := perks.filter(func(id: Variant) -> bool: return id in Mastery.all_nodes(cls))
	if own.is_empty():
		return []
	return DB[cls].pool.slice(0, 1) + own.filter(func(id: Variant) -> bool: return id in DB[cls].pool)


static func default_abilities(cls: String, perks: Array) -> Array:
	return unlocked(cls, perks).slice(0, ABILITY_SLOTS)


## Cleans a loadout coming from the network.
static func valid_abilities(cls: String, wanted: Array, perks: Array) -> Array:
	var out := []
	var known := unlocked(cls, perks)
	for a: Variant in wanted:
		if a in known and a not in out and out.size() < ABILITY_SLOTS:
			out.append(a)
	for a: String in known:
		if out.size() < ABILITY_SLOTS and a not in out:
			out.append(a)
	return out
