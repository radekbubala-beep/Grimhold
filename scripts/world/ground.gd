extends Node3D
## One indexed surface for the valley. The outermost strip extends under the cliffs.

const STEP := 2
const HALF := Tuning.MAP_HALF / STEP + 1
const SIDE := HALF * 2 + 1
const CLEAR := 18
const DENSITY := 6  # Contact samples per metre.
const EXTENT := Tuning.MAP_HALF * DENSITY

var _vertices := PackedVector3Array()
var _wear := Image.create_empty(2 * EXTENT, 2 * EXTENT, false, Image.FORMAT_RH)
var _texture: ImageTexture
var _pending := false
var _banks := {}
var _fill := MeshInstance3D.new()


func build(match_seed: int, sites: Array[Vector2], resources: Array[ResNode]) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = match_seed
	noise.frequency = 0.057
	noise.fractal_octaves = 3
	# Index nearby flat areas once, avoiding a full site scan per vertex.
	var nearby := {}
	for site in sites:
		var key := Vector2i((site / 16.0).floor())
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cell := key + Vector2i(dx, dz)
				if not nearby.has(cell):
					nearby[cell] = []
				nearby[cell].append(site)
	_vertices.resize(SIDE * SIDE)
	var colors := PackedColorArray()
	colors.resize(SIDE * SIDE)
	colors.fill(Color.BLACK)
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	for row in range(-HALF, HALF + 1):
		for col in range(-HALF, HALF + 1):
			var i := (row + HALF) * SIDE + col + HALF
			var x := col * STEP
			var z := row * STEP
			var p := Vector2(x, z)
			var edge := maxi(absi(x), absi(z))
			var weight := smoothstep(CLEAR, CLEAR + 7.0, edge)
			for site: Vector2 in nearby.get(Vector2i((p / 16.0).floor()), []):
				weight = minf(weight, smoothstep(10.0, 14.0, p.distance_to(site)))
			# Preserve the old rim when another region is appended.
			weight *= smoothstep(0.0, 5.0, absf(edge - Tuning.REGION_STEP))
			if edge > Tuning.REGION_STEP:
				weight *= 0.6 + 0.4 * smoothstep(-0.5, 0.4, noise.get_noise_2d(x * 0.23, z * 0.23))
			var rise := 0.19 * smoothstep(-0.28, 0.65, noise.get_noise_2d(x, z))
			var ripple := 0.03 * smoothstep(-0.55, 0.55, noise.get_noise_2d(z * 2.7, -x * 2.7))
			var y := weight * (rise + ripple)
			_vertices[i] = Vector3(x, y, z)
			if absi(col) == HALF:
				_vertices[i].x = signi(x) * (Tuning.MAP_HALF + 30)
			if absi(row) == HALF:
				_vertices[i].z = signi(z) * (Tuning.MAP_HALF + 30)
			if col > -HALF and row > -HALF:
				var a := i - SIDE - 1
				var b := i - SIDE
				var c := i - 1
				indices.append_array(PackedInt32Array([a, b, c, c, b, i]))
				if x <= -CLEAR or x > CLEAR or z <= -CLEAR or z > CLEAR:
					faces.append_array(PackedVector3Array([_vertices[a], _vertices[b], _vertices[c],
							_vertices[c], _vertices[b], _vertices[i]]))
	for n in resources:
		n.position.y = height_at(n.position)
		if n.kind == "branch":
			# Tilt only the wood along its length. The pickup area stays upright.
			var half := n.basis.z * 0.5 * n._size
			var rise := height_at(n.position + half) - height_at(n.position - half)
			n._vis.get_child(0).rotation.x = -atan2(rise, n._size)
			preload("res://scripts/world/branch_contact.gd").attach(n._vis.get_child(0))
		if n.is_big():
			_tint(colors, n.position, n.kind == "tree")
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var shape := CollisionShape3D.new()
	var slopes := ConcavePolygonShape3D.new()
	slopes.set_faces(faces)
	shape.shape = slopes
	var body := StaticBody3D.new()
	body.collision_layer = Tuning.L_WORLD
	body.collision_mask = 0
	body.add_child(shape)
	# A single uninterrupted plane for aiming and walking in the building area.
	Grey.col_box(body, Vector3(CLEAR * 2, 2, CLEAR * 2), Vector3.DOWN)
	add_child(body)
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/world/ground.gdshader")
	material.set_shader_parameter("loam", preload("res://scripts/world/loam.png"))
	_texture = ImageTexture.create_from_image(_wear)
	material.set_shader_parameter("wear", _texture)
	material.set_shader_parameter("span", float(Tuning.MAP_HALF * 2))
	var surface := MeshInstance3D.new()
	# Layer 20 receives contact shading without darkening the branch itself.
	surface.set_layer_mask_value(20, true)
	surface.mesh = mesh
	surface.material_override = material
	add_child(surface)
	_fill.material_override = material
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fill)
	var cover := preload("res://scripts/world/understory.gd").new()
	cover.name = "Understory"
	cover.build(self, match_seed, resources, _texture)
	add_child(cover)


