extends RefCounted
## Bind space in metres, nose along +X. All parts share a vertex-coloured surface.
## Each rigid section rotates around its anatomical joint in WildlifeRig.
enum { BODY, NECK, HEAD, TAIL, LEFT_EAR, RIGHT_EAR, LEGS }
const BONES := LEGS + 4 * 3
const BLACK := Color("211b1e")
const IVORY := Color("f5dfb4")
const CHESTNUT := Color("ae6133")
const FAWN := Color("da9354")
const COAT := Color("59443a")
const MANE := Color("392f30")
static var _cache := {}

var _indices := PackedInt32Array()
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _bone := BODY


static func model(boar: bool) -> ArrayMesh:
	if not _cache.has(boar):
		var builder = new()
		_cache[boar] = builder._build(boar)
	return _cache[boar]


static func hip(boar: bool, i: int) -> Vector3:
	var side := 1 if i % 2 else -1
	var fore := i < 2
	if boar:
		return Vector3(0.35 if fore else -0.37, 0.61, 0.154 * side)
	return Vector3(0.40 if fore else -0.43, 0.94, 0.133 * side)


static func knee(boar: bool, i: int) -> Vector3:
	var p := hip(boar, i)
	p.x += (0.052 if i < 2 else -0.135) * (0.82 if boar else 1.0)
	p.y = 0.27 if boar else 0.45
	return p


static func ankle(boar: bool, i: int) -> Vector3:
	var p := hip(boar, i)
	p.y = 0.083
	return p


func _build(boar: bool) -> ArrayMesh:
	if boar:
		_boar()
	else:
		_stag()
	for i in 4:
		_leg(boar, i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for i in _normals.size():
		_normals[i] = _normals[i].normalized()
	arrays[Mesh.ARRAY_INDEX] = _indices
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.91
	mat.metallic_specular = 0.12
	mesh.surface_set_material(0, mat)
	return mesh


func _vertex(point: Vector3, tint: Color) -> void:
	_points.append(point)
	_normals.append(Vector3.ZERO)
	_colors.append(tint)
	_bones.append_array(PackedInt32Array([_bone, 0, 0, 0]))
	_weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))


## Angle weighting keeps a diagonal across a quad from biasing the light.
func _triangle(a: int, b: int, c: int) -> void:
	var ab := _points[b] - _points[a]
	var ac := _points[c] - _points[a]
	var n := ac.cross(ab).normalized()
	var alpha := ab.angle_to(ac)
	var beta := (-ab).angle_to(ac - ab)
	_normals[a] += n * alpha
	_normals[b] += n * beta
	_normals[c] += n * (PI - alpha - beta)
	_indices.append_array(PackedInt32Array([a, b, c]))


## Adjacent rings share both normals and pigment. Separate parts never
## weld across joints, even when their vertices coincide in the rest pose.
func _join(center: Vector3, sides: int, first: bool, last: bool) -> void:
	var start := _points.size() - sides
	var cap := start - 1 if first else _points.size()
	if last:
		_vertex(center, _colors[start])
	for j in sides:
		var a := start + j
		var b := start + (j + 1) % sides
		if first:
			_triangle(cap, a, b)
		else:
			_triangle(a - sides, a, b)
			_triangle(a - sides, b, b - sides)
		if last:
			_triangle(cap, b, a)


## Sections are (x, y, vertical radius, half width).
func _profile(rows: Array, coat: Color, belly: Color, z := 0.0, sides := 14) -> void:
	for i in rows.size():
		var r: Vector4 = rows[i]
		var p := Vector3(r.x, r.y, z)
		if i == 0:
			_vertex(p, coat)
		for j in sides:
			var a := j * TAU / sides
			var h := cos(a)
			var color := coat.lerp(belly, smoothstep(0.42, 0.96, -h))
			color = color.darkened(maxf(0.0, h - 0.52) * 0.39)
			_vertex(p + Vector3(0, h * r.z, sin(a) * r.w), color)
		_join(p, sides, i == 0, i == rows.size() - 1)


