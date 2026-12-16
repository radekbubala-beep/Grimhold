class_name Tuning
## Global prototype numbers worth tweaking during playtests.

## Day / night length presets in seconds; "gather" multiplies the hits a tree or rock takes, so that a longer day
## does not simply mean a mountain of materials. The last one matches the GDD.
const TEMPOS := [
	{"name": "Testowe (3 + 2 min)", "day": 180.0, "night": 120.0, "gather": 1.0},
	{"name": "Średnie (10 + 5 min)", "day": 600.0, "night": 300.0, "gather": 1.4},
	{"name": "Pełne z GDD (30 + 15 min)", "day": 1800.0, "night": 900.0, "gather": 2.0},
]
## Monsters in a 2-minute night: base + per night (longer nights scale it up). Same for any party size (GDD).
const RAID_BASE := 11
const RAID_PER_NIGHT := 8
const MAP_HALF := 80
const INVENTORY_SLOTS := 20
const CHEST_SLOTS := 16
const REGROW_DAYS := 2
const MAX_ALIVE_ENEMIES := 45
const REVIVE_TIME := 3.0
const REACH := 3.4

# Collision layer bits.
const L_WORLD := 1
const L_BUILD := 2
const L_PLAYER := 4
const L_ENEMY := 8
const L_RES := 16
const L_ITEM := 32
const L_WILDLIFE := 64


## Permanent currency paid when the run ends. Small consolation prize for night 0.
static func currency_for(nights: int) -> int:
	return 5 + nights * 20 + nights * nights * 2
