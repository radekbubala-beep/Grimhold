extends "res://tools/art/timber.gd"
## godot --headless res://tools/art/furniture.tscn
const GOLD := Color("e4a449")
const COPPER := Color("b65934")
const STEEL := Color("8c91a0")
const INK := Color("312737")
const TEAL := Color("267477")
const STONE := Color("79727a")


func _ready() -> void:
	var production := ["kiln", "loom"]
	_bake(production if OS.get_cmdline_user_args().has("production") else production + ["workbench", "alchemy", "chest", "forge"])


func _model(part: String) -> void:
	match part:
		"kiln":
			_kiln()
		"loom":
			_loom()
		"workbench":
			_bench(1.6)
			_tools()
		"alchemy":
			_bench(1.2)
			_apothecary()
		"chest":
			_chest()
		"forge":
			_furnace()


func _block(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	_plank(at, size, color, basis, 0.018, false)


func _round(at: Vector3, bottom: float, top: float, height: float, color: Color, basis := Basis.IDENTITY) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 10
	cylinder.rings = 0
	cylinder.bottom_radius = bottom
	cylinder.top_radius = top
	cylinder.height = height
	_fitting(cylinder, at, color, basis)


func _board(at: Vector3, width: float, height: float, depth: float, color: Color) -> void:
	_plank(at, Vector3(height, width, depth), color, ACROSS, 0.012)


func _chest() -> void:
	for i in 4:
		_board(Vector3(0, 0.125 + i*0.115, 0), 1.13, 0.115, 0.61, PINE.darkened(i*0.05))
	for y: float in [0.05, 0.52]:
		_board(Vector3(0, y, 0), 1.19, 0.1, 0.65, BEAM)
	# Curved lid built from five staves with iron straps following the crown.
	for i in range(-2, 3):
		var angle := i*0.255
		var axis := Basis(Vector3.RIGHT, angle)
		var center := Vector3(0, 0.19, 0) + axis.y*0.475
		_plank(center, Vector3(0.145, 1.17, 0.14), PINE.darkened(absf(i)*0.065), axis*ACROSS, 0.009)
		for side: float in [-1, 1]:
			_block(center + axis.y*0.082 + Vector3.RIGHT*side*0.44, Vector3(0.107, 0.028, 0.15), IRON, axis)
			_round(center + axis.y*0.102 + Vector3.RIGHT*side*0.44, 0.019, 0.014, 0.015, GOLD, axis)
	_board(Vector3(0, 0.596, 0), 1.14, 0.13, 0.47, BEAM)
	for side: float in [-1, 1]:
		for x: float in [-0.44, 0.44]:
			_block(Vector3(x, 0.31, side*0.319), Vector3(0.106, 0.61, 0.045), IRON)
			for y: float in [0.065, 0.21, 0.41, 0.55]:
				_peg(x, y, side*0.332, GOLD, 0.019)
		_block(Vector3(0, 0.49, side*0.329), Vector3(0.23, 0.073, 0.033), IRON)
		_block(Vector3(side*0.578, 0.32, 0), Vector3(0.032, 0.15, 0.24), IRON)
		_round(Vector3(side*0.593, 0.31, 0), 0.032, 0.032, 0.21, GOLD, FLAT)
	_round(Vector3(0, 0.49, 0.35), 0.126, 0.11, 0.045, GOLD, FLAT)
	_peg(0, 0.51, 0.36, INK, 0.03)
	_block(Vector3(0, 0.474, 0.373), Vector3(0.033, 0.063, 0.012), INK)


func _bench(width: float) -> void:
	var x := width*0.5 - 0.115
	for i in 5:
		_board(Vector3(0, 0.81, i*0.16-0.32), width, 0.11, 0.16, PINE.darkened(_rng.randf_range(0, 0.13)))
	for i in 3:
		_board(Vector3(0, 0.2, i*0.17-0.17), width-0.12, 0.062, 0.17, BEAM.lightened(i*0.06))
	for side: float in [-1, 1]:
		_board(Vector3(0, 0.69, side*0.295), width-0.14, 0.14, 0.105, BEAM)
		for sign_x: float in [-1, 1]:
			var foot := Vector3(sign_x*x, 0, side*0.292)
			_plank(foot+Vector3.UP*0.38, Vector3(0.129, 0.76, 0.13), BEAM)
			_block(foot+Vector3.UP*0.054, Vector3(0.145, 0.108, 0.145), IRON)
			_peg(foot.x, 0.685, side*0.36, GOLD, 0.023)
			var brace := Basis(Vector3.BACK, -sign_x*0.83)
			_plank(foot+Vector3(-sign_x*0.153, 0.51, 0), Vector3(0.082, 0.39, 0.086), PINE.darkened(0.28), brace)


func _tools() -> void:
	# Lumber offcuts on the shelf and a carpenter's vice on the near corner.
	for i in 3:
		_board(Vector3(-0.15, 0.267+i*0.07, 0.04-i*0.044), 0.82-i*0.07, 0.07, 0.21, PINE.darkened(i*0.12))
	for z: float in [0.205, 0.387]:
		_block(Vector3(-0.46, 0.824, z), Vector3(0.31, 0.23, 0.074), IRON)
		_block(Vector3(-0.46, 0.934, z), Vector3(0.325, 0.035, 0.082), STEEL)
	_round(Vector3(-0.46, 0.777, 0.435), 0.054, 0.054, 0.09, GOLD, FLAT)
	_round(Vector3(-0.46, 0.777, 0.461), 0.015, 0.015, 0.34, STEEL, Basis(Vector3.BACK, 0.55))
	# Wooden mallet, square and leather tool roll.
	var axis := Basis(Vector3.UP, -0.65)
	var center := Vector3(0.28, 0.902, 0.084)
	_plank(center, Vector3(0.057, 0.48, 0.052), BEAM, axis*ACROSS)
	_plank(center+axis.x*0.18+Vector3.UP*0.03, Vector3(0.145, 0.264, 0.14), PINE, axis*FLAT)
	for side: float in [-1, 1]:
		_block(center+axis.x*0.18+axis.z*side*0.084+Vector3.UP*0.03, Vector3(0.15, 0.147, 0.032), IRON, axis)
	_block(Vector3(-0.36, 0.875, -0.235), Vector3(0.55, 0.02, 0.058), STEEL)
	_block(Vector3(-0.62, 0.88, -0.1), Vector3(0.062, 0.03, 0.33), GOLD)
	_round(Vector3(0.29, 0.936, -0.282), 0.073, 0.073, 0.51, COPPER, ACROSS)
	for x: float in [0.13, 0.45]:
		_round(Vector3(x, 0.936, -0.282), 0.081, 0.081, 0.046, PEG, ACROSS)


func _vial(base: Vector3, r: float, hue: Color) -> void:
	_round(base+Vector3.UP*r*0.68, r*0.74, r, 1.36*r, hue)
	_round(base+Vector3.UP*r*1.65, r, r*0.4, r*0.58, hue.lightened(0.18))
	_round(base+Vector3.UP*r*2.15, r*0.38, r*0.38, r*0.45, hue)
	_round(base+Vector3.UP*r*2.42, r*0.51, r*0.51, r*0.18, GOLD)
	_round(base+Vector3.UP*r*2.64, r*0.32, r*0.39, r*0.31, BEAM)


func _apothecary() -> void:
	for x: float in [-0.48, 0.48]:
		_plank(Vector3(x, 1.07, -0.325), Vector3(0.076, 0.41, 0.09), BEAM)
		_peg(x, 1.157, -0.274, GOLD, 0.017)
	_board(Vector3(0, 1.165, -0.27), 1.11, 0.056, 0.21, PINE)
	var hues := [Color("c14251"), TEAL, Color("9665ba"), Color("e88036"), Color("63ab6e")]
	for i in 5:
		_vial(Vector3(-0.4+i*0.2, 1.193, -0.27), 0.065 if i%2 else 0.083, hues[i])
	for i in 3:
		_vial(Vector3(0.18+i*0.125, 0.865, -0.245), 0.057, hues[4-i])
	# Copper kettle with a rolled lip and side lugs.
	var pot := Vector3(-0.235, 0.865, 0.084)
	_round(pot+Vector3.UP*0.035, 0.14, 0.17, 0.07, IRON)
	_round(pot+Vector3.UP*0.135, 0.159, 0.228, 0.14, COPPER)
	_round(pot+Vector3.UP*0.244, 0.228, 0.18, 0.08, COPPER.darkened(0.16))
	_round(pot+Vector3.UP*0.29, 0.196, 0.196, 0.039, GOLD)
	_round(pot+Vector3.UP*0.312, 0.16, 0.16, 0.009, Color("43e9af"))
	for side: float in [-1, 1]:
		_round(pot+Vector3(side*0.235, 0.204, 0), 0.052, 0.046, 0.068, GOLD, ACROSS)
	_round(pot+Vector3(0.096, 0.394, -0.06), 0.014, 0.024, 0.31, BEAM, Basis(Vector3.BACK, -0.42))
	for i in 3:
		var book := Vector3(0.241, 0.892+i*0.071, 0.104)
		var rot := Basis(Vector3.UP, 0.16-i*0.14)
		_block(book, Vector3(0.33, 0.055, 0.29), ROPE, rot)
		var cover: Color = [TEAL, COPPER, INK][i]
		for side: float in [-1, 1]:
			_block(book+Vector3.UP*side*0.029, Vector3(0.35, 0.012, 0.31), cover, rot)
		_block(book+rot.z*0.144, Vector3(0.35, 0.07, 0.036), cover, rot)
		for x: float in [-0.12, 0.12]:
			_block(book+rot.z*0.15+rot.x*x, Vector3(0.025, 0.074, 0.036), GOLD, rot)
	for x: float in [-0.22, 0, 0.22]:
		_vial(Vector3(x, 0.23, 0), 0.096, TEAL.darkened(0.25))


func _furnace() -> void:
	# Soot-dark firebox, staggered masonry and raised ember bed.
	_block(Vector3(0, 0.31, -0.102), Vector3(1.31, 0.62, 0.74), INK)
	for row in 4:
		for i in 5:
			if row in [1, 2] and i == 2:
				continue
			var y := 0.077+row*0.154
			_block(Vector3((i-2)*0.275, y, 0.363), Vector3(0.275, 0.154, 0.242), STONE.darkened(_rng.randf_range(0, 0.32)))
		for side: float in [-1, 1]:
			for i in 3:
				_block(Vector3(0.553*side, 0.077+row*0.154, 0.12-i*0.24), Vector3(0.26, 0.154, 0.236), STONE.darkened(_rng.randf_range(0, 0.28)))
	for i in 3:
		_plank(Vector3(0, 0.19+i*0.052, 0.36), Vector3(0.27-i*0.046, 0.05, 0.15), Color("ff7429"), Basis.IDENTITY, 0.01, false, 0.0, 1.8)
	for i in 3:
		_block(Vector3((i-1)*0.086, 0.31, 0.454), Vector3(0.023, 0.32, 0.039), IRON)
	_block(Vector3(0, 0.659, 0), Vector3(1.4, 0.086, 1.0), IRON)
	for i in 4:
		for z: float in [-0.407, 0.407]:
			_block(Vector3(-0.525+i*0.35, 0.764, z), Vector3(0.35, 0.127, 0.178), STONE.lightened(_rng.randf_range(0, 0.16)))
	for x: float in [-0.61, 0.61]:
		_block(Vector3(x, 0.764, 0), Vector3(0.18, 0.127, 0.64), STONE)
	for i in 6:
		for j in 4:
			var heat := [INK, Color("e04922"), Color("ffab36"), Color("ff7026")]
			_plank(Vector3(-0.444+i*0.118, 0.734+_rng.randf_range(0, 0.07), -0.218+j*0.143), Vector3(0.129, 0.12, 0.15), heat[_rng.randi_range(0, 3)], Basis(Vector3.UP, i+j), 0.018, false, 0.0, 1.1)
	for i in 5:
		var width := 0.435-i*0.026
		_block(Vector3(0.408, 0.797+i*0.182, -0.203), Vector3(width, 0.182, width), STONE.darkened(i*0.074))
	for y: float in [0.97, 1.38, 1.612]:
		_block(Vector3(0.408, y, -0.203), Vector3(0.445, 0.068, 0.445), IRON)
		_peg(0.408, y, 0.021, GOLD, 0.021)
	_block(Vector3(0.408, 1.676, -0.203), Vector3(0.48, 0.085, 0.48), STONE)
	_block(Vector3(0.408, 1.72, -0.203), Vector3(0.304, 0.012, 0.304), INK)
	# Small anvil on a stone plinth.
	_block(Vector3(0.386, 0.8, 0.196), Vector3(0.312, 0.2, 0.239), STONE)
	_block(Vector3(0.386, 0.93, 0.196), Vector3(0.3, 0.065, 0.22), IRON)
	_block(Vector3(0.386, 1.002, 0.196), Vector3(0.174, 0.093, 0.163), IRON)
	_block(Vector3(0.386, 1.087, 0.196), Vector3(0.362, 0.096, 0.187), STEEL)
	_round(Vector3(0.133, 1.089, 0.196), 0.071, 0.018, 0.16, STEEL, ACROSS)


# Keep the rim sharp and share normals only around the curved surface.
func _spool(at: Vector3, r: float, length: float, tint: Color, axis := Basis.IDENTITY, top := -1.0) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 24
	cylinder.rings = 0
	cylinder.bottom_radius = r
	cylinder.top_radius = r if top < 0 else top
	cylinder.height = length
	var data := cylinder.get_mesh_arrays()
	_surface.set_color(tint.srgb_to_linear())
	_surface.set_uv(Vector2.ZERO)
	_surface.set_uv2(Vector2.ZERO)
	for i: int in data[Mesh.ARRAY_INDEX]:
		_surface.set_smooth_group(-1 if absf(data[Mesh.ARRAY_NORMAL][i].y) > 0.99 else 0)
		_surface.add_vertex(at + axis * data[Mesh.ARRAY_VERTEX][i])
	_surface.set_smooth_group(-1)


func _kiln() -> void:
	# Staggered basalt courses around a clay liner. The cutout opens onto the grate.
	_spool(Vector3(0,0.55,0), 0.46, 1.1, INK)
	for row in 6:
		var radius := [0.61,0.57,0.57,0.57,0.53,0.43][row] as float
		for i in 14:
			var a := (i + 0.5 * (row % 2)) * TAU / 14
			if row in [1,2,3] and cos(a) > 0.83:
				continue
			var axis := Basis(Vector3.UP, a)
			var color := STONE.darkened(_rng.randf_range(0.06,0.39))
			_block(axis.z * radius + Vector3.UP*(0.1+row*0.2), Vector3(radius*0.437,0.199,0.212), color, axis)
	for y: float in [0.21, 0.985]:
		var radius := 0.68 if y < 0.5 else 0.63
		_spool(Vector3.UP*y, radius, 0.057, IRON)
		for i in 12:
			var axis := Basis(Vector3.UP, i*TAU/12)
			_spool(axis.z*radius + Vector3.UP*y, 0.02, 0.032, COPPER, axis*FLAT)
	_spool(Vector3.UP*1.29, 0.54, 0.22, Color("8d4a3b"), Basis.IDENTITY, 0.32)
	_spool(Vector3.UP*1.59, 0.313, 0.42, Color("603734"), Basis.IDENTITY, 0.27)
	for y: float in [1.4,1.77,1.89]:
		_spool(Vector3.UP*y, 0.35, 0.085, IRON)
	_spool(Vector3.UP*1.934, 0.258, 0.003, Color("1d1921"))
	_spool(Vector3.UP*1.83, 0.32, 0.072, COPPER)
	_block(Vector3(0,0.27,0.54), Vector3(0.85,0.10,0.36), IRON)
	for side: float in [-1,1]:
		_block(Vector3(0.357*side,0.46,0.53), Vector3(0.15,0.36,0.22), STONE)
	for i in range(-4,5):
		var axis := Basis(Vector3.BACK, i*PI/9)
		_block(Vector3(0,0.57,0.56)+axis.y*0.35, Vector3(0.124,0.18,0.204), STONE.lightened(0.18 if i == 0 else 0.02), axis)
	for row in 3:
		for i in 6:
			var pos := Vector3((i-2.5)*0.092,0.34+_rng.randf_range(0,0.042),0.45+row*0.077)
			_plank(pos, Vector3(0.099,0.08,0.104), Color("ff6321") if i%2 else Color("ffb426"), Basis(Vector3.BACK,_rng.randf_range(-0.4,0.4)), 0.02, false, 0, 2.4)
	for i in range(-2,3):
		_block(Vector3(i*0.101,0.432,0.669), Vector3(0.027,0.216,0.03), IRON)


func _loom() -> void:
	_bench(1.86)
	var flax := Color("efd8a2")
	for x: float in [-0.81,0.1,0.81]:
		_plank(Vector3(x,1.268,-0.239),Vector3(0.089,0.81,0.09),BEAM)
		for y: float in [0.98,1.584]:
			_peg(x,y,-0.19,GOLD,0.022)
	for y: float in [0.977,1.58]:
		_board(Vector3(0,y,-0.266),1.81,0.075,0.082,PINE)
		_spool(Vector3(-0.35,y,-0.153),0.051,0.925,BEAM,ACROSS)
	for i in 21:
		var x := -0.69+i*0.033
		_spool(Vector3(x,1.291,-0.137),0.006,0.565,flax, Basis.IDENTITY)
	_block(Vector3(-0.36,1.125,-0.112),Vector3(0.7,0.283,0.038),TEAL)
	for i in 3:
		_block(Vector3(-0.36,1.06+i*0.044,-0.087),Vector3(0.69,0.015,0.016),flax if i != 1 else GOLD)
	_board(Vector3(-0.36,1.286,-0.107),0.81,0.029,0.045,BEAM)
	# A stretched hide laced to the right half of the same frame.
	var rim := [Vector2(-0.255,0.23),Vector2(-0.08,0.16),Vector2(0,0.205),Vector2(0.09,0.16),
		Vector2(0.255,0.23),Vector2(0.177,0.04),Vector2(0.196,-0.088),Vector2(0.253,-0.24),
		Vector2(0.06,-0.181),Vector2(-0.04,-0.219),Vector2(-0.246,-0.235),Vector2(-0.17,-0.08),Vector2(-0.16,0.083)]
	var center := Vector3(0.455,1.29,-0.218)
	for i in rim.size():
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i+1)%rim.size()]
		var v := Vector3(a.x,a.y,0)
		var w := Vector3(b.x,b.y,0)
		var length := minf(0.34/absf(a.x+0.001),0.302/absf(a.y)) - 1.0
		_spool(center+v*(1+0.5*length),0.006,v.length()*length,flax,Basis(Vector3.BACK,a.angle()-PI/2))
		_surface.set_color(Color("bb6936").srgb_to_linear())
		for pt: Vector3 in [Vector3.ZERO,v,w,Vector3.ZERO,w,v]:
			_surface.add_vertex(center+pt)
	for i in 3:
		var color: Color = [flax, TEAL, COPPER][i]
		var stem := Vector3(-0.71+i*0.17,0.98,0.16)
		_spool(stem,0.064,0.168,color)
		for sign_y: float in [-1,1]:
			_spool(stem+Vector3.UP*0.094*sign_y,0.078,0.026,BEAM)
		_spool(Vector3(0.07,0.316+i*0.161,0.03),0.083,1.09,color,ACROSS)
	for i in 2:
		_spool(Vector3(0.47,0.936,0.04+i*0.16),0.073,0.57,COPPER.darkened(0.18*i),ACROSS)
		for x: float in [0.31,0.63]:
			_spool(Vector3(x,0.936,0.04+i*0.16),0.078,0.032,ROPE,ACROSS)
