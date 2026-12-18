extends Node3D
## Static, non-interactive scatter. Each species shares one mesh across the map.
enum { GRASS, SEDGE, FERN, SHRUB, MUSHROOM, MOSS, TWIG, LEAF }
const RADII := [0.20, 0.26, 0.46, 0.40, 0.11, 0.28, 0.18, 0.10]
const NAMES := ["Grass", "Sedge", "Fern", "Shrub", "Mushroom", "Moss", "Twig", "Leaf"]

var _rng := RandomNumberGenerator.new()
var _reserved := {}
var _groups := {}
var _st := SurfaceTool.new()
var _flex := 0.0


func build(ground: Node3D, match_seed: int, resources: Array[ResNode], wear: ImageTexture) -> void:
	_scatter(ground, match_seed, resources)
	build_batches(_groups, wear)
	_groups.clear()


## Also used with hand-placed clumps on the title screen.
func build_batches(groups: Dictionary, wear: ImageTexture) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/world/understory.gdshader")
	mat.set_shader_parameter("wear", wear)
	mat.set_shader_parameter("span", float(Tuning.MAP_HALF * 2))
	_rng.seed = 1342
	for kind in groups:
		_batch(kind, groups[kind], mat)


func _scatter(ground: Node3D, match_seed: int, resources: Array[ResNode]) -> void:
	_rng.seed = match_seed ^ 0x58ab
	for n in resources:
		var p := Vector2(n.position.x, n.position.z)
		var room := 0.55 if n.kind == "tree" else (1.1 if n.is_big() else 0.88)
		_reserve(p, room)
	for n in resources:
		if not n.is_big():
			continue
		var p := Vector2(n.position.x, n.position.z)
		var tree := n.kind == "tree"
		for i in (3 if tree else 1):
			var center := p + _offset(0.85 if tree else 1.4, 3.3)
			var main := GRASS if _rng.randf() < 0.58 else SEDGE
			_patch(ground, center, main, _rng.randi_range(3, 8), 0.92)
			if tree:
				_patch(ground, center, LEAF, _rng.randi_range(3, 8), 0.79)
				if _rng.randf() < 0.31:
					_patch(ground, center, TWIG, 1, 0.45)
			var roll := _rng.randf()
			if roll < 0.34:
				_patch(ground, center, FERN, _rng.randi_range(1, 2), 0.72)
			elif roll < 0.49:
				_patch(ground, center, SHRUB, 1, 0.54)
			elif roll < 0.64:
				_patch(ground, center, MUSHROOM, _rng.randi_range(2, 5), 0.29)
		_patch(ground, p + _offset(0.87 if tree else 1.5, 1.9), MOSS, 5, 0.52)
	# Sparse, low islands between stands. Leave the starting clearing open.
	for ring in Tuning.REGIONS:
		_rng.seed = hash(Vector2i(match_seed ^ 0x53ad, ring))
		var limit := (ring + 1) * Tuning.REGION_STEP - 3
		for i in 440 * (ring * 2 + 1):
			var center := Vector2(_rng.randf_range(-limit, limit), _rng.randf_range(-limit, limit))
			while ring and maxf(absf(center.x), absf(center.y)) < ring * Tuning.REGION_STEP + 3:
				center = Vector2(_rng.randf_range(-limit, limit), _rng.randf_range(-limit, limit))
			_patch(ground, center, GRASS if i % 3 else SEDGE, _rng.randi_range(3, 9), 1.22)
	_reserved.clear()


func _offset(low: float, high: float) -> Vector2:
	return Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(low, high)


func _reserve(p: Vector2, radius: float) -> void:
	var cell := Vector2i((p / 2.0).floor())
	if not _reserved.has(cell):
		_reserved[cell] = []
	_reserved[cell].append(Vector3(p.x, p.y, radius))


func _free(p: Vector2, radius: float) -> bool:
	if p.length_squared() < World.START_CLEAR ** 2 or maxf(absf(p.x), absf(p.y)) > Tuning.MAP_HALF - 1:
		return false
	var cell := Vector2i((p / 2.0).floor())
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			var key := Vector2i(x, z)
			if _reserved.has(key):
				for item: Vector3 in _reserved[key]:
					if p.distance_squared_to(Vector2(item.x, item.y)) < (radius + item.z) ** 2:
						return false
	return true


