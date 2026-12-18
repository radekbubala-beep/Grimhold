class_name Parts
## `node` = needs that unlock of the progression tree (Progress.TREE).
## Buildable pieces. Origin = bottom centre. Modules follow a 2.5 m lattice so snap points line up.

const MODULE := 2.5
const STOREY := 2.75
const BOARD := 0.15
const WALL_SIZE := Vector3(MODULE, STOREY, 0.30)
const SLIT_WIDTH := 0.56
const SLIT_BOTTOM := 1.25
const SLIT_TOP := 1.95
const RISE := STOREY * 0.5
const SILL := 1.05
const TOOTH := 0.68
const LADDER_OFFSET := 0.25
const CATS: Array[String] = ["Konstrukcje", "Funkcjonalne", "Magiczne"]

static var DB: Dictionary = {
	"floor": {"name": "Podłoga", "cat": 0, "cost": {"wood": 9}, "hp": 140, "size": Vector3(MODULE, BOARD, MODULE),
		"snap": "floor", "color": Color("8b7558"), "icon": "floor"},
	"wall": {"name": "Ściana", "cat": 0, "cost": {"wood": 24}, "hp": 220, "size": WALL_SIZE,
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "wall"},
	"wall_stone": {"name": "Mur kamienny", "cat": 0, "cost": {"stone": 32}, "hp": 600, "size": Vector3(MODULE, STOREY, 0.4),
		"snap": "wall", "color": Color("83868a"), "blocks": true, "icon": "wall"},
	"door": {"name": "Drzwi", "cat": 0, "cost": {"wood": 26}, "hp": 220, "size": WALL_SIZE,
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "door", "opening": Vector2(1.4, 2.2)},
	"gate": {"name": "Duża brama", "cat": 0, "cost": {"wood": 32}, "hp": 280, "size": WALL_SIZE,
		"snap": "wall", "color": Color("7a6244"), "blocks": true, "icon": "gate", "opening": Vector2(MODULE, 2.45)},
	"stairs": {"name": "Schody", "cat": 0, "cost": {"wood": 12}, "hp": 180, "size": Vector3(1.55, STOREY, MODULE),
		"snap": "stairs", "color": Color("8b7558"), "blocks": true, "icon": "stairs"},
	"spikes": {"name": "Kolce", "cat": 0, "cost": {"wood": 16}, "hp": 160, "size": Vector3(2, 0.9, 0.9),
		"snap": "wall_low", "color": Color("6e5a42"), "blocks": true, "icon": "spikes"},
	"slit": {"name": "Strzelnica", "cat": 0, "node": "slit", "cost": {"wood": 26}, "hp": 220, "size": WALL_SIZE,
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "slit"},
	"battlement": {"name": "Blanki", "cat": 0, "cost": {"wood": 18}, "hp": 190, "size": Vector3(MODULE, 1.75, 0.30),
		"snap": "wall", "color": Color("8b7558"), "icon": "battlement"},
	"flat_roof": {"name": "Dach płaski", "cat": 0, "cost": {"wood": 9}, "hp": 165, "size": Vector3(MODULE, BOARD, MODULE),
		"snap": "floor", "color": Color("8b7558"), "icon": "flat_roof"},
	"roof": {"name": "Dach skośny", "cat": 0, "cost": {"wood": 10}, "hp": 155, "size": Vector3(MODULE, RISE + BOARD, MODULE),
		"snap": "roof", "color": Color("8b7558"), "icon": "roof"},
	"gable": {"name": "Ściana trójkątna", "cat": 0, "cost": {"wood": 6}, "hp": 105, "size": Vector3(MODULE, RISE, 0.30),
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "gable"},
	"half_wall": {"name": "Półściana", "cat": 0, "cost": {"wood": 12}, "hp": 140, "size": Vector3(MODULE, RISE, 0.30),
		"snap": "wall", "color": Color("8b7558"), "blocks": true, "icon": "half_wall"},
	"spire": {"name": "Dach wieżowy", "cat": 0, "cost": {"wood": 16}, "hp": 210, "size": Vector3(MODULE, STOREY, MODULE),
		"snap": "spire", "color": Color("8b7558"), "icon": "spire"},
	"ladder": {"name": "Drabina", "cat": 0, "cost": {"wood": 6}, "hp": 95, "size": Vector3(0.86, STOREY + BOARD, 0.20),
		"snap": "ladder", "color": Color("8b7558"), "icon": "ladder"},
	"pillar": {"name": "Słup z podporami", "cat": 0, "cost": {"wood": 9}, "hp": 240, "size": Vector3(0.36, STOREY, 0.36),
		"snap": "pillar", "color": Color("8b7558"), "icon": "pillar"},
	"tar": {"name": "Dół ze smołą", "cat": 0, "node": "tar", "cost": {"wood": 6, "fiber": 5}, "hp": 90, "size": Vector3(3, 0.08, 3),
		"color": Color("2a2422"), "icon": "tar"},
	"torch": {"name": "Pochodnia", "cat": 1, "cost": {"wood": 2, "fiber": 1}, "hp": 40, "size": Vector3(0.2, 1.5, 0.2),
		"color": Color("6e5a42"), "icon": "torch"},
	"chest": {"name": "Skrzynia", "cat": 1, "cost": {"wood": 14}, "hp": 160, "size": Vector3(1.25, 0.78, 0.76),
		"color": Color("7a5a36"), "icon": "chest"},
	"kiln": {"name": "Piec", "cat": 1, "cost": {"stone": 24, "wood": 6}, "hp": 280, "size": Vector3(1.48, 1.94, 1.48),
		"color": Color("c07a50"), "station": "kiln", "icon": "kiln"},
	"loom": {"name": "Warsztat skórniczo-tkacki", "cat": 1, "cost": {"wood": 18, "fiber": 4}, "hp": 160, "size": Vector3(1.9, 1.68, 0.96),
		"color": Color("d6a467"), "station": "loom", "icon": "loom"},
	"workbench": {"name": "Warsztat", "cat": 1, "cost": {"wood": 20}, "hp": 160, "size": Vector3(1.6, 1.02, 0.96),
		"color": Color("94754c"), "station": "workbench", "icon": "workbench"},
	"forge": {"name": "Kuźnia", "cat": 1, "cost": {"stone": 18, "wood": 8}, "hp": 300, "size": Vector3(1.4, 1.73, 1.0),
		"color": Color("6a6c70"), "station": "forge", "icon": "forge"},
	"alchemy": {"name": "Alchemia", "cat": 1, "cost": {"wood": 10, "stone": 8, "herb": 4}, "hp": 140, "size": Vector3(1.2, 1.43, 0.8),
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
	"heart": {"name": "Przeklęty artefakt", "cat": -1, "cost": {}, "hp": 500, "size": Vector3(1.6, 2.0, 1.6),
		"color": Color("5c4a78"), "icon": "heart"},
}

const STATION_NAMES := {"": "Ręcznie", "workbench": "Warsztat", "forge": "Kuźnia", "alchemy": "Alchemia",
	"kiln": "Piec", "loom": "Warsztat skórniczo-tkacki"}


static func build_seconds(part: String) -> float:
	match part:
		"heart": return 0.0
		"gate", "wall_stone", "kiln", "spire": return 1.5
		"torch", "gable", "ladder", "chest": return 0.55
		"half_wall", "floor", "spikes", "pillar", "flat_roof": return 0.8
	return 1.15


static func ids_in(cat: int) -> Array:
	return DB.keys().filter(func(k: String) -> bool: return DB[k].cat == cat)


## Does this player know how to build it?
static func known(id: String, p: Player) -> bool:
	return not DB[id].has("node") or p.knows(DB[id].node)


static func snaps(id: String) -> PackedVector3Array:
	if id == "heart":
		var half := MODULE * 0.5
		return [Vector3(half, 0, half), Vector3(-half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]
	var size: Vector3 = DB[id].size
	var x := size.x * 0.5
	match DB[id].get("snap", ""):
		"pillar":
			return [Vector3.ZERO, Vector3.UP * STOREY]
		"ladder":
			var foot := Vector3.FORWARD * LADDER_OFFSET
			return [foot, foot + Vector3.UP * STOREY]
		"roof":
			return [Vector3(x, 0, x), Vector3(-x, 0, x), Vector3(x, RISE, -x), Vector3(-x, RISE, -x)]
		"floor", "stairs", "spire":
			# The stair run spans one bay, even when shifted sideways.
			var half := MODULE * 0.5
			var points := PackedVector3Array([Vector3(half, 0, half), Vector3(-half, 0, half),
				Vector3(half, 0, -half), Vector3(-half, 0, -half)])
			if id == "stairs":
				points.append(Vector3(half, STOREY, -half))
				points.append(Vector3(-half, STOREY, -half))
			return points
		"wall":
			if id == "gable":
				return [Vector3(-x, 0, 0), Vector3(x, 0, 0), Vector3(x, RISE, 0)]
			return [Vector3(x, 0, 0), Vector3(-x, 0, 0), Vector3(x, size.y, 0), Vector3(-x, size.y, 0)]
		"wall_low":
			return [Vector3(x, 0, 0), Vector3(-x, 0, 0)]
	return []
