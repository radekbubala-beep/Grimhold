extends Node3D
## A composed view into the valley. No match, collision bodies or gameplay RNG.

const Understory := preload("res://scripts/world/understory.gd")
const TreeModel := preload("res://scripts/world/forest_tree.gd")
const Stone := preload("res://scripts/world/stone.gd")
const Heart := preload("res://scripts/world/heart_visual.gd")
const GATE := Vector3(2.35, 0, -11.0)
const SHRINE := Vector3(3.54, 0, -0.4)
const EYE := Vector3(0, 2.15, 8.6)
const MOON := Vector3(0.312, 0.405, -1.0)

var _rng := RandomNumberGenerator.new()
var _camera := Camera3D.new()
var _flames: Array[OmniLight3D] = []
var _time := 0.0
var _base_yaw := 0.0
var _cursor := 0.0
var _parallax := 0.0


func _ready() -> void:
	name = "TitleStage"
	_rng.seed = 12327
	_night()
	_fort()
	_forest()
	_glade()
	var heart := Heart.new()
	heart.position = SHRINE
	heart.rotation.y = -0.22
	add_child(heart)
	heart.build(true)
	heart.lamp.light_volumetric_fog_energy = 5.0
	_camera.position = EYE
	_camera.rotation_degrees.x = 5.0
	add_child(_camera)
	get_viewport().size_changed.connect(_compose)
	_compose()


