class_name ToolProps
## Axe, pickaxe and hammer, built from primitives, the same in the first-person hands and in the hand of the class
## model that the other players see. The handle runs along +Y with the grip at the origin; the head points to -Z.

const TOOLS: Array[String] = ["axe", "pick", "hammer"]


static func build(parent: Node3D, t: String) -> void:
	var wood := Grey.flat(Color("6e5a42"))
	var metal := Grey.flat(Color("aab0b6"))
	if t not in TOOLS:
		return
	Grey.cyl(parent, 0.025, 0.03, 0.7, Vector3(0, 0.1, 0), wood)
	match t:
		"axe":
			Grey.box(parent, Vector3(0.04, 0.16, 0.2), Vector3(0, 0.36, -0.1), metal)
		"pick":
			Grey.box(parent, Vector3(0.04, 0.06, 0.5), Vector3(0, 0.38, 0), metal)
		"hammer":
			Grey.box(parent, Vector3(0.12, 0.13, 0.26), Vector3(0, 0.36, 0), Grey.flat(Color("7d7365")))
