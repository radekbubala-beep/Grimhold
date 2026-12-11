class_name Progress
## What an account unlocks between runs: class mastery points (spent in Mastery trees) and the tree bought with "popiół dusz".
## Nothing here is a percentage bonus. Every unlock is a new ability, building, item or action.

## Mastery points needed for level 1, 2, 3... Every level after the first gives one point.
const MASTERY: Array[int] = [0, 120, 350, 750, 1300, 2000]
const KILL_POINTS := {"ghoul": 2, "stalker": 2, "spitter": 3, "brute": 6, "boss": 40}

const BRANCHES: Array[String] = ["Twierdza", "Rzemiosło", "Klątwa"]
const BRANCH_COLORS: Array[Color] = [Color("c98a4b"), Color("7fae5c"), Color("a06be0")]
const ROOT := "root"

## req: owning any one of these is enough. at: place on the tree screen, root = (0, 0), up is negative.
const TREE: Dictionary = {
	"slit": {"name": "Strzelnica", "branch": 0, "cost": 20, "req": [ROOT], "icon": "slit", "at": Vector2(-380, -150),
		"kind": "Nowa budowla", "desc": "Ściana z otworem. Strzelasz przez nią z łuku, kostura i balisty, a potwory przez nią nie przejdą."},
	"tar": {"name": "Dół ze smołą", "branch": 0, "cost": 45, "req": ["slit"], "icon": "tar", "at": Vector2(-490, -330),
		"kind": "Nowa budowla", "desc": "Smoła spowalnia potwory. Podpal ją ognistą strzałą, kulą ognia, meteorem albo bombą, a zapłonie pod ich nogami. Wystarcza na trzy podpalenia."},
	"bell": {"name": "Dzwon strażniczy", "branch": 0, "cost": 45, "req": ["slit"], "icon": "bell", "at": Vector2(-270, -330),
		"kind": "Nowa budowla", "desc": "Uderz w dzwon [E], a wszystkie potwory w pobliżu zamrą na 3 sekundy. Potem musi wybrzmieć."},
	"ballista": {"name": "Balista", "branch": 0, "cost": 100, "req": ["tar", "bell"], "icon": "ballista", "at": Vector2(-380, -510),
		"kind": "Nowa budowla", "desc": "Stań za nią i wystrzel [E]. Bełt przebija wszystkie potwory na swojej drodze."},
	"bomb": {"name": "Bomba ogniowa", "branch": 1, "cost": 20, "req": [ROOT], "icon": "bomb", "at": Vector2(0, -190),
		"kind": "Nowy przedmiot", "desc": "Rzucasz ją klawiszem [6]. Wybucha, podpala potwory i smołę. Robisz ją w alchemii."},
	"hook": {"name": "Hak z liną", "branch": 1, "cost": 50, "req": ["bomb"], "icon": "hook", "at": Vector2(-95, -360),
		"kind": "Nowy przedmiot", "desc": "Klawiszem [7] przyciągasz się do ściany, skały lub drzewa. Robisz go w warsztacie."},
	"recall": {"name": "Kamień powrotu", "branch": 1, "cost": 40, "req": ["bomb"], "icon": "recall", "at": Vector2(95, -360),
		"kind": "Nowy przedmiot", "desc": "Użyty przenosi cię prosto do artefaktu, skądkolwiek jesteś. Robisz go w alchemii."},
	"phoenix": {"name": "Pióro feniksa", "branch": 1, "cost": 110, "req": ["hook", "recall"], "icon": "feather", "at": Vector2(0, -530),
		"kind": "Nowy przedmiot", "desc": "Kto nosi je w plecaku, po śmiertelnym ciosie wstaje z połową życia. Pióro spala się. Robisz je w alchemii."},
	"shrine": {"name": "Kapliczka", "branch": 2, "cost": 25, "req": [ROOT], "icon": "shrine", "at": Vector2(380, -150),
		"kind": "Nowa budowla", "desc": "Powoli leczy każdego gracza, który stoi w jej blasku."},
	"frost": {"name": "Totem mrozu", "branch": 2, "cost": 50, "req": ["shrine"], "icon": "frost", "at": Vector2(270, -330),
		"kind": "Nowa budowla", "desc": "Spowalnia wszystkie potwory, które podejdą blisko."},
	"wrath": {"name": "Gniew artefaktu", "branch": 2, "cost": 55, "req": ["shrine"], "icon": "heart", "at": Vector2(490, -330),
		"kind": "Nowa mechanika", "desc": "Nocą możesz nakarmić artefakt trzema kryształami [E]. Fala klątwy rani i odrzuca potwory."},
	"portal": {"name": "Portal", "branch": 2, "cost": 100, "req": ["frost", "wrath"], "icon": "portal", "at": Vector2(380, -510),
		"kind": "Nowa budowla", "desc": "Postaw dwa portale i przechodź między nimi [E]. Trzeci i kolejne tworzą krąg."},
}


static func can_buy(id: String, owned: Array, ash: int) -> bool:
	return TREE.has(id) and id not in owned and reachable(id, owned) and ash >= int(TREE[id].cost)


static func reachable(id: String, owned: Array) -> bool:
	return TREE[id].req.any(func(r: String) -> bool: return r == ROOT or r in owned)


static func level(points: int) -> int:
	var n := 0
	for need in MASTERY:
		if points >= need:
			n += 1
	return n


static func dawn_points(night: int) -> int:
	return 15 + 10 * night


## Short status of a class, e.g. "Maestria 2   ·   140 / 350".
static func mastery_text(points: int) -> String:
	var n := level(points)
	return "Maestria %d" % n + ("   ·   %d / %d" % [points, MASTERY[n]] if n < MASTERY.size() else "   ·   pełna")
