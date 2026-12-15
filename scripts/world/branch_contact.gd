extends RefCounted
## A soft ground contact imprint from the actual branch silhouette. Unlike a tiny
## directional shadow, it survives changes of shadow cascade and camera distance.
const RESOLUTION := 64
const GROUND_LAYER := 1 << 19
static var _textures := {}


static func attach(branch: MeshInstance3D) -> void:
	if branch.has_node("GroundContact"):
		return
	var bounds := branch.mesh.get_aabb().grow(0.07)
	if not _textures.has(branch.mesh):
		_textures[branch.mesh] = _silhouette(branch.mesh, bounds)
	var contact := Decal.new()
	contact.name = "GroundContact"
	contact.texture_albedo = _textures[branch.mesh]
	contact.size = Vector3(bounds.size.x, 0.5, bounds.size.z)
	contact.position = Vector3(bounds.get_center().x, -0.02, bounds.get_center().z)
	contact.cull_mask = GROUND_LAYER
	contact.distance_fade_enabled = false
	contact.albedo_mix = 1.0
	branch.add_child(contact)


static func _silhouette(mesh: Mesh, bounds: AABB) -> Texture2D:
	var mask := Image.create_empty(RESOLUTION, RESOLUTION, false, Image.FORMAT_L8)
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var triangle := PackedVector2Array()
		for j in 3:
			var p := faces[i + j] - bounds.position
			triangle.append(Vector2(p.x / bounds.size.x, p.z / bounds.size.z) * RESOLUTION)
		var rect := Rect2(triangle[0], Vector2.ZERO).expand(triangle[1]).expand(triangle[2])
		for y in range(maxi(0, floori(rect.position.y)), mini(RESOLUTION, ceili(rect.end.y))):
			for x in range(maxi(0, floori(rect.position.x)), mini(RESOLUTION, ceili(rect.end.x))):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), triangle):
					mask.set_pixel(x, y, Color.WHITE)
	var image := Image.create_empty(RESOLUTION, RESOLUTION, false, Image.FORMAT_RGBA8)
	var weights := [1, 4, 6, 4, 1]
	for y in RESOLUTION:
		for x in RESOLUTION:
			var coverage := 0.0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					coverage += mask.get_pixel(clampi(x + dx, 0, RESOLUTION - 1),
							clampi(y + dy, 0, RESOLUTION - 1)).r * weights[dx + 2] * weights[dy + 2]
			image.set_pixel(x, y, Color(0.12, 0.1, 0.08, coverage * 0.38 / 256.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