func _compose() -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(24.0)) * maxf(1.0, 1.77 / aspect)))
	_base_yaw = clampf((aspect - 1.78) * 0.16, 0.0, 0.23)
	_move_camera(0.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var width := maxf(get_viewport().get_visible_rect().size.x, 1.0)
		_cursor = clampf(event.position.x / width - 0.5, -0.5, 0.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cursor = 0.0


func _move_camera(delta: float) -> void:
	# Grass World's lateral response: the eye travels 14 cm across the screen,
	# the aim point 22 cm at the depth of the crystal. Keep vertical drift independent.
	_parallax = lerpf(_parallax, _cursor, 1.0 - exp(-3.2 * delta))
	var drift := Vector3(0.14 * sin(_time * 0.14), 0.027 * sin(_time * 0.28), 0.09 * sin(_time * 0.19))
	_camera.position = EYE + drift + Vector3.RIGHT * (0.14 * _parallax)
	_camera.rotation.y = _base_yaw - atan2((0.22 - 0.14) * _parallax, EYE.z - SHRINE.z)


func _night() -> void:
	var sky := SkyCycle.new()
	add_child(sky)
	sky.show_state(true, 0.0, "", 0.0)
	sky.sun.look_at(-MOON)
	sky.sun.light_energy = 1.45
	sky.env.sky.sky_material.set_shader_parameter("lunar", MOON.normalized())
	sky.env.fog_depth_begin = 16.0
	sky.env.fog_depth_end = 64.0
	sky.env.fog_light_color = Color("2d506a")
	sky.env.fog_density = 0.86
	sky.env.ambient_light_color = Color("405677")
	sky.env.volumetric_fog_length = 29.0
	sky.env.volumetric_fog_density = 0.004
	sky.env.glow_enabled = true
	sky.env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	sky.env.glow_bloom = 0.016
	sky.env.glow_intensity = 0.52
	sky.env.glow_hdr_threshold = 0.8
	sky.add_grove_mist([Vector3(-6, -7, 5), Vector3(11, -6, 4), Vector3(7, -21, 4)])
	if sky.env.volumetric_fog_enabled:
		# The crystal lights only its own small pocket of mist.
		var mist := FogVolume.new()
		mist.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		mist.size = Vector3(4.0, 3.5, 3.6)
		mist.position = SHRINE + Vector3.UP
		var veil := FogMaterial.new()
		veil.density = 0.036
		veil.edge_fade = 0.52
		mist.material = veil
		add_child(mist)


func _at(parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	return pivot


func _piece(parent: Node3D, id: String, x: float, y: float, z: float, turn := 0) -> Node3D:
	var piece := _at(parent, Vector3(x * Parts.MODULE, y * Parts.STOREY, z * Parts.MODULE), turn * PI / 2.0)
	Structure.build_visual(piece, id)
	return piece


func _fort() -> void:
	var fort := _at(self, GATE, -0.4)
	_piece(fort, "gate", 0, 0, 0)
	_piece(fort, "battlement", 0, 1, 0)
	for side: int in [-1, 1]:
		_piece(fort, "wall", side, 0, 0)
		_piece(fort, "battlement", side, 1, 0)
		_tower(fort, side * 2, 0, 2)
		for i in 3:
			_piece(fort, "wall", side * 2.5, 0, -i - 1, side)
			_piece(fort, "battlement", side * 2.5, 1, -i - 1, side)
		_standard(fort, Vector3(2.62 * side, 3.56, 0.32))
		_torch(fort, Vector3(1.56 * side, 0.59, 0.67))
		_torch(fort, Vector3(4.86 * side, 0.0, 2.24))
	# High keep, ridged hall and a more distant watchtower.
	var keep := _at(fort, Vector3(-1.47, 0, -6.9))
	keep.scale = Vector3(1.58, 1.24, 1.58)
	_tower(keep, 0, 0, 3)
	_tower(fort, 2, -4, 3)
	for i in 2:
		_piece(fort, "wall", 1, i, -1.25)
	_piece(fort, "roof", 1, 2, -1.75)
	_piece(fort, "roof", 1, 2, -2.75, 2)
	_piece(fort, "gable", 1.5, 2, -1.75, 1)
	_piece(fort, "gable", 1.5, 2, -2.75, -1)


func _tower(parent: Node3D, x: float, z: float, levels: int) -> void:
	var base := _at(parent, Vector3(x, 0, z) * Parts.MODULE)
	for side in 4:
		var face := _at(base, Vector3.ZERO, PI * side / 2)
		for y in levels:
			if y == levels - 1:
				var upper := _piece(face, "slit", 0, y, 0.5)
				var amber := Grey.flat(Color("ff9235"), 2.26)
				Grey.box(upper, Vector3(0.64, 0.76, 0.035), Vector3(0, 1.6, -0.17), amber)
				Grey.box(upper, Vector3(0.59, 0.045, 0.045), Vector3(0, 1.63, -0.08), Grey.flat(UI.INK))
				for s in [-1, 1]:
					Grey.box(upper, Vector3(0.046, 0.74, 0.045), Vector3(0.09 * s, 1.6, -0.1), Grey.flat(UI.INK))
			else:
				_piece(face, "wall", 0, y, 0.5)
	var roof := _piece(base, "spire", 0, levels, 0)
	roof.scale.y = 1.14
	if z == 0:
		var light := OmniLight3D.new()
		light.position = Vector3(0, (levels - 1) * Parts.STOREY + 1.37, 1.85)
		light.light_color = Color("ffac51")
		light.light_energy = 0.45
		light.omni_range = 2.4
		base.add_child(light)


func _standard(parent: Node3D, at: Vector3) -> void:
	var cloth := QuadMesh.new()
	cloth.size = Vector2(1.06, 2.38)
	cloth.subdivide_width = 16
	cloth.subdivide_depth = 10
	var dye := ShaderMaterial.new()
	dye.shader = preload("res://scripts/ui/title_banner.gdshader")
	Grey.mesh(parent, cloth, at - Vector3.UP * 1.19, dye)
	Grey.cyl(parent, 0.054, 0.054, 1.42, at, Grey.flat(Color("876443"))).rotation.z = PI / 2.0
	for s in [-1, 1]:
		var place := at + Vector3(0.58 * s, 0, -0.16)
		Grey.box(parent, Vector3(0.12, 0.12, 0.38), place, Grey.flat(UI.INK))


func _torch(parent: Node3D, pos: Vector3) -> void:
	var post := _at(parent, pos)
	Structure.build_visual(post, "torch")
	var iron := Grey.flat(Color("342839"))
	if pos.y > 0.0:
		Grey.box(post, Vector3(0.14, 0.16, 0.65), Vector3(0, 0.28, -0.26), iron)
		Grey.box(post, Vector3(0.08, 0.08, 0.68), Vector3(0, 0.06, -0.3), iron).rotation.x = -0.62
	for h: float in [0.19, 1.07, 1.29]:
		Grey.cyl(post, 0.085, 0.085, 0.06, Vector3.UP * h, iron)
	Grey.cyl(post, 0.18, 0.08, 0.2, Vector3.UP * 1.23, iron)
	var fire := OmniLight3D.new()
	fire.position.y = 1.57
	fire.light_color = Color("ff913e")
	fire.omni_range = 5.6
	fire.light_volumetric_fog_energy = 0.48
	post.add_child(fire)
	_flames.append(fire)
	for i in 4:
		var tint := Color("ffce66") if i == 0 else Color("ff6917")
		var tongue := Grey.cyl(fire, 0, 0.13 if i == 0 else 0.073, 0.53 if i == 0 else 0.34,
				Vector3((i - 2) * 0.086 if i else 0.0, 0 if i == 0 else -0.05, 0.042 * (i % 2)), Grey.flat(tint, 5.0), 5)
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes(fire, 13, Vector3(0.09, 0.05, 0.09), 1.4)


func _motes(parent: Node3D, count: int, spread: Vector3, lifetime: float) -> void:
	var dust := GPUParticles3D.new()
	dust.amount = count
	dust.lifetime = lifetime
	dust.preprocess = lifetime
	dust.visibility_aabb = AABB(-spread - Vector3.ONE, spread * 2 + Vector3(4, 6, 3))
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents = spread
	flow.gravity = Vector3(0.09, 0.08, 0)
	flow.direction = Vector3(0.3, 1, 0)
	flow.spread = 32
	flow.initial_velocity_min = 0.29
	flow.initial_velocity_max = 0.91
	flow.scale_min = 0.38
	flow.scale_max = 1.1
	var curve := CurveTexture.new()
	curve.curve = Curve.new()
	curve.curve.add_point(Vector2.ZERO)
	curve.curve.add_point(Vector2(0.24, 1.0))
	curve.curve.add_point(Vector2(1.0, 0.0))
	flow.scale_curve = curve
	dust.process_material = flow
	var fleck := SphereMesh.new()
	fleck.radius = 0.012
	fleck.height = 0.032
	fleck.radial_segments = 4
	fleck.rings = 1
	fleck.material = Grey.flat(Color("ffad45"), 4.0)
	dust.draw_pass_1 = fleck
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dust)


func _tree(x: float, z: float, kind: int, width: float, height: float) -> void:
	var tree := _at(self, Vector3(x, -0.07, z), _rng.randf() * TAU)
	tree.scale = Vector3(width, height, width)
	TreeModel.new().plant(tree, kind, _rng.randf_range(0.9, 1.2), 5.6)


func _forest() -> void:
	for row in 4:
		for col in range(-9, 12):
			var x := col * 3.4 + _rng.randf_range(-1.3, 1.3)
			var z := -23.0 - 5.4 * row + _rng.randf_range(-2.0, 2.0)
			var kind := TreeModel.PINE if _rng.randf() < 0.14 else TreeModel.SPRUCE
			var width := _rng.randf_range(0.87, 1.68)
			var height := _rng.randf_range(0.76, 1.75)
			_tree(x, z, kind, width, height * (0.66 if x > -6 and x < 17 else 1.0))
	for side: int in [-1, 1]:
		for i in 27:
			var x := _rng.randf_range(9.2, 22.0) * side + 3.0
			_tree(x, _rng.randf_range(-20, -1), i % 2, _rng.randf_range(0.96, 1.57), _rng.randf_range(1.2, 2.14))
	_tree(-4.2, -2.0, TreeModel.SPRUCE, 1.15, 1.2)
	_tree(-3.1, 2.25, TreeModel.OAK, 1.43, 1.6)
	_tree(7.62, -0.4, TreeModel.PINE, 1.12, 1.2)
	_tree(5.68, 2.45, TreeModel.SPRUCE, 1.0, 1.32)


func _trail(z: float) -> float:
	return 0.27 - 0.166 * z + 0.42 * sin(-z * 0.47)


func _glade() -> void:
	var blank := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_R8))
	var soil := ShaderMaterial.new()
	soil.shader = preload("res://scripts/world/ground.gdshader")
	soil.set_shader_parameter("loam", preload("res://scripts/world/loam.png"))
	soil.set_shader_parameter("wear", blank)
	soil.set_shader_parameter("span", float(Tuning.MAP_HALF * 2))
	var plane := PlaneMesh.new()
	plane.size = Vector2(114, 110)
	plane.subdivide_width = 170
	plane.subdivide_depth = 164
	var arrays := plane.get_mesh_arrays()
	var colors := PackedColorArray()
	for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var edge := smoothstep(0.65, 1.7, absf(p.x - _trail(p.z)))
		colors.append(Color(edge * 0.54, 1.0 - edge, 0))
	arrays[Mesh.ARRAY_COLOR] = colors
	var ground := ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Grey.mesh(self, ground, Vector3.ZERO, soil)

	var groups := {}
	for i in 2100:
		var pos := Vector3(_rng.randf_range(-5, 9), 0, _rng.randf_range(-10, 4.5))
		var edge := absf(pos.x - _trail(pos.z))
		var dist := (pos - SHRINE).abs()
		if maxf(dist.x, dist.z) < 1.47 or edge < _rng.randf_range(0.72, 1.58):
			continue
		var kind := _rng.randi_range(Understory.GRASS, Understory.SEDGE)
		if i % 4 == 0:
			kind = _rng.randi_range(Understory.FERN, Understory.LEAF)
		var size := _rng.randf_range(0.73, 1.8)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
		groups.get_or_add(kind, []).append(Transform3D(basis, pos))
	var cover := Understory.new()
	cover.build_batches(groups, blank)
	add_child(cover)
	for i in 50:
		var z := _rng.randf_range(-9.0, 4.3)
		var x := _trail(z) + _rng.randf_range(-1.35, 1.35)
		var scale_x := _rng.randf_range(0.34, 1.28)
		Stone.model("pebble", i).place(_at(self, Vector3(x, -0.023, z), i), Vector3(scale_x, 0.37, scale_x))
	for p: Vector3 in [Vector3(-1.7, 0.74, 0.42), Vector3(-1.54, 0.41, 2.58), Vector3(-3.28, 0.63, -6),
			Vector3(5.31, 0.8, 0.82), Vector3(4.79, 0.42, 2.4), Vector3(7.5, 0.79, -4.8)]:
		Stone.model("rock", _rng.randi()).place(_at(self, Vector3(p.x, -0.05, p.z), p.x), Vector3.ONE * p.y)
	_torch(self, Vector3(-0.62, 0, -2.0))
	_motes(_at(self, Vector3(1.3, 0.9, 0)), 155, Vector3(6, 1.25, 4.1), 5.0)


func _process(delta: float) -> void:
	_time += delta
	_move_camera(delta)
	for i in _flames.size():
		var fire := _flames[i]
		var t := _time * 7.3 + i * 7.1
		var flicker := 0.55 * sin(t) + 0.31 * sin(t * 2.37) + 0.14 * sin(t * 4.09)
		fire.light_energy = 1.65 + 0.34 * flicker
		for j in 4:
			var flame: Node3D = fire.get_child(j)
			flame.scale.y = 1.0 + 0.15 * flicker + 0.13 * sin(t * 1.34 + j)
			flame.rotation.z = -0.24 + 0.24 * sin(t + j)
