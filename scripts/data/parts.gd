class_name Parts
## `node` = needs that unlock of the progression tree (Progress.TREE).
## Buildable pieces. Origin = bottom centre. Modules follow a 2 m lattice so snap points line up.

const CATS: Array[String] = ["Konstrukcje", "Funkcjonalne", "Magiczne"]

static var DB: Dictionary = {
	"floor": {"name": "Podłoga", "cat": 0, "cost": {"wood": 3}, "hp": 140, "size": Vector3(2, 0.15, 2),
		"snap": "floor", "color": Color("8b7558"), "icon": "floor"},
	"wall": {"name": "Ściana", "cat": 0, "cost": {"wood": 5}, "hp": 220, "size": Vector3(2, 2, 0.2),
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "wall"},
	"wall_stone": {"name": "Mur kamienny", "cat": 0, "cost": {"stone": 8}, "hp": 600, "size": Vector3(2, 2, 0.4),
		"snap": "wall", "color": Color("83868a"), "blocks": true, "icon": "wall"},
	"gate": {"name": "Brama", "cat": 0, "cost": {"wood": 9}, "hp": 280, "size": Vector3(2, 2, 0.25),
		"snap": "wall", "color": Color("7a6244"), "blocks": true, "icon": "gate"},
	"stairs": {"name": "Schody", "cat": 0, "cost": {"wood": 6}, "hp": 180, "size": Vector3(2, 2, 2),
		"snap": "stairs", "color": Color("8b7558"), "blocks": true, "icon": "stairs"},
	"spikes": {"name": "Kolce", "cat": 0, "cost": {"wood": 6}, "hp": 160, "size": Vector3(2, 0.9, 0.9),
		"snap": "wall_low", "color": Color("6e5a42"), "blocks": true, "icon": "spikes"},
	"slit": {"name": "Strzelnica", "cat": 0, "node": "slit", "cost": {"wood": 7}, "hp": 220, "size": Vector3(2, 2, 0.25),
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "slit"},
	"tar": {"name": "Dół ze smołą", "cat": 0, "node": "tar", "cost": {"wood": 6, "fiber": 5}, "hp": 90, "size": Vector3(3, 0.08, 3),
		"color": Color("2a2422"), "icon": "tar"},
	"torch": {"name": "Pochodnia", "cat": 1, "cost": {"wood": 2, "fiber": 1}, "hp": 40, "size": Vector3(0.2, 1.5, 0.2),
		"color": Color("6e5a42"), "icon": "torch"},
	"chest": {"name": "Skrzynia", "cat": 1, "cost": {"wood": 10}, "hp": 160, "size": Vector3(1.2, 0.8, 0.7),
		"color": Color("7a5a36"), "icon": "chest"},
	"workbench": {"name": "Warsztat", "cat": 1, "cost": {"wood": 14}, "hp": 160, "size": Vector3(1.6, 0.95, 0.8),
		"color": Color("94754c"), "station": "workbench", "icon": "workbench"},
	"forge": {"name": "Kuźnia", "cat": 1, "cost": {"stone": 18, "wood": 8}, "hp": 300, "size": Vector3(1.4, 1.1, 1.0),
		"color": Color("6a6c70"), "station": "forge", "icon": "forge"},
	"alchemy": {"name": "Alchemia", "cat": 1, "cost": {"wood": 10, "stone": 8, "herb": 4}, "hp": 140, "size": Vector3(1.2, 1.0, 0.8),
		"color": Color("5f7f6c"), "station": "alchemy", "icon": "flask"},
	"ballista": {"name": "Balista", "cat": 1, "node": "ballista", "cost": {"wood": 14, "iron": 5, "fiber": 6}, "hp": 220, "size": Vector3(1.2, 1.4, 1.4),
		"color": Color("7a6244"), "blocks": true, "icon": "ballista"},
	"bell": {"name": "Dzwon strażniczy", "cat": 1, "node": "bell", "cost": {"wood": 8, "iron": 6}, "hp": 180, "size": Vector3(1.2, 2.2, 0.6),
		"color": Color("7a6244"), "blocks": true, "icon": "bell"},
	"shrine": {"name": "Kapliczka", "cat": 2, "node": "shrine", "cost": {"stone": 10, "crystal": 3, "herb": 3}, "hp": 160, "size": Vector3(0.9, 1.7, 0.9),
		"color": Color("7d8a7c"), "blocks": true, "icon": "shrine"},
	"frost": {"name": "Totem mrozu", "cat": 2, "node": "frost", "cost": {"stone": 10, "crystal": 5}, "hp": 180, "size": Vector3(0.7, 2.2, 0.7),
		"color": Color("66788a"), "blocks": true, "icon": "frost"},
	"portal": {"name": "Portal", "cat": 2, "node": "portal", "cost": {"stone": 8, "crystal": 6}, "hp": 200, "size": Vector3(1.8, 2.4, 0.4),
		"color": Color("6b6478"), "blocks": true, "icon": "portal"},
	"turret": {"name": "Kryształowy strażnik", "cat": 2, "cost": {"stone": 14, "crystal": 5}, "hp": 220, "size": Vector3(0.9, 2.2, 0.9),
		"color": Color("6b6478"), "blocks": true, "icon": "turret"},
	"heart": {"name": "Przeklęty artefakt", "cat": -1, "cost": {}, "hp": 500, "size": Vector3(1.6, 1.0, 1.6),
		"color": Color("5c4a78"), "icon": "heart"},
}

const STATION_NAMES := {"": "Ręcznie", "workbench": "Warsztat", "forge": "Kuźnia", "alchemy": "Alchemia"}


static func ids_in(cat: int) -> Array:
	return DB.keys().filter(func(k: String) -> bool: return DB[k].cat == cat)


## Does this player know how to build it?
static func known(id: String, p: Player) -> bool:
	return not DB[id].has("node") or p.knows(DB[id].node)


static func snaps(id: String) -> PackedVector3Array:
	match DB[id].get("snap", ""):
		"floor":
			return [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
		"wall":
			return [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(1, 2, 0), Vector3(-1, 2, 0)]
		"wall_low":
			return [Vector3(1, 0, 0), Vector3(-1, 0, 0)]
		"stairs":
			return [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1),
				Vector3(1, 2, -1), Vector3(-1, 2, -1)]
	return []
