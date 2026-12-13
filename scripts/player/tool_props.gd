class_name ToolProps
## Everything a hand can hold, the same in the first-person hands and in the hand of the class model that the other
## players see: the tools (axe, pickaxe, hammer) and the warrior weapons (sword, battle axe, greatsword, shield).
## The handle runs along +Y with the grip at the origin; the head (a blade's edge, a shield's face) points to -Z.
## A class model holds nothing of its own: each prop goes into a hand's grip and the fingers close round its handle,
## GRIP metres thick (HandGrip).
## A prop with its own model (models/tools/<prop>.glb, made by tools/art/tool_prep.py in that frame) uses it; the
## others are built from primitives until they have one.

const TOOLS: Array[String] = ["axe", "pick", "hammer", "waraxe", "greatsword", "sword", "shield"]
const MODEL_DIR := "res://models/tools/%s.glb"
## Radius of the handle where the hand closes (m).
const GRIP := {"axe": 0.022, "pick": 0.022, "hammer": 0.02, "waraxe": 0.024, "greatsword": 0.022, "sword": 0.017,
	"shield": 0.016}


static func has_model(t: String) -> bool:
	return ResourceLoader.exists(MODEL_DIR % t)


static func grip(t: String) -> float:
	return GRIP.get(t, 0.02)


static func build(parent: Node3D, t: String) -> void:
	if t not in TOOLS:
		return
	if has_model(t):
		var m := (load(MODEL_DIR % t) as PackedScene).instantiate()
		m.name = "Model"
		parent.add_child(m)
		return
	var wood := Grey.flat(Color("6e5a42"))
	var metal := Grey.flat(Color("aab0b6"))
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
			var blade := Grey.flat(Color("c4c9cf"))
			Grey.cyl(parent, r, r, 0.15, Vector3.ZERO, Grey.flat(Color("4a3324")), 12)
			Grey.ball(parent, 0.026, Vector3(0, -0.09, 0), metal)
			Grey.box(parent, Vector3(0.03, 0.03, 0.22), Vector3(0, 0.09, 0), metal)
			Grey.box(parent, Vector3(0.012, 0.66, 0.05), Vector3(0, 0.43, 0), blade)
			var tip := Grey.box(parent, Vector3(0.012, 0.036, 0.036), Vector3(0, 0.76, 0), blade)
			tip.rotation.x = PI / 4.0
		"shield":  # Round wooden shield held by the grip behind its iron boss; the face looks to -Z.
			Grey.cyl(parent, r, r, 0.12, Vector3.ZERO, Grey.flat(Color("4a3324")), 10)
			var board := Grey.cyl(parent, 0.3, 0.3, 0.03, Vector3(0, 0, -0.05), Grey.flat(Color("6b4a30")), 24)
			board.rotation.x = PI / 2.0
			var rim := Grey.cyl(parent, 0.31, 0.31, 0.02, Vector3(0, 0, -0.045), Grey.flat(Color("5b5f66")), 24)
			rim.rotation.x = PI / 2.0
			var boss := Grey.ball(parent, 0.075, Vector3(0, 0, -0.07), metal)
			boss.scale = Vector3(1, 1, 0.6)
		_:
			Grey.cyl(parent, r * 0.9, r * 1.1, 0.7, Vector3(0, 0.1, 0), wood, 12)
			match t:
				"axe":
					Grey.box(parent, Vector3(0.04, 0.16, 0.2), Vector3(0, 0.36, -0.1), metal)
				"pick":
					Grey.box(parent, Vector3(0.04, 0.06, 0.5), Vector3(0, 0.38, 0), metal)
				"hammer":
					Grey.box(parent, Vector3(0.12, 0.13, 0.26), Vector3(0, 0.36, 0), Grey.flat(Color("7d7365")))
