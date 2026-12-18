class_name Tuning
## Global prototype numbers worth tweaking during playtests.

## Fixed cycle. Keep the original default gathering speed.
const TEMPOS := [
	{"name": "Dzień 15 min · Noc 5 min", "day": 900.0, "night": 300.0, "gather": 1.0},
]
const REGION_STEP := 80
const REGIONS := 4
const MAP_HALF := REGION_STEP * REGIONS
# Cover the diagonal and the cliff apron, with a bound for later expansions.
const VIEW_FAR := minf(1050.0, MAP_HALF * 2.83 + 48.0)
const INVENTORY_SLOTS := 20
const CHEST_SLOTS := 16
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
