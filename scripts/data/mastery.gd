class_name Mastery
## Class mastery trees. Each mastery level after the first gives one point. A class has two subclasses and a player walks
## only one of them; starting over is free between runs. Nodes are abilities (ids from Classes.ABIL) or perks, both new
## mechanics rather than percentages.

## Place of the five nodes of a subclass on the screen: the first node, a pair to choose from, then the two above.
const SHAPE: Array[Vector2] = [Vector2(0, -135), Vector2(-115, -285), Vector2(115, -285), Vector2(0, -435), Vector2(0, -585)]

## nodes: [first, left, right, third, last]
static var PATHS: Dictionary = {
	"warrior": [
		{"id": "guardian", "name": "Strażnik", "icon": "shield", "color": Color("6f93b8"), "role": "Tank",
			"desc": "Bierze na siebie całą noc. Ściąga potwory, odbija ciosy i osłania drużynę tarczą.",
			"nodes": ["warcry", "riposte", "unbroken", "slam", "bulwark"]},
		{"id": "berserker", "name": "Berserker", "icon": "skull", "color": Color("d0553c"), "role": "Obrażenia z bliska",
			"desc": "Im więcej zabija, tym trudniej go zatrzymać. Leczy się krwią, ale w szale sam mocniej obrywa.",
			"nodes": ["whirl", "leech", "execute", "frenzy", "slaughter"]},
	],
	"archer": [
		{"id": "sniper", "name": "Snajper", "icon": "target", "color": Color("c2b25a"), "role": "Pojedynczy cel",
			"desc": "Jeden strzał, jeden trup. Celuje w głowę, oznacza najgroźniejszych i przebija całe szeregi.",
			"nodes": ["pierce", "weakspot", "backstep", "mark", "steady"]},
		{"id": "trapper", "name": "Tropiciel", "icon": "trap", "color": Color("7fae5c"), "role": "Pułapki i ogień",
			"desc": "Przygotowuje pole walki. Więzi hordy w sidłach, podpala je i odzyskuje strzały.",
			"nodes": ["snare", "scavenge", "nets", "firearrow", "hail"]},
	],
	"mage": [
		{"id": "destroyer", "name": "Niszczyciel", "icon": "flame", "color": Color("e0803a"), "role": "Obrażenia obszarowe",
			"desc": "Zostawia po sobie spaloną ziemię. Podpala, wysadza i ściąga meteory.",
			"nodes": ["chain", "embers", "combust", "meteor", "rain"]},
		{"id": "cryomancer", "name": "Kriomanta", "icon": "frost", "color": Color("7fc4e8"), "role": "Kontrola pola bitwy",
			"desc": "Nikt do niego nie dobiegnie. Spowalnia hordy zamiecią, zamraża je i rozbija w lodzie.",
			"nodes": ["blizzard", "permafrost", "shatter", "icetomb", "stormeye"]},
	],
}

