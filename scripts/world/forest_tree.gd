extends RefCounted
## A small library of trees built once per process. Geometry is in metres, with Y scaled
## on the mesh child only. The parent stays at ground level for shaking and falling.

enum { SPRUCE, PINE, OAK, WILLOW }
const NAMES := ["Świerk", "Sosna", "Dąb", "Wierzba"]
const BONUS := ["resin", "resin", "hardwood", ""]
const BARK := [Color("675044"), Color("76533e"), Color("604a38"), Color("63574b")]
const LEAVES := [Color("39574b"), Color("45573a"), Color("757337"), Color("405d50")]
const SIDES := 12
const STEP := TAU / SIDES
const FOOT := 0.57
const FORK := 2.32
const BASE_RADIUS := 0.425
const NECK_RADIUS := 0.363

static var _meshes := {}
static var _distant := {}
var _outline: RefCounted
static var _material: StandardMaterial3D

var _rng := RandomNumberGenerator.new()
var _bark := PackedColorArray()
var _wood: Color
var _green: Color
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _main := PackedInt32Array()
var _fine := PackedInt32Array()


static func height_scale(h: float) -> float:
	return 0.89 + (h - 4.5) * 0.1


static func mark_radius(w: Vector2, h: float) -> float:
	# Intersect the actual twelve flat faces, including vertical taper and instance scale.
	var radius := lerpf(BASE_RADIUS, NECK_RADIUS, inverse_lerp(FOOT, FORK, w.y / height_scale(h)))
	return radius * cos(STEP * 0.5) / cos(fposmod(w.x, STEP) - STEP * 0.5) + 0.012


func plant(parent: Node3D, species: int, size: float, h: float) -> void:
	var variant := species + (4 if size > 1.025 else 0)
	if not _meshes.has(variant):
		_meshes[variant] = _build(variant)
	var tree := MeshInstance3D.new()
	tree.mesh = _meshes[variant]
	tree.scale.y = height_scale(h)
	parent.add_child(tree)


static func horizon(tree: MeshInstance3D) -> MeshInstance3D:
	var distant := MeshInstance3D.new()
	distant.mesh = _distant[tree.mesh]
	distant.scale = tree.scale
	distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	distant.visibility_range_begin = 132.0
	distant.visibility_range_begin_margin = 18.0
	distant.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return distant


func _build(variant: int) -> ArrayMesh:
	_rng.seed = 713 + 917 * variant
	var species := variant % 4
	_wood = BARK[species]
	_green = LEAVES[species]
	if variant >= 4:
		_green = _green.lerp(Color("717845"), 0.2)
		_wood = _wood.darkened(0.08)
	# Reuse exact crown positions and colors without consuming extra seed draws.
	_outline = new()
	_outline._stem(Vector3.ZERO, Vector3.UP * FORK, BASE_RADIUS, NECK_RADIUS, _wood)
	_trunk()
	if species in [SPRUCE, PINE]:
		_pitch()
	match species:
		SPRUCE: _spruce()
		PINE: _pine()
		OAK: _oak()
		WILLOW: _willow()
	var tree := _surface()
	_distant[tree] = _outline._surface()
	return tree


func _surface() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _main + _fine
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not _material:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.96
		_material.metallic_specular = 0.09
	mesh.surface_set_material(0, _material)
	return mesh


func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color, fine := false) -> void:
	var n := (c - a).cross(b - a).normalized()
	var indices := _fine if fine else _main
	indices.append(_points.size())
	indices.append(_points.size() + 1)
	indices.append(_points.size() + 2)
	_points.append(a)
	_points.append(b)
	_points.append(c)
	for i in 3:
		_normals.append(n)
		_colors.append(tint)


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


func _flare(i: int) -> Vector3:
	# Continue the trunk taper down to a staggered edge above the roots.
	var y := FOOT - 0.1 + 0.105 * sin(i * STEP * 5.0)
	var radius := lerpf(BASE_RADIUS, NECK_RADIUS, inverse_lerp(FOOT, FORK, y))
	return _dir(i * STEP) * radius + Vector3.UP * y


