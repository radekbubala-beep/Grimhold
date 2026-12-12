class_name ToolProps
## Axe, pickaxe and hammer, the same in the first-person hands and in the hand of the class model that the other
## players see. The handle runs along +Y with the grip at the origin; the head points to -Z.
## A tool with its own model (models/tools/<tool>.glb, made by tools/art/tool_prep.py in that frame) uses it; the
## others are built from primitives until they have one.

const TOOLS: Array[String] = ["axe", "pick", "hammer"]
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
	Grey.cyl(parent, 0.025, 0.03, 0.7, Vector3(0, 0.1, 0), wood)
	match t:
		"axe":
			Grey.box(parent, Vector3(0.04, 0.16, 0.2), Vector3(0, 0.36, -0.1), metal)
		"pick":
			Grey.box(parent, Vector3(0.04, 0.06, 0.5), Vector3(0, 0.38, 0), metal)
		"hammer":
			Grey.box(parent, Vector3(0.12, 0.13, 0.26), Vector3(0, 0.36, 0), Grey.flat(Color("7d7365")))
