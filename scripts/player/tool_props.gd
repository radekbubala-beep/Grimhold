class_name ToolProps
## Everything a hand can hold, the same in the first-person hands and in the hand of the class model that the other
## players see: the tools (axe, pickaxe, hammer), the warrior weapons (sword, battle axe, greatsword, shield), the bow
## and the staff.
## The handle runs along +Y with the grip at the origin; the head (a blade's edge, a shield's face) points to -Z.
## A class model holds nothing of its own: each prop goes into a hand's grip and the fingers close round its handle,
## GRIP metres thick (HandGrip).
## Shared equipment meshes are baked by tools/art/kit.py.

const TOOLS: Array[String] = ["axe", "pick", "hammer", "waraxe", "greatsword", "sword", "shield", "bow", "staff"]
## The external archer clip was authored left-handed and is reflected by ClassBody.
const LEFT_HAND: Array[String] = ["bow"]
const Kit = preload("res://scripts/player/work_tool.gd")
## Radius of the handle where the hand closes (m).
const GRIP := {"axe": 0.022, "pick": 0.022, "hammer": 0.02, "waraxe": 0.024, "greatsword": 0.022, "sword": 0.017,
	"shield": 0.016, "bow": 0.017, "staff": 0.018}


static func has_model(t: String) -> bool:
	return Kit.has_mesh(t)


static func grip(t: String) -> float:
	return GRIP.get(t, 0.02)


static func upgraded(t: String, look: Dictionary) -> bool:
	if t == "hammer":
		return false
	if t in Items.IRON_TOOLS:
		return look.get(t, false)
	return Items.rarity_of(look.get("off" if t == "shield" else "main", "")) == 1


static func build(parent: Node3D, t: String, green := false) -> void:
	if t not in TOOLS:
		return
	if t == "bow":
		var bow := preload("res://scripts/player/bow_rig.gd").new()
		bow.name = "Bow"
		parent.add_child(bow)
		bow.build(green)
		return
	if has_model(t):
		Kit.build(parent, t, green)
		if t == "staff":
			var focus := preload("res://scripts/player/staff_focus.gd").new()
			focus.name = "Focus"
			parent.add_child(focus)
			focus.build(green)
		return
	var wood := Grey.flat(Color("6e5a42"))
	var metal := Grey.flat(Color("8c8881"))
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