## Tapered cross sections around a 3D centreline, with a continuous frame.
func _tube(path: Array, radii: Array, coat: Color, tip: Color, sides := 6, width := 1.0) -> void:
	var lateral := Vector3.BACK
	for i in path.size():
		var p: Vector3 = path[i]
		if i == 0:
			_vertex(p, coat)
		var axis: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(lateral.dot(axis)) > 0.97:
			lateral = Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP
		lateral = lateral.slide(axis).normalized()
		var up := lateral.cross(axis)
		var color := coat.lerp(tip, float(i) / (path.size() - 1))
		for j in sides:
			var a := j * TAU / sides
			_vertex(p + (up * cos(a) + lateral * sin(a) * width) * float(radii[i]), color)
		_join(p, sides, i == 0, i == path.size() - 1)


func _eye(p: Vector3, side: int, r: float) -> void:
	var out := Vector3(0.34, 0, side).normalized()
	_tube([p - out * r, p, p + out * r * 0.45], [r, r * 1.19, r * 0.78], BLACK, BLACK, 8)
	var glint := p + out * r * 0.53 + Vector3(r * 0.32, r * 0.31, 0)
	_tube([glint, glint + out * 0.003], [r * 0.24, r * 0.13], IVORY, Color.WHITE, 5)


func _stag() -> void:
	_profile([Vector4(-0.664, 1.01, 0.12, 0.114), Vector4(-0.55, 0.98, 0.235, 0.213),
		Vector4(-0.39, 0.963, 0.263, 0.242), Vector4(-0.18, 0.955, 0.222, 0.192),
		Vector4(0.1, 0.929, 0.258, 0.237), Vector4(0.34, 0.96, 0.288, 0.234),
		Vector4(0.51, 0.967, 0.242, 0.18), Vector4(0.594, 0.98, 0.137, 0.104)], CHESTNUT, Color("f0ca95"))
	_profile([Vector4(-0.695, 1.02, 0.08, 0.095), Vector4(-0.63, 1.03, 0.162, 0.174),
		Vector4(-0.546, 1.04, 0.147, 0.201)], Color("f4d5a0"), IVORY)
	_bone = TAIL
	_tube([Vector3(-0.59, 1.14, 0), Vector3(-0.714, 1.057, 0), Vector3(-0.732, 0.912, 0)],
		[0.043, 0.059, 0.009], CHESTNUT, Color("ffedc8"), 7, 1.24)
	_bone = NECK
	_tube([Vector3(0.334, 0.94, 0), Vector3(0.462, 1.141, 0), Vector3(0.566, 1.32, 0), Vector3(0.704, 1.535, 0)],
		[0.24, 0.228, 0.158, 0.119], Color("76402b"), Color("a96037"), 10, 0.82)
	_tube([Vector3(0.613, 1.17, 0), Vector3(0.685, 1.313, 0), Vector3(0.782, 1.428, 0)],
		[0.041, 0.067, 0.044], Color("e6ad71"), IVORY, 7, 1.28)
	for i in 4:
		var p := Vector3(0.553 + i * 0.035, 1.0 + i * 0.076, 0)
		_tube([p, p + Vector3(0.05, -0.125, 0)], [0.072, 0.004], CHESTNUT, Color("81402b"), 5)
	_bone = HEAD
	_profile([Vector4(0.582, 1.55, 0.09, 0.085), Vector4(0.706, 1.543, 0.157, 0.14),
		Vector4(0.813, 1.507, 0.148, 0.126), Vector4(0.916, 1.448, 0.092, 0.084),
		Vector4(1.04, 1.383, 0.068, 0.075)], Color("b76c3c"), IVORY)
	_profile([Vector4(1.008, 1.406, 0.042, 0.074), Vector4(1.055, 1.398, 0.047, 0.076),
		Vector4(1.081, 1.386, 0.032, 0.054)], BLACK, Color("423336"), 0.0, 8)
	for s in [-1, 1]:
		_bone = HEAD
		_eye(Vector3(0.822, 1.543, 0.121 * s), s, 0.027)
		_tube([Vector3(0.749, 1.59, 0.115 * s), Vector3(0.817, 1.579, 0.125 * s), Vector3(0.864, 1.55, 0.106 * s)],
			[0.008, 0.016, 0.004], FAWN, IVORY, 5)
		_tube([Vector3(0.933, 1.391, 0.07 * s), Vector3(1.041, 1.361, 0.067 * s)], [0.006, 0.004], BLACK, BLACK, 4)
		_antler(s)
		_bone = LEFT_EAR if s < 0 else RIGHT_EAR
		var root := Vector3(0.66, 1.585, 0.079 * s)
		var middle := Vector3(0.595, 1.67, 0.228 * s)
		var tip := Vector3(0.508, 1.765, 0.326 * s)
		_tube([root, middle, tip], [0.031, 0.075, 0.003], CHESTNUT, Color("753e2c"), 6, 0.7)
		_tube([root + Vector3.RIGHT * 0.02, middle + Vector3.RIGHT * 0.035, tip.lerp(middle, 0.17) + Vector3.RIGHT * 0.015],
			[0.012, 0.05, 0.003], IVORY, Color("e5ad87"), 5, 0.58)