func _trunk() -> void:
	# Fluted buttress below the chopping band. Narrow splits follow the grain up each face.
	for i in SIDES:
		var d := _dir(i * STEP)
		var e := _dir((i + 1) * STEP)
		var a := d * (0.49 if i % 2 else 0.67) - Vector3.UP * 0.12
		var b := e * (0.67 if i % 2 else 0.49) - Vector3.UP * 0.12
		var c := _flare(i)
		var f := _flare(i + 1)
		var g := d * NECK_RADIUS + Vector3.UP * FORK
		var h := e * NECK_RADIUS + Vector3.UP * FORK
		var bark := _wood.darkened(_rng.randf_range(-0.09, 0.16))
		var moss := bark.lerp(Color("44512e"), _rng.randf_range(0.07, 0.56))
		_face(Vector3.DOWN * 0.12, b, a, bark.darkened(0.24))
		_face(a, b, f, moss.darkened(0.12))
		_face(a, f, c, moss.darkened(0.08))
		_face(c, f, h, bark)
		_face(c, h, g, bark)
		_bark.append(bark)
		var lift := (d + e) * 0.0016
		if i % 4 == 2:
			var center := c.lerp(f, 0.5).lerp(g.lerp(h, 0.5), _rng.randf_range(0.16, 0.82))
			_knot(center, (e - d).normalized(), lift, bark)
		for j in 4:
			var u := _rng.randf_range(0.13, 0.87)
			var v := _rng.randf_range(0.12, 0.85)
			var length := _rng.randf_range(0.065, 0.33)
			var mid := c.lerp(f, u).lerp(g.lerp(h, u), v) + (d + e) * 0.003
			var edge := (e - d) * _rng.randf_range(0.025, 0.068)
			var top := c.lerp(f, u + 0.07).lerp(g.lerp(h, u + 0.07), minf(v + length, 1.0)) + lift
			var bottom := c.lerp(f, u - 0.08).lerp(g.lerp(h, u - 0.08), maxf(v - length, 0.0)) + lift
			var tone := bark.darkened(_rng.randf_range(0.13, 0.32))
			_face(bottom, mid, mid - edge, tone, true)
			_face(mid - edge, mid, top, tone, true)
			_face(bottom, mid + edge, mid, bark.darkened(-0.12), true)
			_face(mid, mid + edge, top, bark.darkened(-0.09), true)
		if i % 2 == 0:
			var tip := d * _rng.randf_range(0.84, 1.17) - Vector3.UP * 0.09
			var heel := d * 0.55 + Vector3.UP * _rng.randf_range(0.07, 0.24)
			var bend := (e - d) * _rng.randf_range(-0.39, 0.46)
			_limb([d * 0.21 + Vector3.UP * 0.51, heel, tip + bend], [0.19, 0.15, 0.036], 5)
			if i % 4 == 0:
				_limb([heel, tip - bend * 0.8 - Vector3.UP * 0.04], [0.096, 0.024], 4, true)
	# Broken boughs and pale end grain, above the highest possible mark.
	for i in 2:
		var d := _dir(i * 3.3 + _rng.randf_range(-0.6, 0.6))
		var p := Vector3.UP * (2.38 + 0.31 * i)
		_limb([p, p + d * 0.48 + Vector3.UP * 0.14,
				p + d * _rng.randf_range(0.58, 0.83) + Vector3.UP * 0.33], [0.115, 0.079, 0.057], 5, true)


## Oval scars from old branches. Follow the taper so the outer lip stays on the bark.
func _knot(center: Vector3, side: Vector3, lift: Vector3, bark: Color) -> void:
	var up := Vector3.UP - lift.normalized() * (BASE_RADIUS - NECK_RADIUS) / (FORK - FOOT)
	var p := center + lift * 2.4
	for j in 7:
		var a := j * TAU / 7.0
		var b := (j + 1) * TAU / 7.0
		var u := side * cos(a) * 0.073 + up * sin(a) * 0.14
		var v := side * cos(b) * 0.073 + up * sin(b) * 0.14
		var rim := bark.darkened(0.21 if sin(a) > 0 else -0.21)
		_face(p, p + u * 0.61, p + v * 0.61, bark.darkened(0.38), true)
		_face(p + u * 0.61, p + u - lift, p + v - lift, rim, true)
		_face(p + u * 0.61, p + v - lift, p + v * 0.61, rim, true)


