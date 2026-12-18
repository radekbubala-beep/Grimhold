extends RefCounted

const FILE := "user://avatar.cfg"
const SKIN := ["edc5a5", "ce9770", "b67d54", "915b40", "673e30", "492e27"]
const HAIR := ["211b19", "503223", "88442b", "b48a52", "d8bb82", "afa99e"]
const OPTIONS := [
	["Mężczyzna", "Kobieta"],
	["Jasna", "Piaskowa", "Złocista", "Miedziana", "Brązowa", "Ciemna"],
	["Brak", "Krótkie", "Falowane", "Kok z warkoczem"],
	["Brak", "Krótka broda", "Długa broda"],
	["Czarne", "Brązowe", "Rude", "Ciemny blond", "Jasny blond", "Siwe"]
]
const DEFAULT := [0, 2, 2, 1, 1]
static var materials := {}
static var current := read_profile()


static func checked(values: Array) -> Array:
	var result := DEFAULT.duplicate()
	for i in mini(result.size(), values.size()):
		if values[i] is int and values[i] >= 0 and values[i] < OPTIONS[i].size():
			result[i] = values[i]
	return result


static func read_profile() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var data: Variant = cfg.get_value("player", "appearance", [])
		if data is Array:
			return checked(data)
	return DEFAULT.duplicate()


static func save(values: Array) -> Error:
	var cfg := ConfigFile.new()
	var profile := checked(values)
	cfg.set_value("player", "appearance", profile)
	var err := cfg.save(FILE)
	if err == OK:
		current = profile
	return err


static func attach(root: Node, side := "") -> void:
	var skeleton := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var source := preload("res://models/avatar.glb").instantiate()
	for mi in Skins.parts(source):
		if side != "" and not mi.name.ends_with("_" + side):
			continue
		mi.owner = null
		mi.reparent(skeleton, false)
		mi.skeleton = NodePath("..")
		mi.set_meta("base_part", true)
		if side != "":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.free()


static func dress(root: Node, profile: Array, gear: Dictionary, side := "") -> void:
	var tag := "woman" if profile[0] else "man"
	var bare_head: bool = gear.get("helm", "") == ""
	var bare_top: bool = gear.get("chest", "") == ""
	var bare_hands: bool = gear.get("hands", "") == ""
	var shown := {
		tag: true, tag + "Top": bare_top, "baseLegs": gear.get("legs", "") == "",
		"crop": bare_head and profile[2] != 0, "waves": bare_head and profile[2] == 2,
		"knot": bare_head and profile[2] == 3, "shortBeard": profile[3] == 1, "longBeard": profile[3] == 2
	}
	for suffix in ["_L", "_R"]:
		shown[tag + "Arm" + suffix] = bare_top
		shown["wrist" + suffix] = bare_hands
		shown["palm" + suffix] = bare_hands
	for mi in Skins.parts(root):
		var part := Skins.slot_of(mi)
		if mi.has_meta("base_part"):
			mi.visible = shown.get(part, false)
		elif part == "body":
			mi.visible = false
		elif part == "quiver":
			mi.visible = not bare_top
		else:
			var slot := preload("res://scripts/player/outfit.gd").slot_of(part)
			if gear.get(slot, "") == "":
				mi.visible = false
		if not mi.visible or (side != "" and not part.ends_with("_" + side)):
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if not base:
				continue
			var role := base.resource_name
			if part.begins_with("hand_"):
				continue
			if role in ["linen", "seam", "hem"]:
				if not materials.has(base):
					var fabric := base.duplicate() as StandardMaterial3D
					fabric.albedo_texture = _weave()
					materials[base] = fabric
				mi.set_surface_override_material(i, materials[base])
			if role in ["skin", "hair", "lip"]:
				var color := Color(HAIR[profile[4]] if role == "hair" else SKIN[profile[1]])
				var key := [base, color]
				if not materials.has(key):
					var mat := base.duplicate() as StandardMaterial3D
					mat.albedo_color = color.darkened(0.42) if role == "lip" else color
					materials[key] = mat
				mi.set_surface_override_material(i, materials[key])


static func _weave() -> Texture2D:
	if not materials.has("linen"):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.045
		var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		for y in 256:
			for x in 256:
				var thread := 0.055 * cos(x * PI / 2) * cos(y * PI / 2)
				var shade := 0.91 + thread + 0.083 * noise.get_noise_2d(x, y)
				image.set_pixel(x, y, Color(shade, shade, shade))
		image.generate_mipmaps()
		materials.linen = ImageTexture.create_from_image(image)
	return materials.linen