func _patch(ground: Node3D, center: Vector2, kind: int, count: int, spread: float) -> void:
	var angle := _rng.randf() * TAU
	for i in count:
		var p := center + (_offset(0.0, spread) * Vector2(1, 0.61)).rotated(angle)
		var size := _rng.randf_range(0.67, 1.18)
		var radius: float = RADII[kind] * size
		if not _free(p, radius):
			continue
		if kind in [FERN, SHRUB, MUSHROOM]:
			_reserve(p, radius * 0.68)
		var pos := Vector3(p.x, 0, p.y)
		pos.y = ground.height_at(pos)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU)
		if kind >= MOSS:
			var dx: float = ground.height_at(pos + Vector3.RIGHT * 0.1) - ground.height_at(pos - Vector3.RIGHT * 0.1)
			var dz: float = ground.height_at(pos + Vector3.BACK * 0.1) - ground.height_at(pos - Vector3.BACK * 0.1)
			basis = Basis(Quaternion(Vector3.UP, Vector3(-dx, 0.2, -dz).normalized())) * basis
		if not _groups.has(kind):
			_groups[kind] = []
		_groups[kind].append(Transform3D(basis.scaled(Vector3.ONE * size), pos))


func _batch(kind: int, transforms: Array, mat: ShaderMaterial) -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flex = 1.0 if kind <= FERN else (0.32 if kind == SHRUB else 0.0)
	match kind:
		GRASS, SEDGE: _grass(kind == SEDGE)
		FERN: _fern()
		SHRUB: _shrub()
		MUSHROOM:
			_rod(Vector3.DOWN * 0.01, Vector3.UP * 0.115, 0.021, Color("958468"))
			_dome(0.085, 0.09, 0.06, Color("865437"))
		MOSS: _dome(-0.027, 0.26, 0.087, Color("52632e"))
		TWIG:
			var fork := Vector3(0, 0.014, 0.02)
			_rod(Vector3(-0.16, 0.01, -0.02), fork, 0.012, Color("493526"))
			_rod(fork, Vector3(0.14, 0.012, -0.035), 0.009, Color("513929"))
			_rod(fork, Vector3(0.079, 0.012, 0.11), 0.007, Color("473225"))
		LEAF:
			_leaf(Vector3(-0.06, 0.007, 0), Vector3(0.08, 0.018, 0), Vector3.BACK * 0.043, Color("795331"))
			_face(Vector3(-0.09, 0.009, 0), Vector3(-0.043, 0.017, 0.006), Vector3(-0.043, 0.017, -0.006), Color("674428"))
	_st.index()
	var mesh := _st.commit()
	var sectors := {}
	for xf: Transform3D in transforms:
		var key := Vector2i(floori(xf.origin.x / 48.0), floori(xf.origin.z / 48.0))
		if not sectors.has(key):
			sectors[key] = []
		sectors[key].append(xf)
	for sector in sectors:
		_sector(kind, sectors[sector], mat, mesh, sector)


func _sector(kind: int, transforms: Array, mat: ShaderMaterial, mesh: Mesh, key: Vector2i) -> void:
	var mm := MultiMesh.new()
	mm.mesh = mesh
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_custom_data(i, Color(0.68 + 0.47 * (hash(transforms[i].origin) & 65535) / 65535.0, 0, 0))
	var batch := MultiMeshInstance3D.new()
	batch.name = NAMES[kind] + str(key)
	batch.visibility_range_end = 122.0
	batch.visibility_range_end_margin = 6.0
	batch.multimesh = mm
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_st.set_normal((normal * signf(normal.y) + Vector3.UP * 0.85).normalized())
	var linear := color.srgb_to_linear()
	for p: Vector3 in [a, b, c]:
		var h := clampf(p.y * 3.0, 0.0, 1.0)
		_st.set_uv(Vector2(h * h * _flex, 0))
		_st.set_color(linear * lerpf(0.52, 1.0, h) if _flex > 0 else linear)
		_st.add_vertex(p)


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _grass(tall: bool) -> void:
	for i in (11 if tall else 8):
		var d := _dir(i * 2.4)
		var root := d * _rng.randf_range(0.01, 0.109) - Vector3.UP * 0.023
		var height := _rng.randf_range(0.14, 0.29) * (1.14 if tall else 0.76)
		var side := d.cross(Vector3.UP) * (0.018 if tall else 0.024)
		var col := Color("808043" if tall else "69793e") * _rng.randf_range(0.82, 1.1)
		var bend := root + Vector3.UP * height * 0.61 + d * 0.033
		_face(root - side, root + side, bend + side * 0.67, col)
		_face(root - side, bend + side * 0.67, bend - side * 0.67, col)
		_face(bend - side * 0.67, bend + side * 0.67, root + Vector3.UP * height + d * 0.112, col)


