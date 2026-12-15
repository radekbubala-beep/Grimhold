extends RefCounted
## Shared, seeded outcrops. Only the coarse faces participate in mining and physics.

const VARIANTS := 6
const STONE := [Color("777978"), Color("696d70"), Color("77736d"), Color("707779")]
const OXIDE := [Color("a05131"), Color("d48648"), Color("e4a062"), Color("804533")]
const AMETHYST := [Color("7953c4"), Color("ac7ff0"), Color("583990"), Color("9465de")]
static var _library := {}
static var _material: ShaderMaterial

var mesh: ArrayMesh
var shape: ConcavePolygonShape3D
var _rng := RandomNumberGenerator.new()
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _solid := PackedInt32Array()
var _detail := PackedInt32Array()


static func model(kind: String, id: int):
	var variant := id % VARIANTS
	var key := kind + str(variant)
	if not _library.has(key):
		var rock = new()
		rock._rng.seed = 4319 + variant * 173
		rock._build(kind, variant)
		_library[key] = rock
	return _library[key]


func place(parent: Node3D, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = size
	parent.add_child(mi)
	return mi


func _build(kind: String, variant: int) -> void:
	var stone: Color = STONE[variant % STONE.size()]
	var lean := _rng.randf_range(-0.2, 0.2)
	match kind:
		"cliff":
			_block(Vector3.ZERO, Vector3(0.86, 1, 0.82), stone.darkened(0.3), lean, 8, "cliff")
			_block(Vector3(0.31, 0, 0.43), Vector3(0.38, 0.57, 0.46), stone.darkened(0.24), lean, 6, "cliff")
		"pebble":
			_block(Vector3.ZERO, Vector3(0.22, 0.16 + variant * 0.019, 0.16), stone.lightened(0.28), lean, 6, kind)
			_block(Vector3(0.19, 0, 0.11), Vector3(0.105, 0.1, 0.09), stone.lightened(0.16), -lean, 5)
		_:
			if kind == "crystal":
				stone = Color("514c60")
			elif kind == "iron":
				stone = Color("544f4a")
			var h := 1.16 + (variant % 3) * 0.17
			if kind == "crystal":
				h = 1.06
			_block(Vector3.ZERO, Vector3(0.93, h, 0.82), stone, lean, 7 + variant % 2, kind)
			for i in 2 + variant % 2:
				var d := _dir(i * 2.45 + variant)
				var r := 0.38 - i * 0.068
				_block(d * 0.67, Vector3(r, h * (0.53 - i * 0.12), r), stone.darkened(0.1), lean, 6, kind)
			if kind == "crystal":
				_crystals(variant)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _solid + _detail
	mesh = ArrayMesh.new()
	# Keep cracks, moss and mineral seams together with the rock at every distance.
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://scripts/world/stone.gdshader")
	mesh.surface_set_material(0, _material)
	if kind in ["rock", "iron", "crystal"]:
		var faces := PackedVector3Array()
		for i in _solid:
			faces.append(_points[i])
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(faces)
	_points.clear()
	_normals.clear()
	_colors.clear()
	_solid.clear()
	_detail.clear()


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color, detail := false, glow := 0.0) -> void:
	var n := (c - a).cross(b - a).normalized()
	var indices := _detail if detail else _solid
	var tint := color.srgb_to_linear()
	tint.a = glow
	for v: Vector3 in [a, b, c]:
		indices.append(_points.size())
		_points.append(v)
		_normals.append(n)
		_colors.append(tint)


