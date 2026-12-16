extends RefCounted
## Dress the existing rig. Project stitching in bind pose so it follows animation.
const PALETTES := {
	"warrior": [["a89070", "66503c", "dbc59a"], ["8599aa", "374554", "d3b378"]],
	"archer": [["908969", "674635", "c0a376"], ["476849", "6e3e28", "ce9654"]],
	"mage": [["777e89", "4d5362", "b6aa90"], ["473c78", "272948", "8be4dd"]],
}
static var meshes := {}
static var fabrics := {}


static func slot_of(part: String) -> String:
	if part in ["hat", "hood", "helmet"]:
		return "helm"
	if part in ["legs", "boots"]:
		return "legs"
	if part.begins_with("hand") or part.begins_with("forearm"):
		return "hands"
	if part in ["torso", "shoulders", "belt"] or part.begins_with("arm_"):
		return "chest"
	return ""


static func apply(root: Node, cls: String, look: Dictionary) -> void:
	for mi: MeshInstance3D in Skins.parts(root):
		var part := Skins.slot_of(mi)
		var slot := slot_of(part)
		var id: String = look.get(slot, "")
		if slot == "" or id == "":
			continue
		var tier := Items.rarity_of(id)
		var colors: Array = PALETTES[cls][tier]
		if part == "shoulders" and tier == 0:
			mi.visible = false
		if tier == 1 or cls == "warrior":
			mi.mesh = _tailor(mi.mesh, cls, part, tier)
		for s in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if not base:
				continue
			var role := base.resource_name
			if role == "skin" and not part.begins_with("hand"):
				continue
			var key := [cls, tier, role]
			if not fabrics.has(key):
				var accent := role in ["brass", "gem", "trim", "feather"]
				var dark := role in ["leather", "boot", "mail", "trousers", "glove"]
				var plate := tier == 1 and cls == "warrior" and role in ["steel", "cloth", "glove", "leather"]
				var m := base.duplicate() as StandardMaterial3D
				m.albedo_color = Color(colors[2 if accent else (1 if dark and not plate else 0)])
				if cls == "warrior" and role == "trim":
					m.albedo_color = Color("704b39") if tier == 0 else Color("50332b")
				m.metallic = 0.74 if plate else 0.0
				m.roughness = 0.49 if plate else 0.89
				m.emission_enabled = tier == 1 and cls == "mage" and accent
				if m.emission_enabled:
					m.emission = m.albedo_color
					m.emission_energy_multiplier = 0.21
				if tier == 0 and cls == "warrior" and role in ["cloth", "mail", "steel", "trousers", "glove"]:
					m.albedo_texture = _quilting()
				fabrics[key] = m
			mi.set_surface_override_material(s, fabrics[key])


static func _tailor(source: Mesh, cls: String, part: String, tier: int) -> ArrayMesh:
	var key := [cls, part, tier]
	if meshes.has(key):
		return meshes[key]
	var out := ArrayMesh.new()
	for i in source.get_surface_count():
		var a := source.surface_get_arrays(i)
		# The starter gambeson has neither the parade crest nor its crown.
		var role := source.surface_get_material(i).resource_name
		if tier == 0 and part == "torso" and role == "brass":
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv := PackedVector2Array()
		for j in v.size():
			var p := v[j]
			uv.append(Vector2(p.x + p.z * 0.6, p.y + p.z * 0.4) * 9.0)
			if tier == 1:
				var lift := 0.009 if part in ["helmet", "boots", "shoulders", "hood"] else 0.003
				if part == "hat":
					p.y += maxf(0, p.y - 1.8) * 0.32
				v[j] = p + normals[j] * lift
		if tier == 0 and part == "torso" and role == "trim":
			var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var hem := PackedInt32Array()
			for k in range(0, indices.size(), 3):
				if v[indices[k]].y < 1.0:
					hem.append_array(indices.slice(k, k + 3))
			if hem.is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = hem
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV] = uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, source.surface_get_material(i))
	meshes[key] = out
	return out


static func _quilting() -> Texture2D:
	if fabrics.has("stitches"):
		return fabrics.stitches
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var d := absf(sin((x + y) * PI / 64) * sin((x - y) * PI / 64))
			var shade := 0.65 + 0.20 * smoothstep(0.0, 0.12, d) + 0.15 * d
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	fabrics.stitches = ImageTexture.create_from_image(image)
	return fabrics.stitches
