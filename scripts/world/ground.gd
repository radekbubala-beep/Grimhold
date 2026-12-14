extends Node3D
## One indexed surface for the valley. The outermost strip extends under the cliffs.

const STEP := 2
const HALF := Tuning.MAP_HALF / STEP + 1
const SIDE := HALF * 2 + 1
const CLEAR := 18
const RELIEF := 0.22

var _vertices := PackedVector3Array()


func build(match_seed: int, sites: Array[Vector2], resources: Array[ResNode]) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = match_seed
	noise.frequency = 0.057
	noise.fractal_octaves = 3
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
			for site in sites:
				weight = minf(weight, smoothstep(10.0, 14.0, p.distance_to(site)))
			weight *= smoothstep(0.0, 5.0, Tuning.MAP_HALF - edge)
			var y := RELIEF * weight * smoothstep(-0.28, 0.65, noise.get_noise_2d(x, z))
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
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = material
	add_child(surface)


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