## Three broken contours, with a tilted cap and a broad buried foot.
func _block(p: Vector3, size: Vector3, tint: Color, lean: float, count: int, kind := "") -> void:
	var foot := PackedVector3Array()
	var rim := PackedVector3Array()
	var cap := PackedVector3Array()
	var phase := _rng.randf_range(0, TAU)
	var slope := _rng.randf_range(-0.16, 0.16)
	var bevel := _rng.randf_range(0.42, 0.78)
	for i in count:
		var d := _dir(phase + (i + _rng.randf_range(-0.18, 0.18)) * TAU / count)
		var r := _rng.randf_range(0.86, 1.04)
		var y := _rng.randf_range(0.49, 0.79) + slope * d.z
		foot.append(p + size * (d * r - Vector3.UP * 0.23))
		rim.append(p + size * (d * r * _rng.randf_range(0.78, 1.0) + Vector3(lean * y, y, 0)))
		cap.append(p + size * (d * r * bevel + Vector3(lean, 0.96 + slope * d.z, 0)))
	var vein := _rng.randf_range(0.52, 0.81)
	var top := p + size * Vector3(lean, 1.02, 0)
	for i in count:
		var a := foot[i - 1]
		var b := foot[i]
		var c := rim[i]
		var d := rim[i - 1]
		var e := cap[i]
		var f := cap[i - 1]
		var wall := tint * _rng.randf_range(0.81, 1.06)
		_face(a, b, c, wall.darkened(0.14))
		_face(a, c, d, wall)
		_face(d, c, e, wall * 1.07)
		_face(d, e, f, tint * _rng.randf_range(0.92, 1.15))
		_face(f, e, top, tint * _rng.randf_range(1.02, 1.14))
		if kind.is_empty():
			if p.y > 0.0:
				_face(p - Vector3.UP * size.y * 0.23, b, a, tint.darkened(0.3))
			continue
		if i % 3 == 0:
			# Connected fissure across the shoulder, forking down the wall.
			var joint := d.lerp(c, _rng.randf_range(0.26, 0.68))
			var bend := joint.lerp(e, 0.39).lerp(d, 0.14)
			var fork := joint.lerp(a, _rng.randf_range(0.21, 0.48)).lerp(c, 0.12)
			var ink := tint.darkened(0.66)
			_stroke(d, c, e, e, bend, joint, ink, 0.022)
			_stroke(a, c, d, joint, fork, a.lerp(c, _rng.randf_range(0.25, 0.53)), ink, 0.022)
			_stroke(a, c, d, fork, fork.lerp(c, 0.35), a.lerp(c, 0.81), ink, 0.011)
		if kind == "iron":
			var ore: Color = OXIDE[i % 4]
			var next := clampf(vein + _rng.randf_range(-0.2, 0.23), 0.48, 0.93)
			var seam := a.lerp(c, (vein + next) * 0.5)
			var left := a.lerp(d, vein)
			var right := b.lerp(c, next)
			if i % 4 != 2:
				_stroke(a, c, d, left, left.lerp(seam, 0.53).lerp(d, 0.12), seam, ore, 0.073)
				_stroke(a, b, c, seam, seam.lerp(right, 0.62).lerp(b, 0.08), right, ore.lightened(0.12), 0.054)
			vein = next
			if size.y > 1.0:
				var pos := d.lerp(e, 0.55) if i % 2 else left
				var r := _rng.randf_range(0.13, 0.22)
				_block(pos.lerp(p + Vector3.UP * pos.y, 0.12) - Vector3.UP * r * 0.4,
						Vector3(r, r * 1.33, r * 0.81), ore, 0.32, 5)
		elif i % 3 == 1 and kind != "crystal":
			_moss(d, e, f)
			_moss(f, e, top)


func _stroke(a: Vector3, b: Vector3, c: Vector3, start: Vector3, mid: Vector3, end: Vector3, tint: Color, width: float) -> void:
	var n := (c - a).cross(b - a).normalized()
	var span := minf(a.distance_to(b), b.distance_to(c))
	var lift := n * span * 0.004
	var edge := n.cross(end - start).normalized() * width * span
	mid += lift
	start += lift
	end += lift
	var tail := edge * 0.42
	_face(start + tail, mid + edge, mid - edge, tint, true)
	_face(start + tail, mid - edge, start - tail, tint, true)
	_face(mid - edge, mid + edge, end, tint, true)


func _moss(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	var center := a * 0.32 + b * 0.28 + c * 0.4 + n * a.distance_to(b) * 0.007
	var ring := PackedVector3Array()
	for i in 10:
		var angle := TAU * i / 10
		var radius := 0.22 if i % 2 else 0.32
		var offset := (b - a) * cos(angle) + (c - (a + b) * 0.5) * sin(angle)
		ring.append(center + offset * radius * _rng.randf_range(0.68, 1.0))
	for i in ring.size():
		_face(ring[i - 1], ring[i], center, Color("626d40") * _rng.randf_range(0.82, 1.11), true)


func _crystals(variant: int) -> void:
	var spread := 0.23 + 0.045 * (variant % 4)
	for i in 5 + variant % 3:
		var axis := _dir(i * 2.4)
		var base := axis * (0.39 if i else 0.04) + Vector3.UP * 0.46
		var length := _rng.randf_range(0.63, 1.08) if i else 1.24 + 0.09 * (variant % 4)
		var radius := 0.16 * length
		var neck := base + Vector3.UP * length * 0.78 + axis * (spread if i else 0.08 + 0.04 * variant)
		var tip := neck + (neck - base) * 0.28
		for j in 5:
			var u := _dir((j - 1) * TAU / 5) * radius
			var v := _dir(j * TAU / 5) * radius
			var color: Color = AMETHYST[(i + j) % 4]
			_face(base, base + v, base + u, color, false, 0.3)
			_face(base + u, base + v, neck + v, color, false, 0.65)
			_face(base + u, neck + v, neck + u, color, false, 0.65)
			_face(neck + u, neck + v, tip, color.lightened(0.31), false, 0.95)
