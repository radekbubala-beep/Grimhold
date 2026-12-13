class_name ToolProps
## Axe, pickaxe and hammer, and the warrior weapons without a model of their own yet (battle axe, greatsword), the same
## in the first-person hands and in the hand of the class model that the other players see. The handle runs along +Y with the grip at the origin; the head points to -Z.
## A tool with its own model (models/tools/<tool>.glb, made by tools/art/tool_prep.py in that frame) uses it; the
## others are built from primitives until they have one.

const TOOLS: Array[String] = ["axe", "pick", "hammer", "waraxe", "greatsword"]
const MODEL_DIR := "res://models/tools/%s.glb"


static func has_model(t: String) -> bool:
	return ResourceLoader.exists(MODEL_DIR % t)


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
	match t:
		"waraxe":  # Bearded battle axe: dark haft, a broad blade hooked down, a spike behind.
			var steel := Grey.flat(Color("8f969c"))
			Grey.cyl(parent, 0.022, 0.028, 0.78, Vector3(0, 0.16, 0), Grey.flat(Color("4a3b2c")))
			Grey.box(parent, Vector3(0.03, 0.12, 0.1), Vector3(0, 0.46, -0.06), steel)
			Grey.box(parent, Vector3(0.025, 0.26, 0.12), Vector3(0, 0.42, -0.16), steel)
			Grey.box(parent, Vector3(0.03, 0.04, 0.12), Vector3(0, 0.47, 0.07), steel)
			return
		"greatsword":  # Long blade, wide crossguard, a grip for two hands, a heavy pommel.
			Grey.cyl(parent, 0.024, 0.024, 0.36, Vector3(0, 0.02, 0), Grey.flat(Color("3c3026")))
			Grey.ball(parent, 0.045, Vector3(0, -0.18, 0), metal)
			Grey.box(parent, Vector3(0.05, 0.05, 0.4), Vector3(0, 0.22, 0), metal)
			Grey.box(parent, Vector3(0.022, 1.15, 0.085), Vector3(0, 0.82, 0), Grey.flat(Color("b8bec4")))
			return
	Grey.cyl(parent, 0.025, 0.03, 0.7, Vector3(0, 0.1, 0), wood)
	match t:
		"axe":
			Grey.box(parent, Vector3(0.04, 0.16, 0.2), Vector3(0, 0.36, -0.1), metal)
		"pick":
			Grey.box(parent, Vector3(0.04, 0.06, 0.5), Vector3(0, 0.38, 0), metal)
		"hammer":
			Grey.box(parent, Vector3(0.12, 0.13, 0.26), Vector3(0, 0.36, 0), Grey.flat(Color("7d7365")))
