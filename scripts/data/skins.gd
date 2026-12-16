class_name Skins
## Skins of the class models. Each material of a model is one colour role (skin, hair, eye, steel, mail, cloth, trim,
## leather, glove, trousers, boot, brass, feather; see tools/art/stylized*.py), so a skin is new colours for some roles,
## and may hide whole slots (separate meshes on the same skeleton: body, helmet / hood / hat, torso, shoulders, belt,
## quiver, legs, boots, arm_*, forearm_*, hand_*). A slot swapped for a new mesh is the next step; the slots are already apart for it.
## The same skin paints the model the others see and your own hands in first person.

const ROLES: Array[String] = ["skin", "hair", "eye", "steel", "mail", "cloth", "trim", "leather", "glove", "trousers", "boot",
	"brass", "feather"]
const DB := {
	"warrior": [
		{"id": "default", "name": "Szkarłat", "colors": {}},
		{"id": "watch", "name": "Straż północy", "colors": {"cloth": Color("2e4a6b"), "trim": Color("182a3f"),
			"leather": Color("4b3a2b"), "hair": Color("8a6a3c"), "glove": Color("6b5a48")}},
		{"id": "ash", "name": "Popielna kompania", "colors": {"cloth": Color("3a393b"), "trim": Color("7a1e1a"),
			"steel": Color("5d6168"), "mail": Color("44474d"), "glove": Color("2f2a26"), "boot": Color("1d1a18"),
			"hair": Color("151312")}, "hide": []},
		{"id": "bare", "name": "Bez hełmu", "colors": {}, "hide": ["helmet"]},
	],
	"archer": [
		{"id": "default", "name": "Leśny", "colors": {}},
		{"id": "autumn", "name": "Jesień", "colors": {"cloth": Color("8a5a2b"), "trim": Color("4f3018"), "hair": Color("2b1b10"),
			"feather": Color("b0412e")}},
		{"id": "shadow", "name": "Cień", "colors": {"cloth": Color("34393b"), "trim": Color("1c2022"), "leather": Color("3d2f23"),
			"glove": Color("272019"), "boot": Color("1b1714"), "feather": Color("222222")}},
		{"id": "bare", "name": "Bez kaptura", "colors": {}, "hide": ["hood"]},
	],
	"mage": [
		{"id": "default", "name": "Błękit", "colors": {}},
		{"id": "ember", "name": "Żar", "colors": {"cloth": Color("7c2a20"), "trim": Color("3b1410"), "brass": Color("e0a03c")}},
		{"id": "night", "name": "Nocny", "colors": {"cloth": Color("2e2944"), "trim": Color("14111f"), "brass": Color("b9c2cc"),
			"hair": Color("1b1a1d")}},
		{"id": "bare", "name": "Bez kapelusza", "colors": {}, "hide": ["hat"]},
	],
}


static func list(cls: String) -> Array:
	return DB.get(cls, [{"id": "default", "name": "Domyślny", "colors": {}}])


static func find(cls: String, id: String) -> Dictionary:
	for s: Dictionary in list(cls):
		if s.id == id:
			return s
	return list(cls)[0]


## Paints every mesh under root with the skin: roles it names get its colour, the rest go back to the model's own.
## Slots the skin hides are hidden; `only` (slot names) limits the visible meshes further (the first-person hands).
static func paint(root: Node, cls: String, id: String, only: Array = []) -> void:
	var skin := find(cls, id)
	var colors: Dictionary = skin.colors
	var hide: Array = skin.get("hide", [])
	for mi: MeshInstance3D in parts(root):
		# Keep separate materials and rigging, but dress both meshes together.
		var slot := slot_of(mi)
		if slot == "boots":
			slot = "legs"
		mi.visible = slot not in hide and (only.is_empty() or slot in only)
		for s in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if base == null:
				continue
			if not colors.has(base.resource_name):
				mi.set_surface_override_material(s, null)
				continue
			var m := base.duplicate() as BaseMaterial3D
			m.albedo_color = colors[base.resource_name]
			mi.set_surface_override_material(s, m)


## The model's own meshes (the skinned slots under its skeleton), not the props in its hands.
static func parts(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.get_parent() is Skeleton3D:
			out.append(mi)
	return out


## The slot a mesh belongs to: its node name without the importer's numbering.
static func slot_of(mi: MeshInstance3D) -> String:
	var n := String(mi.name)
	var at := n.find("_0")
	return n if at < 0 or not n.substr(at + 1).is_valid_int() else n.left(at)


## Colour the model gives a role (before any skin), from the first surface using it; black when it has none.
static func base_color(root: Node, role: String) -> Color:
	for mi: MeshInstance3D in parts(root):
		for s in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if base and base.resource_name == role:
				return base.albedo_color
	return Color.BLACK


## Colour a role shows now (with the skin), from the first visible surface using it; black when none.
static func shown_color(root: Node, role: String) -> Color:
	for mi: MeshInstance3D in parts(root):
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat and mat.resource_name == role:
				return mat.albedo_color
	return Color.BLACK