## Amber beads following the grain. Shallow enough to stay behind the chopping mark.
func _pitch() -> void:
	for i in [1, 5, 9]:
		var d := _dir((i + 0.5) * STEP)
		var side := d.cross(Vector3.UP)
		for j in 2:
			var y := 1.12 + 0.46 * sin(i * 3.8) + j * 0.13
			var radius := lerpf(BASE_RADIUS, NECK_RADIUS, inverse_lerp(FOOT, FORK, y))
			var p := d * (radius * cos(STEP * 0.5) + 0.005) + Vector3.UP * y + side * (0.062 * j - 0.03)
			var up := Vector3.UP - d * 0.034
			var a := p + up * (0.29 - j * 0.15)
			var b := p - up * 0.063
			var edge := side * (0.037 - j * 0.012)
			var mid := p + d * 0.006
			_face(a, p - edge, mid, Color("dd8526"), true)
			_face(mid, p - edge, b, Color("ffc552"), true)
			_face(a, mid, p + edge, Color("a65019"), true)
			_face(mid, b, p + edge, Color("d67915"), true)


func _split(a: Vector3, b: Vector3, c: Vector3, width: Vector3, bark: Color) -> void:
	var shadow := bark.darkened(0.26)
	var rim := bark.darkened(-0.1)
	_face(a, b, b - width, shadow, true)
	_face(b - width, b, c, shadow, true)
	_face(a, b + width, b, rim, true)
	_face(b, b + width, c, rim, true)


## A single bent, tapered branch with shared cross sections at the elbows.
func _stem(p: Vector3, q: Vector3, r: float, top: float, tint: Color) -> void:
	var axis := (q - p).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := u.cross(axis)
	for i in 4:
		var a := u.rotated(axis, -i * PI / 2.0)
		var b := v.rotated(axis, -i * PI / 2.0)
		_face(p + a * r, p + b * r, q + b * top, tint)
		_face(p + a * r, q + b * top, q + a * top, tint)


func _limb(path: Array, radii: Array, sides := 6, fine := false) -> void:
	if radii[0] >= 0.14:
		for i in range(1, path.size()):
			_outline._stem(path[i - 1], path[i], radii[i - 1], radii[i], _wood)
	var leader := sides == SIDES
	var prev := PackedVector3Array()
	var u := Vector3.RIGHT
	for i in path.size():
		var p: Vector3 = path[i]
		var axis: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if leader:
			axis = Vector3.UP
		if absf(axis.dot(u)) > 0.96:
			u = Vector3.BACK
		u = u.slide(axis).normalized()
		var v := u.cross(axis)
		var ring := PackedVector3Array()
		for j in sides:
			var a := j * TAU / sides
			ring.append(p + (u * cos(a) + v * sin(a)) * radii[i])
		if i > 0:
			for j in sides:
				var k := (j + 1) % sides
				var tint := _bark[j] if leader else _wood.darkened(0.06 * (j % 3))
				_face(prev[j], prev[k], ring[k], tint, fine)
				_face(prev[j], ring[k], ring[j], tint, fine)
				if (leader and i <= 2) or (not leader and j % 2 == 0 and i == 1 and radii[0] >= 0.135 and path[0].y > 2.0):
					var edge := prev[k] - prev[j]
					var lift := (ring[j] - prev[j]).cross(edge).normalized() * 0.005
					var t := 0.28 + 0.43 * fposmod(j * 0.618 + i * 0.31, 1.0)
					var start := prev[j].lerp(prev[k], t) + lift
					var end := ring[j].lerp(ring[k], t) + lift
					var width := edge * 0.086
					var mid := start.lerp(end, 0.31 + 0.08 * (j % 4))
					_split(start.lerp(end, 0.06), mid, end, width, tint)
					if leader and i == 1:
						# Carry the fissure over the bend using the same edge on both sides.
						var joint := prev[j].lerp(prev[k], 1.0 - t) + Vector3.UP.cross(edge.normalized()) * 0.006
						var low := _flare(j).lerp(_flare(k), 1.0 - t)
						var high := ring[j].lerp(ring[k], 1.0 - t)
						_split(joint.lerp(low, 0.21), joint, joint.lerp(high, 0.52), width, tint)
				if fine and i == path.size() - 1:
					_face(p, ring[j], ring[k], _wood.lerp(Color("ba945d"), 0.65), fine)
		prev = ring