const PERKS: Dictionary = {
	"riposte": {"name": "Odbicie", "icon": "shield", "desc": "Blok tarczą odbija 20 obrażeń i ogłusza na 0,6 s także przytrzymanym blokiem. Tylko ciosy wręcz zwykłych wrogów."},
	"unbroken": {"name": "Niezłomny", "icon": "heart", "desc": "Raz na dobę śmiertelny cios zostawia cię przy życiu i przez 3 sekundy nic cię nie zrani."},
	"bulwark": {"name": "Mur tarcz", "icon": "wall", "desc": "Blokujesz ciosy ze wszystkich stron. Sojusznicy do 5 m od ciebie dostają wtedy połowę obrażeń."},
	"leech": {"name": "Krwiopijca", "icon": "blood", "desc": "Każdy zabity przez ciebie potwór leczy cię o 10 życia."},
	"execute": {"name": "Egzekucja", "icon": "axe", "desc": "Cios mieczem od razu zabija potwora, któremu została mniej niż jedna czwarta życia. Nie działa na bossa."},
	"slaughter": {"name": "Rzeź", "icon": "skull", "desc": "Każde zabicie odnawia Szarżę, a trwający Szał krwi wydłuża o sekundę."},
	"weakspot": {"name": "Słaby punkt", "icon": "target", "desc": "Strzała w głowę zadaje podwójne obrażenia."},
	"steady": {"name": "Pewna ręka", "icon": "bow", "desc": "Przytrzymaj napiętą cięciwę jeszcze sekundę, a strzała przebije wszystkie potwory na swojej drodze."},
	"scavenge": {"name": "Odzysk", "icon": "arrow", "desc": "Mniej więcej co druga celna strzała wraca do plecaka."},
	"nets": {"name": "Wnyki", "icon": "spikes", "desc": "Sidła unieruchamiają wszystkie potwory w promieniu 3 m, a nie tylko pierwszego."},
	"hail": {"name": "Płonący grad", "icon": "multishot", "desc": "Wielostrzał podpala każdego trafionego potwora."},
	"embers": {"name": "Żar", "icon": "torch", "desc": "Kula ognia zostawia na 4 sekundy płonącą ziemię."},
	"combust": {"name": "Zapłon", "icon": "bomb", "desc": "Płonący potwór po śmierci wybucha i podpala sąsiadów."},
	"rain": {"name": "Deszcz meteorów", "icon": "meteor", "desc": "Za pierwszym meteorem spadają obok dwa mniejsze."},
	"permafrost": {"name": "Wieczna zmarzlina", "icon": "frost", "desc": "Lodowa nova przymraża potwory do ziemi na 2 sekundy."},
	"shatter": {"name": "Roztrzaskanie", "icon": "crystal", "desc": "Pocisk magii zadaje podwójne obrażenia spowolnionym, unieruchomionym i ogłuszonym potworom."},
	"stormeye": {"name": "Oko zamieci", "icon": "blizzard", "desc": "Zamieć nie stoi w miejscu, tylko otacza cię i idzie razem z tobą."},
	# Kept for the support role planned for later; no class has them now (with the abilities healring and barrier).
	"wellspring": {"name": "Źródło", "icon": "flask", "desc": "W kręgu leczenia szybciej wraca mana i kondycja całej drużyny."},
	"sanctuary": {"name": "Azyl", "icon": "shrine", "desc": "Krąg leczenia podnosi powalonych i wypycha z siebie potwory."},
}


## Ability or perk behind a node.
static func info(id: String) -> Dictionary:
	return Classes.ABIL[id] if Classes.ABIL.has(id) else PERKS[id]


static func path_nodes(cls: String, i: int) -> Array:
	return PATHS[cls][i].nodes


static func all_nodes(cls: String) -> Array:
	return path_nodes(cls, 0) + path_nodes(cls, 1)


## Which subclass a node belongs to.
static func path_of(cls: String, id: String) -> int:
	return 0 if id in path_nodes(cls, 0) else 1


## The subclass a player walks, -1 = none yet.
static func chosen(cls: String, owned: Array) -> int:
	return -1 if owned.is_empty() else path_of(cls, owned[0])


## The subclass once chosen, until then the class.
static func title(cls: String, owned: Array) -> String:
	var i := chosen(cls, owned)
	return Classes.DB[cls].name if i < 0 else PATHS[cls][i].name


## Any one of these must be owned first; empty for the first node.
static func requires(cls: String, id: String) -> Array:
	var n := path_nodes(cls, path_of(cls, id))
	match n.find(id):
		0: return []
		1, 2: return [n[0]]
		3: return [n[1], n[2]]
	return [n[3]]


static func reachable(cls: String, id: String, owned: Array) -> bool:
	if id in owned or id not in all_nodes(cls):
		return false
	var mine := chosen(cls, owned)
	if mine >= 0 and path_of(cls, id) != mine:
		return false
	var req := requires(cls, id)
	return req.is_empty() or req.any(func(r: String) -> bool: return r in owned)


## Drops everything a player could not have bought in this order (old saves, network).
static func valid(cls: String, wanted: Array, limit := 99) -> Array:
	var out := []
	for id: Variant in wanted:
		if id is String and out.size() < limit and reachable(cls, id, out):
			out.append(id)
	return out


static func points(level: int) -> int:
	return maxi(0, level - 1)
