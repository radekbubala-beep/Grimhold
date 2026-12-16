class_name ToolProps
## Everything a hand can hold, the same in the first-person hands and in the hand of the class model that the other
## players see: the tools (axe, pickaxe, hammer), the warrior weapons (sword, battle axe, greatsword, shield), the bow
## and the staff.
## The handle runs along +Y with the grip at the origin; the head (a blade's edge, a shield's face) points to -Z.
## A class model holds nothing of its own: each prop goes into a hand's grip and the fingers close round its handle,
## GRIP metres thick (HandGrip).
## A prop with its own model (models/tools/<prop>.glb, made by tools/art/tool_prep.py in that frame) uses it; the
## others are built from primitives until they have one.

const TOOLS: Array[String] = ["axe", "pick", "hammer", "waraxe", "greatsword", "sword", "shield", "bow", "staff"]
## The external archer clip was authored left-handed and is reflected by ClassBody.
const LEFT_HAND: Array[String] = ["bow"]
const MODEL_DIR := "res://models/tools/%s.glb"
## Radius of the handle where the hand closes (m).
const GRIP := {"axe": 0.022, "pick": 0.022, "hammer": 0.02, "waraxe": 0.024, "greatsword": 0.022, "sword": 0.017,
	"shield": 0.016, "bow": 0.017, "staff": 0.018}


static func has_model(t: String) -> bool:
	return ResourceLoader.exists(MODEL_DIR % t)


static func grip(t: String) -> float:
	return GRIP.get(t, 0.02)


static func upgraded(t: String, look: Dictionary) -> bool:
	if t in Items.IRON_TOOLS:
		return look.get(t, false)
	return Items.rarity_of(look.get("off" if t == "shield" else "main", "")) == 1