func _leaf(a: Vector3, b: Vector3, side: Vector3, col: Color) -> void:
	var mid := a.lerp(b, 0.44)
	var ridge := mid + Vector3.UP * side.length() * 0.38
	for s: int in [-1, 1]:
		var edge := mid + side * s
		var tint := col if s == 1 else col.darkened(0.13)
		_face(a, edge, ridge, tint)
		_face(ridge, edge, b, tint)


func _fern() -> void:
	for i in 6:
		var d := _dir(i * 2.4)
		var side := d.cross(Vector3.UP)
		var end := d * (0.42 - 0.033 * i) + Vector3.UP * (0.14 + 0.037 * i)
		var prev := Vector3.DOWN * 0.02
		var col := Color("567840") * (0.90 + i * 0.035)
		for j in range(1, 6):
			var t := j / 6.0
			var p := end * t + Vector3.UP * sin(t * PI) * 0.10
			var w := side * 0.006
			_face(prev - w, prev + w, p + w, col)
			_face(prev - w, p + w, p - w, col)
			if j >= 2:
				for s: int in [-1, 1]:
					var tip := p + (p - prev) * 0.38 + side * s * (0.136 - j * 0.016)
					var base := p.lerp(prev, 0.76)
					var elbow := base.lerp(tip, 0.55) - (p - prev) * 0.22
					_face(base, elbow, p, col.darkened(0.08))
					_face(p, elbow, tip, col)
			prev = p
		_leaf(prev, end, side * 0.023, col)


func _shrub() -> void:
	for i in 6:
		var d := _dir(i * 2.4)
		var end := d * (0.24 - i * 0.033) + Vector3.UP * (0.16 + i * 0.044)
		_rod(Vector3.DOWN * 0.02, end, 0.014, Color("564530"))
		for j in 5:
			var base := end * (0.35 + j * 0.16)
			var out := d.rotated(Vector3.UP, 1.1 if j % 2 else -1.1)
			_leaf(base, base + out * 0.15 + Vector3.UP * 0.066, out.cross(Vector3.UP) * 0.059, Color("486440" if j < 3 else "657741"))


func _rod(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.BACK).normalized() * width
	var v := axis.cross(u)
	var prev := u
	for i in range(1, 4):
		var edge := u * cos(i * TAU / 3) + v * sin(i * TAU / 3)
		_face(a + prev, a + edge, b + edge * 0.64, col)
		_face(a + prev, b + edge * 0.64, b + prev * 0.64, col)
		prev = edge


func _dome(y: float, radius: float, height: float, col: Color) -> void:
	var center := Vector3.UP * y
	var prev := Vector3.RIGHT * radius
	for i in range(1, 9):
		var edge := _dir(i * TAU / 8) * radius * _rng.randf_range(0.82, 1.07)
		var a := center + prev * 0.65 + Vector3.UP * height * 0.74
		var b := center + edge * 0.65 + Vector3.UP * height * 0.74
		_face(center + prev, center + edge, a, col.darkened(0.25))
		_face(a, center + edge, b, col.darkened(0.15))
		_face(a, b, center + Vector3.UP * height, col)
		_face(center, center + edge, center + prev, col.darkened(0.34))
		prev = edge