## Uneven skirt, offset shoulders and a broken outline. The lower facets stay cool
## while the outer, upward-facing shoots pick up a little yellow-green.
func _tuft(p: Vector3, size: Vector3, angle: float, tone: Color, fine := false) -> void:
	var sides := 5 if fine else 8
	var u := _dir(angle) * size.x
	var v := _dir(angle + PI / 2.0) * size.z
	var up := Vector3.UP * size.y
	var rim := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var peak := p + up + u * _rng.randf_range(-0.3, 0.3)
	var base := p - up * 0.68
	var corners := [p + u, p + v, p - u, p - v]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		_outline._face(base, b, a, tone.darkened(0.2))
		_outline._face(a, b, peak, tone)
	for i in sides:
		var a := (i + _rng.randf_range(-0.18, 0.18)) * TAU / sides
		var ray := u * cos(a) + v * sin(a)
		rim.append(p + ray * _rng.randf_range(0.82, 1.22) - up * _rng.randf_range(0.0, 0.53))
		shoulder.append(p + ray * _rng.randf_range(0.49, 0.84) + up * _rng.randf_range(0.4, 0.78))
	for i in sides:
		var k := (i + 1) % sides
		var tint := tone.darkened(_rng.randf_range(-0.08, 0.09))
		_face(base, rim[k], rim[i], tint.darkened(0.26), fine)
		_face(rim[i], rim[k], shoulder[k], tint.darkened(0.09), fine)
		_face(rim[i], shoulder[k], shoulder[i], tint, fine)
		_face(peak, shoulder[i], shoulder[k], tint.lerp(Color("99a45c"), 0.14), fine)


## A drooping evergreen spray. Paired, splayed tips break up the edges of the bough.
func _spray(p: Vector3, a: float, span: float, tone: Color, fine := false) -> void:
	var d := _dir(a) * span
	var side := _dir(a + PI / 2.0) * span
	var y := Vector3.UP * span
	var start := p + y * 0.16
	var crest := p + d * 0.4 + y * 0.27
	var belly := p + d * 0.47 - y * 0.21
	var tip := p + d - y * _rng.randf_range(0.21, 0.42)
	var outline := [start, p + d * 0.27 - side * 0.32, p + d * 0.72 - side * 0.38 - y * 0.27,
		p + d * 0.64 - side * 0.14 - y * 0.07, tip, p + d * 0.61 + side * 0.13 - y * 0.08,
		p + d * 0.77 + side * 0.31 - y * 0.24, p + d * 0.23 + side * 0.33]
	if not fine:
		var corners := [start, outline[2], tip, outline[6]]
		for i in 4:
			_outline._face(crest, corners[i], corners[(i + 1) % 4], tone)
			_outline._face(belly, corners[(i + 1) % 4], corners[i], tone.darkened(0.2))
	for i in outline.size():
		var j := (i + 1) % outline.size()
		_face(crest, outline[i], outline[j], tone.darkened(_rng.randf_range(-0.12, 0.08)), fine)
		_face(belly, outline[j], outline[i], tone.darkened(0.22), fine)