func _antler(s: int) -> void:
	var base := Vector3(0.705, 1.642, 0.079 * s)
	var brow := Vector3(0.673, 1.785, 0.153 * s)
	var fork := Vector3(0.508, 1.96, 0.283 * s)
	var crown := Vector3(0.325, 2.127, 0.331 * s)
	var horn := Color("98653f")
	_tube([base, brow, fork, crown, Vector3(0.265, 2.335, 0.29 * s)], [0.047, 0.037, 0.032, 0.022, 0.002], horn, IVORY, 7)
	_tube([brow, Vector3(0.81, 1.864, 0.192 * s), Vector3(0.885, 1.99, 0.147 * s)], [0.029, 0.019, 0.002], horn, IVORY)
	_tube([fork, Vector3(0.606, 2.061, 0.33 * s), Vector3(0.621, 2.234, 0.296 * s)], [0.026, 0.018, 0.002], horn, IVORY)
	_tube([crown, Vector3(0.402, 2.238, 0.362 * s), Vector3(0.411, 2.334, 0.339 * s)], [0.021, 0.013, 0.002], horn, IVORY)


func _boar() -> void:
	_profile([Vector4(-0.623, 0.628, 0.122, 0.16), Vector4(-0.49, 0.636, 0.261, 0.243),
		Vector4(-0.277, 0.623, 0.301, 0.28), Vector4(0.01, 0.649, 0.339, 0.323),
		Vector4(0.246, 0.687, 0.366, 0.339), Vector4(0.429, 0.669, 0.335, 0.3),
		Vector4(0.579, 0.636, 0.225, 0.204)], COAT, Color("89715b"), 0.0, 16)
	for i in 12:
		var x := -0.34 + 0.074 * i
		var y := 0.98 - 0.36 * (x - 0.27) * (x - 0.27)
		var p := Vector3(x, y, 0)
		_tube([p, p + Vector3(-0.108, 0.123 + 0.032 * sin(i * 17), 0)], [0.107, 0.003], COAT, MANE, 5, 1.26)
	_bone = TAIL
	_tube([Vector3(-0.53, 0.79, 0), Vector3(-0.689, 0.733, 0), Vector3(-0.738, 0.554, 0.043),
		Vector3(-0.787, 0.481, 0.092)], [0.031, 0.021, 0.019, 0.008], COAT, BLACK)
	_tube([Vector3(-0.731, 0.563, 0.041), Vector3(-0.778, 0.497, 0.085), Vector3(-0.831, 0.426, 0.112)],
		[0.019, 0.04, 0.002], MANE, BLACK)
	_bone = HEAD
	_profile([Vector4(0.388, 0.699, 0.225, 0.233), Vector4(0.571, 0.646, 0.273, 0.254),
		Vector4(0.698, 0.584, 0.211, 0.22), Vector4(0.81, 0.516, 0.147, 0.156),
		Vector4(0.964, 0.482, 0.089, 0.111)], Color("675147"), Color("9a7960"))
	_profile([Vector4(0.937, 0.491, 0.086, 0.107), Vector4(0.99, 0.494, 0.105, 0.126),
		Vector4(1.024, 0.493, 0.081, 0.115)], Color("473537"), Color("8c5f50"))
	for s in [-1, 1]:
		_bone = HEAD
		_tube([Vector3(1.02, 0.509, 0.057 * s), Vector3(1.032, 0.514, 0.057 * s)], [0.032, 0.023], BLACK, BLACK, 7, 0.78)
		_eye(Vector3(0.721, 0.66, 0.201 * s), s, 0.024)
		_tube([Vector3(0.628, 0.736, 0.194 * s), Vector3(0.717, 0.698, 0.2 * s), Vector3(0.776, 0.656, 0.166 * s)],
			[0.041, 0.024, 0.004], MANE, Color("98816d"), 5)
		_tube([Vector3(0.773, 0.45, 0.145 * s), Vector3(0.925, 0.427, 0.115 * s)], [0.009, 0.006], BLACK, BLACK, 4)
		_tube([Vector3(0.779, 0.421, 0.128 * s), Vector3(0.854, 0.463, 0.182 * s),
			Vector3(0.895, 0.538, 0.218 * s), Vector3(0.878, 0.624, 0.243 * s)],
			[0.04, 0.034, 0.022, 0.002], Color("b59368"), IVORY, 7)
		for j in 3:
			var p := Vector3(0.618 - j * 0.062, 0.615 + j * 0.035, (0.211 + j * 0.012) * s)
			_tube([p, p + Vector3(-0.096, -0.152, 0.052 * s)], [0.064, 0.003], COAT, MANE, 5)
		_bone = LEFT_EAR if s < 0 else RIGHT_EAR
		var base := Vector3(0.551, 0.814, 0.142 * s)
		var mid := Vector3(0.527, 0.906, 0.208 * s)
		var tip := Vector3(0.477, 1.036, 0.31 * s)
		_tube([base, mid, tip], [0.071, 0.085, 0.006], COAT, MANE, 6, 0.83)
		_tube([base + Vector3.RIGHT * 0.05, mid + Vector3.RIGHT * 0.036, tip.lerp(mid, 0.25) + Vector3.RIGHT * 0.019],
			[0.028, 0.054, 0.003], Color("9e7261"), Color("845552"), 5)