func watch_foundations(structures: Structures) -> void:
	structures.child_entered_tree.connect(_stamp.bind(1))
	structures.child_exiting_tree.connect(_stamp.bind(-1))


## Accumulate integer weights so removing one piece preserves overlapping footprints.
## Only the local rectangle is repainted. Batch simultaneous changes into one upload.
func _stamp(node: Node, direction: int) -> void:
	var s := node as Structure
	if not s or s.position.y >= 0.25:
		return
	var center := Vector2(s.position.x, s.position.z)
	var size: Vector3 = s.def().size
	var half_size := Vector2(size.x, size.z) * 0.5
	if s.part == "floor" and s.position.y > 0.0:
		if direction > 0:
			_banks[s.sid] = _bank(s.transform, half_size)
		else:
			_banks.erase(s.sid)
	var fade := 1.35 if s.part in ["door", "gate"] else 0.78
	var radius := ceili((half_size.length() + fade) * DENSITY)
	var pixel := Vector2i((center * DENSITY).floor()) + Vector2i.ONE * EXTENT
	var rotation_2d := Transform2D(s.rotation.y, Vector2.ZERO)
	for z in range(maxi(0, pixel.y - radius), mini(EXTENT * 2, pixel.y + radius + 1)):
		for x in range(maxi(0, pixel.x - radius), mini(EXTENT * 2, pixel.x + radius + 1)):
			var p := (Vector2(x, z) + Vector2.ONE * (0.5 - EXTENT)) / DENSITY
			var local := rotation_2d * (p - center)
			var dist := (local.abs() - half_size).max(Vector2.ZERO).length()
			var amount := roundi(64.0 * (1.0 - smoothstep(0.0, fade, dist)))
			if amount:
				var value := _wear.get_pixel(x, z).r + direction * amount
				_wear.set_pixel(x, z, Color(value, 0, 0))
	if not _pending:
		_pending = true
		_upload.call_deferred()


func _upload() -> void:
	_pending = false
	_texture.update(_wear)
	if _banks.is_empty():
		_fill.mesh = null
		return
	var faces := PackedVector3Array()
	for bank: PackedVector3Array in _banks.values():
		faces.append_array(bank)
	var colors := PackedColorArray()
	colors.resize(faces.size())
	colors.fill(Color(0, 0, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_fill.mesh = mesh


## On a slope, tuck a narrow bank under the slab and let the existing terrain
## hide the buried edge. Only the original ground and the floor carry collision.
func _bank(xf: Transform3D, half_size: Vector2) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var top := PackedVector3Array()
	var foot := PackedVector3Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector2 = corner * (half_size - Vector2.ONE * 0.035)
		top.append(xf * Vector3(p.x, 0.006, p.y))
		p += corner * 0.23
		foot.append(xf * Vector3(p.x, -xf.origin.y - 0.015, p.y))
	for i in 4:
		var j := (i + 1) % 4
		faces.append_array(PackedVector3Array([foot[i], foot[j], top[i], top[i], foot[j], top[j]]))
	return faces


func _tint(colors: PackedColorArray, p: Vector3, tree: bool) -> void:
	var radius := 4 if tree else 3
	var center := Vector2i(roundi(p.x / STEP), roundi(p.z / STEP))
	var cells := ceili(float(radius) / STEP)
	for z in range(center.y - cells, center.y + cells + 1):
		for x in range(center.x - cells, center.x + cells + 1):
			var i := (z + HALF) * SIDE + x + HALF
			var k := 1.0 - smoothstep(0.0, radius, Vector2(x * STEP - p.x, z * STEP - p.z).length())
			if tree:
				colors[i].r = maxf(colors[i].r, k)
			else:
				colors[i].g = maxf(colors[i].g, k)


## Interpolate either side of the same diagonal used by the collision mesh.
func height_at(p: Vector3) -> float:
	p /= STEP
	var x := floori(p.x)
	var z := floori(p.z)
	var i := (z + HALF) * SIDE + x + HALF
	var u := p.x - x
	var v := p.z - z
	if u + v <= 1.0:
		return _vertices[i].y * (1.0 - u - v) + _vertices[i + 1].y * u + _vertices[i + SIDE].y * v
	return _vertices[i + SIDE + 1].y * (u + v - 1.0) + _vertices[i + 1].y * (1.0 - v) + _vertices[i + SIDE].y * (1.0 - u)