func _spruce() -> void:
	_limb([Vector3.UP * FORK, Vector3(0.07, 4.1, 0), Vector3(-0.12, 6, 0), Vector3(0.12, 7.59, 0)],
			[NECK_RADIUS, 0.245, 0.15, 0.04], SIDES)
	for i in 32:
		var t := i / 32.0
		var p := Vector3.UP * (3.27 + 4.18 * t)
		var a := 2.4 * i + _rng.randf_range(-0.25, 0.25)
		var r := (2.08 - 1.31 * t) * _rng.randf_range(0.79, 1.14)
		var color := _green.darkened(0.16 - t * 0.29 + _rng.randf_range(-0.06, 0.06))
		if i < 13:
			_limb([p - Vector3.UP * 0.31, p + _dir(a) * r * 0.42 - Vector3.UP * 0.23,
					p + _dir(a) * r * 0.79], [0.09, 0.062, 0.014], 4)
		_spray(p, a, r, color)
		_spray(p + _dir(a) * r * 0.34 + Vector3.UP * 0.09, a + 0.46, r * 0.66, color.darkened(-0.1), true)
	for i in 8:
		_spray(Vector3(0.07, 7.31 + i * 0.09, 0), i * 2.4, 0.73 - i * 0.055, _green)
	_tuft(Vector3(0.08, 7.48, 0), Vector3(0.24, 0.81, 0.21), 0.0, _green)


func _pine() -> void:
	# A crooked leader and flat, wind-combed shelves with gaps between the tiers.
	var path := [Vector3.UP * FORK, Vector3(-0.24, 3.25, 0), Vector3(0.28, 4.32, -0.07),
			Vector3(0.12, 5.3, 0.12), Vector3(0.72, 6.24, 0)]
	_limb(path, [NECK_RADIUS, 0.31, 0.245, 0.16, 0.064], SIDES)
	for i in 9:
		var a := i * 2.4 + _rng.randf_range(-0.33, 0.33)
		var d := _dir(a)
		var p: Vector3 = path[1 + i / 3]
		var elbow := p + d * _rng.randf_range(0.65, 1.04) + Vector3.UP * _rng.randf_range(0.02, 0.46)
		var end := p + d * _rng.randf_range(1.13, 1.71) + Vector3(0.29, 0.64 + 0.19 * (i % 3), 0)
		_limb([p, elbow, end], [0.16, 0.095, 0.04])
		var color := _green.darkened(0.14 - 0.03 * i)
		for j in 3:
			var ray := a - 0.97 + j
			_spray(end + _dir(ray) * 0.54, ray, _rng.randf_range(0.62, 1.12), color, true)
		_tuft(end, Vector3(0.96, 0.6, 0.93), a, color)
		_tuft(end + d * 0.64 - Vector3.UP * 0.21, Vector3(0.72, 0.39, 0.56), a, color, true)
		_tuft(end - d * 0.59 + Vector3.UP * 0.24, Vector3(0.78, 0.5, 0.74), a, color.darkened(-0.09))
	_tuft(path.back(), Vector3(1.33, 0.9, 1.28), 0.2, _green.darkened(-0.1))


func _oak() -> void:
	_limb([Vector3.UP * FORK, Vector3(0.22, 3.1, 0), Vector3(-0.24, 4.4, 0.14), Vector3(0, 5.37, 0)],
			[NECK_RADIUS, 0.36, 0.26, 0.11], SIDES)
	for i in 6:
		var a := i * 2.4 + _rng.randf_range(-0.22, 0.22)
		var d := _dir(a)
		var side := _dir(a + PI / 2.0)
		var p := Vector3.UP * (2.44 + i * 0.29)
		var elbow := p + d * 0.74 + Vector3.UP * 0.53
		var bend := elbow + d * 0.67 + side * 0.32 + Vector3.UP * _rng.randf_range(-0.1, 0.28)
		var end := bend + d * _rng.randf_range(0.04, 0.58) + Vector3.UP * 0.88
		_limb([p, elbow, bend, end], [0.24, 0.19, 0.138, 0.07])
		var fork := elbow + d * 0.64 - side * 0.74 + Vector3.UP * 0.94
		_limb([elbow, elbow - side * 0.51 + Vector3.UP * 0.38, fork], [0.13, 0.09, 0.04], 5)
		var color := _green.darkened(_rng.randf_range(-0.04, 0.18))
		if i % 2 == 0:
			var twig := bend + d * 0.61 - side * 0.18
			_limb([bend, twig, twig + d * 0.39 + Vector3.UP * 0.35], [0.084, 0.046, 0.012], 5, true)
			_limb([twig, twig - side * 0.25 + Vector3.UP * 0.18], [0.036, 0.009], 4, true)
		for j in 3:
			var offset := _dir(a + j * 1.23 - 1.2) * 1.05
			_tuft(end + offset, Vector3(0.47, 0.44, 0.54), a, color.lerp(Color("be8e39"), 0.59), true)
		_tuft(end, Vector3(1.24, 1.09, 1.21), a, color)
		_tuft(fork, Vector3(0.89, 0.84, 0.87), a, color.darkened(0.1))
		_tuft(end + d * 0.82 - Vector3.UP * 0.29, Vector3(0.74, 0.64, 0.72), a, color, true)
		_tuft(end - d * 0.65 + Vector3.UP * 0.69, Vector3(1.05, 0.85, 1.12), a, color.darkened(-0.07))
	_tuft(Vector3(0, 5.73, 0), Vector3(1.52, 1.19, 1.61), 1.2, _green)