func _leg(boar: bool, i: int) -> void:
	var top := hip(boar, i)
	var joint := knee(boar, i)
	var foot := ankle(boar, i)
	var fore := i < 2
	var coat := COAT if boar else CHESTNUT
	var sock := MANE if boar else Color("78422d")
	var bend := top.lerp(joint, 0.51) + Vector3.RIGHT * (-0.066 if fore else 0.13)
	_bone = LEGS + i * 3
	_tube([top + Vector3.UP * 0.124, top, bend, joint, joint + Vector3.DOWN * 0.037],
		[0.084, 0.143 if fore else 0.18, 0.088 if fore else 0.117, 0.059, 0.038], coat, sock, 8, 0.76)
	_bone += 1
	_tube([joint + Vector3.UP * 0.034, joint, joint.lerp(foot, 0.64), foot + Vector3(-0.015, 0.026, 0), foot],
		[0.035, 0.056, 0.035, 0.043, 0.037], sock, MANE if boar else Color("b7794f"), 7)
	_bone += 1
	for s in [-1, 1]:
		var p := foot + Vector3(0, 0, 0.022 * s)
		_tube([p + Vector3.UP * 0.02, p + Vector3(0.017, -0.03, 0), p + Vector3(0.027, -0.085, 0.006 * s)],
			[0.034, 0.063, 0.074], Color("493430"), BLACK, 6, 0.44)