static func build(parent: Node3D, t: String, green := false) -> void:
	if t not in TOOLS:
		return
	if not green and has_model(t):
		var m := (load(MODEL_DIR % t) as PackedScene).instantiate()
		m.name = "Model"
		parent.add_child(m)
		return
	if t in ["axe", "pick"]:
		preload("res://scripts/player/work_tool.gd").build(parent, t, green)
		return
	var wood := Grey.flat(Color("6e5a42"))
	var metal := Grey.flat(Color("b7d2df") if green else Color("8c8881"))
	if green:
		match t:
			"sword":
				for side in [-1, 1]:
					var fin := Grey.cyl(parent, 0.003, 0.021, 0.105, Vector3(0, 0.162, side * 0.08), metal, 12)
					fin.rotation.x = side * 0.47
				Grey.ball(parent, 0.031, Vector3(0, -0.085, 0), metal)
			"shield":
				for a in 8:
					var v := Vector3(cos(a * TAU / 8), sin(a * TAU / 8), 0)
					var rib := Grey.cyl(parent, 0.008, 0.028, 0.24, v * 0.17 + Vector3.FORWARD * 0.07, metal, 12)
					rib.rotation.z = a * TAU / 8 - PI / 2
			"staff":
				for side in [-1, 1]:
					var wing := Grey.cyl(parent, 0.001, 0.024, 0.22, Vector3(side * 0.071, 0.72, 0), Grey.flat(Color("9e7cec"), 0.55), 8)
					wing.rotation.z = -side * 0.45
			"hammer":
				for side in [-1, 1]:
					Grey.cyl(parent, 0.081, 0.07, 0.07, Vector3(0, 0.36, side * 0.132), metal, 16).rotation.x = side * PI / 2
				Grey.cyl(parent, 0.032, 0.024, 0.145, Vector3.UP * 0.228, metal, 16)
	var r := grip(t)
	match t:
		"waraxe":  # Bearded battle axe: dark haft, a broad blade hooked down, a spike behind.
			var steel := Grey.flat(Color("8f969c"))
			Grey.cyl(parent, r * 0.9, r * 1.1, 0.78, Vector3(0, 0.16, 0), Grey.flat(Color("4a3b2c")), 12)
			Grey.box(parent, Vector3(0.03, 0.12, 0.1), Vector3(0, 0.46, -0.06), steel)
			Grey.box(parent, Vector3(0.025, 0.26, 0.12), Vector3(0, 0.42, -0.16), steel)
			Grey.box(parent, Vector3(0.03, 0.04, 0.12), Vector3(0, 0.47, 0.07), steel)
		"greatsword":  # Long blade, wide crossguard, a grip for two hands, a heavy pommel.
			Grey.cyl(parent, r, r, 0.36, Vector3(0, 0.02, 0), Grey.flat(Color("3c3026")), 12)
			Grey.ball(parent, 0.045, Vector3(0, -0.18, 0), metal)
			Grey.box(parent, Vector3(0.05, 0.05, 0.4), Vector3(0, 0.22, 0), metal)
			Grey.box(parent, Vector3(0.022, 1.15, 0.085), Vector3(0, 0.82, 0), Grey.flat(Color("b8bec4")))
		"sword":  # Leather grip, round pommel, a crossguard across the edge, a straight blade.
			var blade := Grey.flat(Color("cbe4ef") if green else Color("928e82"))
			var brass := Grey.flat(Color("bf925a") if green else Color("5b5147"))
			Grey.cyl(parent, r, r, 0.15, Vector3.ZERO, Grey.flat(Color("4a3324")), 12)
			Grey.ball(parent, 0.026, Vector3(0, -0.09, 0), brass)
			for side: float in [-1.0, 1.0]:
				var wing := Grey.box(parent, Vector3(0.026, 0.018, 0.031), Vector3(0, 0.116, 0.092 * side), brass)
				wing.rotation.x = -side * 0.47
			Grey.cyl(parent, 0.039, 0.021, 0.068, Vector3.UP * 0.105, brass)
			Grey.box(parent, Vector3(0.028, 0.023, 0.18), Vector3(0, 0.104, 0), metal)
			var steel := Grey.cyl(parent, 0.022, 0.033, 0.57, Vector3.UP * 0.421, blade, 4)
			var tip := Grey.cyl(parent, 0.0, 0.022, 0.092, Vector3.UP * 0.752, blade, 4)
			steel.scale.x = 0.34
			tip.scale.x = 0.34
			Grey.box(parent, Vector3(0.021, 0.42, 0.008), Vector3.UP * 0.351, Grey.flat(Color("738394")))
		"bow":
			var bow := preload("res://scripts/player/bow_rig.gd").new()
			bow.name = "Bow"
			parent.add_child(bow)
			bow.build(green)
		"staff":  # Long staff: the hand holds it a third of the way up, a forked head round a glowing orb, an iron foot.
			var dark := Grey.flat(Color("5a4330"))
			Grey.cyl(parent, r * 0.95, r * 1.05, 1.7, Vector3(0, -0.3, 0), dark, 12)
			Grey.cyl(parent, r * 1.15, r * 1.15, 0.05, Vector3(0, -1.13, 0), metal, 10)
			Grey.cyl(parent, r * 1.7, r * 1.0, 0.1, Vector3(0, 0.59, 0), dark, 10)
			for s in [-1.0, 1.0]:
				var prong := Grey.box(parent, Vector3(0.018, 0.16, 0.022), Vector3(s * 0.04, 0.7, 0), dark)
				prong.rotation.z = -s * 0.35
			var focus := preload("res://scripts/player/staff_focus.gd").new()
			focus.name = "Focus"
			parent.add_child(focus)
			focus.build()
			for y: float in [0.09, 0.48, 0.625]:
				Grey.cyl(parent, 0.024, 0.024, 0.02, Vector3.UP * y, Grey.flat(Color("b38850") if green else Color("6b503d")))
		"shield":  # Round wooden shield held by the grip behind its iron boss; the face looks to -Z.
			Grey.cyl(parent, r, r, 0.12, Vector3.ZERO, Grey.flat(Color("4a3324")), 10)
			var board := Grey.cyl(parent, 0.3, 0.3, 0.03, Vector3(0, 0, -0.05), Grey.flat(Color("6b4a30")), 24)
			board.rotation.x = PI / 2.0
			var rim := Grey.cyl(parent, 0.31, 0.31, 0.02, Vector3(0, 0, -0.05), Grey.flat(Color("9cb5bf") if green else Color("503728")), 24)
			rim.rotation.x = PI / 2.0
			for i in 12:
				var a := i * TAU / 12
				Grey.cyl(parent, 0.011, 0.011, 0.044, Vector3(cos(a)*0.27, sin(a)*0.27, -0.05), metal, 6).rotation.x = PI / 2
			for side: float in [-1.0, 1.0]:
				Grey.box(parent, Vector3(0.45, 0.035, 0.015), Vector3(0, side * 0.145, -0.029), Grey.flat(Color("472e23")))
			var boss := Grey.ball(parent, 0.075, Vector3(0, 0, -0.07), metal)
			boss.scale = Vector3(1, 1, 0.6)
		_:
			Grey.cyl(parent, r * 0.9, r * 1.1, 0.7, Vector3(0, 0.1, 0), wood, 12)
			Grey.box(parent, Vector3(0.12, 0.13, 0.26), Vector3(0, 0.36, 0), metal if green else Grey.flat(Color("7d7365")))