func _willow() -> void:
	# Split trunk, arching scaffold and long pendulous outer shoots.
	for i in 2:
		var s := 1.0 if i else -1.0
		var fork := Vector3(0.59 * s, 3.72 + 0.39 * s, 0.16 * s)
		var top := fork + Vector3(-0.16 * s, 1.49, 0)
		_limb([Vector3.UP * FORK, Vector3(0.24 * s, 2.87, 0), fork, top], [0.29 if i else NECK_RADIUS, 0.26, 0.18, 0.08], 8 if i else SIDES)
		_tuft(top, Vector3(1.27, 1.17, 1.31), s, _green.darkened(-0.05))
		for j in 5:
			var a := PI * i + (j - 2) * 0.73
			var d := _dir(a)
			var end := fork + d * _rng.randf_range(1.01, 1.67) + Vector3.UP * _rng.randf_range(0.45, 1.18)
			_limb([fork, fork.lerp(end, 0.57) + Vector3.UP * 0.32, end], [0.14, 0.09, 0.042], 5)
			var color := _green.darkened(_rng.randf_range(-0.07, 0.16))
			_tuft(end, Vector3(0.94, 0.93, 1.02), a, color)
			for k in 4:
				var tendril := end + _dir(a + (k - 1.5) * 0.66) * 0.62
				var length := _rng.randf_range(0.83, minf(2.42, tendril.y - 2.21))
				var angle := a + (k - 1.5) * 0.66
				var shade := color.darkened(_rng.randf_range(-0.12, 0.14))
				_trail(tendril, angle, length, shade)


func _trail(p: Vector3, a: float, length: float, tone: Color) -> void:
	var out := _dir(a)
	var side := _dir(a + PI / 2.0)
	var down := Vector3.DOWN * length
	var mid := p + out * 0.33 + down * 0.43
	var tip := p + out * 0.24 + down + side * _rng.randf_range(-0.16, 0.16)
	var neck := mid.lerp(tip, 0.68)
	_outline._face(p - side * 0.3, p + side * 0.3, tip, tone)
	_outline._face(p + side * 0.3, p - side * 0.3, tip, tone)
	var prev := PackedVector3Array()
	var lower := PackedVector3Array()
	for i in 4:
		prev.append(p + _dir(a + PI * 0.5 * i + 0.24) * 0.29)
		lower.append(neck + _dir(a + PI * 0.5 * i) * 0.115)
	for i in 4:
		var k := (i + 1) % 4
		var ridge := mid + _dir(a + PI * 0.5 * i) * 0.24
		var other := mid + _dir(a + PI * 0.5 * k) * 0.24
		var shade := tone.darkened(0.08 * i)
		_face(prev[i], ridge, other, shade)
		_face(prev[i], other, prev[k], shade)
		_face(ridge, lower[i], lower[k], shade)
		_face(ridge, lower[k], other, shade)
		_face(lower[i], tip, lower[k], shade.darkened(-0.09))
		if i % 2 == 1:
			var leaf := ridge + (ridge - mid) * 0.63 + down * _rng.randf_range(0.21, 0.52)
			_face(prev[i], leaf, other, shade.darkened(-0.11), true)
			_face(prev[i], ridge, leaf, shade, true)
