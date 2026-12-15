extends RefCounted
## Small, hand-gathered resources. One shared surface per silhouette.
static var _meshes := {}
static var _material: StandardMaterial3D

var _rng := RandomNumberGenerator.new()
var _st := SurfaceTool.new()


func place(parent: Node3D, kind: String, id: int, size: float) -> void:
	var variant := id % 6
	var key := kind + str(variant)
	if not _meshes.has(key):
		_rng.seed = 911 + variant * 173
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if kind == "branch":
			_branch(variant)
		else:
			_plant(kind == "bush", variant)
		if not _material:
			_material = StandardMaterial3D.new()
			_material.vertex_color_use_as_albedo = true
			_material.vertex_color_is_srgb = true
			_material.cull_mode = BaseMaterial3D.CULL_DISABLED
			_material.roughness = 0.96
			_material.metallic_specular = 0.08
		_st.set_material(_material)
		_st.index()
		_meshes[key] = _st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.scale = Vector3.ONE * size
	parent.add_child(mi)


func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_st.set_normal((c - a).cross(b - a).normalized())
	_st.set_color(tint)
	_st.add_vertex(a)
	_st.add_vertex(b)
	_st.add_vertex(c)


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


## A continuous tapered stem with a broken, pale end on fallen wood.
func _stem(path: Array[Vector3], radii: Array, tint: Color, wood := false) -> void:
	var sides := 6 if wood else 4
	var last := PackedVector3Array()
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		var u := axis.cross(Vector3.UP if wood else Vector3.RIGHT).normalized()
		var v := axis.cross(u)
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU * j / sides
			var offset := u * cos(angle) + v * sin(angle)
			if wood and i == path.size() - 1:
				offset += axis * _rng.randf_range(-0.45, 0.65)
			ring.append(path[i] + offset * float(radii[i]))
		for j in sides:
			if wood and i == 0:
				var a := path[i].lerp(ring[j - 1], 0.77)
				var b := path[i].lerp(ring[j], 0.77)
				_face(path[i], a, b, Color("d9af75"))
				_face(a, ring[j - 1], ring[j], tint.darkened(0.35))
				_face(a, ring[j], b, tint.darkened(0.35))
			if wood and i == path.size() - 1:
				_face(path[i], ring[j], ring[j - 1], Color("e6c187"))
			if i == 0:
				continue
			var col := tint * (0.79 + (j * 3 % 5) * 0.073)
			_face(last[j - 1], ring[j - 1], ring[j], col)
			_face(last[j - 1], ring[j], last[j], col)
			if wood and i == 2 and j % 2 == 0:
				var a := last[j - 1].lerp(last[j], 0.43)
				var b := ring[j - 1].lerp(ring[j], 0.38)
				var lift := ((a + b) - (path[i - 1] + path[i])).normalized() * 0.001
				_face(a + lift, a.lerp(b, 0.83) + lift, a.lerp(last[j], 0.39) + lift, Color("bc8e5c"))
		last = ring


func _branch(variant: int) -> void:
	var bark := Color("926347") * _rng.randf_range(0.87, 1.13)
	var sign_x := 1.0 if variant % 2 else -1.0
	var a := Vector3(-0.055 * sign_x, 0.049, -0.22)
	var b := Vector3(0.035 * sign_x, 0.068, 0.09)
	var c := Vector3(_rng.randf_range(-0.12, 0.03), 0.028, 0.33)
	_stem([Vector3(0.04, 0.054, -0.51), a, b, c, c + Vector3(0.09 * sign_x, 0.015, 0.19)],
			[0.063, 0.053, 0.046, 0.032, 0.019], bark, true)
	var elbow := b + Vector3(0.18 * sign_x, 0.008, 0.085)
	_stem([b, elbow, elbow + Vector3(sign_x * 0.12, -0.05, _rng.randf_range(0.06, 0.23))],
			[0.035, 0.026, 0.013], bark.darkened(0.08), true)
	_stem([a, a + Vector3(-sign_x * 0.14, 0.072, 0.13 + 0.04 * (variant % 3))],
			[0.032, 0.017], bark, true)
	if variant % 3:
		_stem([elbow, elbow + Vector3(sign_x * 0.12, 0.05, -0.046)], [0.018, 0.009], bark, true)


## Fold around a raised midrib, with a drooping outer point.
func _leaf(root: Vector3, d: Vector3, reach: float, rise: float, width: float, tint: Color) -> void:
	var side := Vector3.UP.cross(d) * width
	var mid := root + d * reach * 0.51 + Vector3.UP * rise
	var edge := mid - Vector3.UP * width * 0.41
	var tip := root + d * reach + Vector3.UP * rise * 0.65 + side * 0.21
	_face(root, mid, edge + side, tint)
	_face(mid, tip, edge + side, tint.lightened(0.09))
	_face(root, edge - side, mid, tint.darkened(0.16))
	_face(mid, edge - side, tip, tint)


func _plant(fiber: bool, variant: int) -> void:
	var green := Color("68753b") if fiber else Color("367b64")
	for i in (19 if fiber else 12):
		var d := _dir(i * 2.4 + _rng.randf_range(-0.22, 0.22))
		var t := i / (19.0 if fiber else 12.0)
		var reach := (0.46 if fiber else 0.33) * (1.0 - t * 0.52)
		var rise := (0.2 + t * 0.36 if fiber else 0.125 + t * 0.2)
		_leaf(Vector3.DOWN * 0.018, d, reach, rise, 0.054 if fiber else 0.078, green * (0.7 + t * 0.45))
	for i in ((6 if fiber else 3) + variant % 2):
		var d := _dir(i * 2.4)
		var h := _rng.randf_range(0.5, 0.75) if fiber else _rng.randf_range(0.34, 0.54)
		var tip := Vector3.UP * h + d * (0.09 + i * (0.035 if fiber else 0.027))
		var joint := tip * 0.57 - d * 0.05
		_stem([Vector3.DOWN * 0.022, joint, tip], [0.018, 0.014, 0.009], Color("ac934e") if fiber else green)
		_leaf(joint, d, 0.18, 0.12, 0.034, green)
		if fiber:
			_tuft(tip, d)
		else:
			_flower(tip)


func _tuft(tip: Vector3, d: Vector3) -> void:
	for i in 5:
		var side := _dir(i * TAU / 5)
		var a := tip + side * 0.052 + Vector3.UP * 0.056
		var b := tip + _dir((i + 1) * TAU / 5) * 0.052 + Vector3.UP * 0.056
		var point := tip + d * 0.035 + Vector3.UP * 0.145
		var tuft := (a + b) * 0.5 + Vector3.UP * _rng.randf_range(0.036, 0.07) + side * 0.02
		_face(tip, b, a, Color("c6a86a"))
		_face(a, point, b, Color("f5e1b4") if i % 2 else Color("e6cf99"))
		_face(a, tuft, b, Color("e3cb96"))


func _flower(tip: Vector3) -> void:
	for i in 5:
		var d := _dir(i * TAU / 5)
		var side := Vector3.UP.cross(d) * 0.035
		var mid := tip + d * 0.055 + Vector3.UP * 0.033
		var end := tip + d * 0.098 + Vector3.UP * 0.059
		_face(tip, mid, mid + side, Color("69bbd1"))
		_face(tip, mid - side, mid, Color("82d5d9"))
		_face(mid, end, mid + side, Color("d4f5ef"))
		_face(mid, mid - side, end, Color("a6e7ea"))
		_face(tip + Vector3.UP * 0.052, tip + d * 0.03, tip + _dir((i + 1) * TAU / 5) * 0.03, Color("ffcd64"))
