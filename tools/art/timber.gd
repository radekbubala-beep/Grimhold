extends Node
## Bake the pine building kit with: godot --headless --path . res://tools/art/timber.tscn
## One indexed surface per rigid part, including trim on both faces.

const PINE := Color("b9773d")
const BEAM := Color("754126")
const PEG := Color("513326")
const ROPE := Color("e4b46a")
const IRON := Color("45404a")
const CORD := Color("927451")
const RIVET := Color("62605a")
const MATERIAL := preload("res://models/timber/pine.tres")
const ACROSS := Basis(Vector3.BACK, PI / 2.0)
const FLAT := Basis(Vector3.RIGHT, PI / 2.0)
const HALF := Parts.MODULE * 0.5
const TOP := Parts.STOREY

var _rng := RandomNumberGenerator.new()
var _surface := SurfaceTool.new()


func _ready() -> void:
	_bake(["floor", "wall", "slit", "stairs", "door", "gate", "door_leaf", "gate_leaf", "battlement", "flat_roof", "roof", "gable", "half_wall", "spire", "ladder", "pillar"])


func _bake(parts: Array) -> void:
	for part: String in parts:
		_rng.seed = part.hash()
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface.set_smooth_group(-1)
		_model(part)
		_surface.generate_normals()
		_surface.index()
		_surface.set_material(MATERIAL)
		var mesh := _surface.commit()
		mesh.resource_name = part
		var path := "res://models/timber/%s.res" % part
		var result := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			push_error("Cannot save %s (%s)" % [path, error_string(result)])
			get_tree().quit(1)
			return
		print(part, "  ", mesh.get_aabb(), "  triangles ", mesh.surface_get_array_index_len(0) / 3)
	get_tree().quit()


func _model(part: String) -> void:
	match part:
		"battlement":
			_battlement()
		"flat_roof", "roof":
			_roof(part == "roof")
		"gable", "half_wall":
			_attic(part == "gable")
		"spire":
			_spire()
		"ladder":
			_ladder()
		"pillar":
			_pillar()
		"floor":
			_floorboards()
		"wall", "slit":
			_wall(part == "slit")
		"stairs":
			_stairs()
		"door", "gate":
			_frame(part)
		"door_leaf", "gate_leaf":
			_leaf(part.trim_suffix("_leaf"))


## The long axis is local Y. Cut the corners and bevel the end grain before
## rotating the plank, so the grain follows even the diagonal braces.
func _plank(at: Vector3, size: Vector3, tint: Color, basis := Basis.IDENTITY, bevel := 0.022, wood := true, top_slope := 0.0, glow := 0.0) -> void:
	var b := minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.28)
	var x := size.x * 0.5
	var y := size.y * 0.5
	var z := size.z * 0.5
	var outline := [Vector2(-x+b, z), Vector2(x-b, z), Vector2(x, z-b), Vector2(x, -z+b),
		Vector2(x-b, -z), Vector2(-x+b, -z), Vector2(-x, -z+b), Vector2(-x, z-b)]
	var rings := []
	for height: float in [-y, -y+b, y-b, y]:
		var inset := b * 0.7 if absf(height) == y else 0.0
		var row := PackedVector3Array()
		for p: Vector2 in outline:
			row.append(Vector3(p.x * (1.0 - inset / x), height, p.y * (1.0 - inset / z)))
		rings.append(row)
	var paint := tint.srgb_to_linear()
	if wood:
		paint = paint.lerp(Color(paint.get_luminance(), paint.get_luminance(), paint.get_luminance()), 0.29)
	var seed := _rng.randf_range(0, 20) if wood else 0.0
	var tag := 3.0 if tint == IRON or tint == RIVET else -glow
	_surface.set_color(paint)
	_surface.set_uv2(Vector2(seed, tag))
	var points := PackedVector3Array()
	for i in 8:
		var j := (i + 1) % 8
		for k in 3:
			points.append_array([rings[k][i], rings[k+1][i], rings[k+1][j],
				rings[k][i], rings[k+1][j], rings[k][j]])
		points.append_array([Vector3.UP*y, rings[3][j], rings[3][i], Vector3.DOWN*y, rings[0][i], rings[0][j]])
	for index in points.size():
		var p := points[index]
		# Saw the upper end of each upright to the pitch of the roof.
		if top_slope != 0.0 and p.y > 0.0:
			p.y += p.x * top_slope
		var pos := at + basis * p
		# Each side has its own transverse coordinate and distance to the arris.
		@warning_ignore("integer_division")
		var side := (index / 24) % 4 == 2
		if wood:
			_surface.set_uv2(Vector2(seed, 1.0 + (z if side else x)))
			_surface.set_color(paint * Color.WHITE.lerp(Color(0.54,0.55,0.56), 1.0-smoothstep(0.0,1.1,pos.y)))
		_surface.set_uv(Vector2(p.z if side else p.x, p.y))
		_surface.add_vertex(pos)


func _fitting(mesh: PrimitiveMesh, at: Vector3, tint: Color, basis := FLAT, shingles := false) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	_surface.set_color(tint.srgb_to_linear())
	_surface.set_uv(Vector2.ZERO)
	var metal := tint == IRON or tint == RIVET
	_surface.set_uv2(Vector2(0, 3 if metal else 0))
	if shingles:
		_surface.set_uv2(Vector2(at.y * 7.0, 1.14))
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var local := basis * vertices[i]
		if shingles:
			_surface.set_uv(Vector2(local.y, local.x + local.z))
		_surface.add_vertex(at + local)


func _peg(x: float, y: float, z: float, tint := PEG, radius := 0.033) -> void:
	var pin := CylinderMesh.new()
	pin.radial_segments = 8
	pin.rings = 0
	pin.top_radius = radius
	pin.bottom_radius = radius
	pin.height = 0.036
	_fitting(pin, Vector3(x, y, z), tint)


func _brace(a: Vector2, b: Vector2, z: float, width: float, depth: float) -> void:
	var center := (a + b) * 0.5
	var rotation := Basis(Vector3.BACK, (b - a).angle() - PI / 2.0)
	_plank(Vector3(center.x, center.y, z), Vector3(width, a.distance_to(b), depth), Color("765338"), rotation)


func _post(x: float, height: float, width: float) -> void:
	_plank(Vector3(x, height * 0.5, 0), Vector3(width, height, 0.30), BEAM)
	for y: float in [0.30, height - 0.24]:
		for i in 4:
			_wrap(Vector3(x, y + (i - 1.5) * 0.036, 0), width, CORD.darkened(i * 0.028))


## Sweep a round cord along the four faces and around the bevels of the post.
func _wrap(center: Vector3, width: float, tint: Color) -> void:
	var rings := []
	for corner in 4:
		var quadrant := Vector2.from_angle(PI / 4.0 - corner * PI / 2.0).sign()
		var pivot := center + Vector3(quadrant.x * (width * 0.5 - 0.023), 0, quadrant.y * 0.127)
		for step in 3:
			var outward := Vector3.BACK.rotated(Vector3.UP, (corner + step * 0.5) * PI / 2.0)
			var ring := PackedVector3Array()
			for k in 6:
				var angle := k * TAU / 6.0
				ring.append(pivot + outward * (0.036 + 0.019 * cos(angle)) + Vector3.UP * 0.02 * sin(angle))
			rings.append(ring)
	_surface.set_color(tint.srgb_to_linear())
	_surface.set_smooth_group(0)
	_surface.set_uv2(Vector2(center.y, 2))
	var distance := 0.0
	for i in rings.size():
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[(i + 1) % rings.size()]
		var end := distance + a[3].distance_to(b[3])
		for k in 6:
			for corner: int in [0, 1, 3, 0, 3, 2]:
				var strand := k + corner % 2
				_surface.set_uv(Vector2(distance if corner < 2 else end, strand / 6.0))
				_surface.add_vertex(a[strand % 6] if corner < 2 else b[strand % 6])
		distance = end
	_surface.set_smooth_group(-1)


func _floorboards() -> void:
	var edge := -HALF
	for i in 10:
		var next := -HALF + (i + 1) * Parts.MODULE / 10.0
		if i < 9:
			next += _rng.randf_range(-0.027, 0.027)
		var size := Vector3(next - edge, Parts.MODULE, Parts.BOARD)
		_plank(Vector3((edge + next) * 0.5, Parts.BOARD * 0.5, 0), size,
			PINE.darkened(_rng.randf_range(0.06, 0.24)), FLAT, 0.012)
		edge = next


func _panel(x: float, width: float, bottom: float, top: float) -> void:
	var count := maxi(1, roundi((top - bottom) / 0.28))
	var edge := bottom
	for i in count:
		var next := lerpf(bottom, top, float(i + 1) / count)
		if i + 1 < count:
			next += _rng.randf_range(-0.021, 0.021)
		var size := Vector3(next - edge, width, _rng.randf_range(0.178, 0.198))
		_plank(Vector3(x, (edge + next) * 0.5, 0), size, Color("896346").darkened(_rng.randf_range(0, 0.14)), ACROSS)
		edge = next


func _wall(window: bool) -> void:
	var span := Parts.MODULE - 0.35
	_plank(Vector3(0, 0.16, 0), Vector3(0.32, span, 0.278), BEAM, ACROSS)
	_plank(Vector3(0, TOP - 0.16, 0), Vector3(0.32, span, 0.278), BEAM, ACROSS)
	if window:
		var sill := Parts.SLIT_BOTTOM
		var head := Parts.SLIT_TOP
		var jamb := Parts.SLIT_WIDTH * 0.5
		_panel(0, span, 0.31, sill - 0.15)
		_panel(0, span, head + 0.15, TOP - 0.31)
		for y: float in [sill - 0.08, head + 0.08]:
			_plank(Vector3(0, y, 0), Vector3(0.16, span, 0.30), BEAM, ACROSS)
		for side: float in [-1, 1]:
			var width := span * 0.5 - jamb
			_panel(side * (jamb + width * 0.5), width, sill, head)
			_plank(Vector3(side * (jamb + 0.07), (sill + head) * 0.5, 0), Vector3(0.14, head - sill, 0.25), BEAM)
	else:
		_panel(0, span, 0.31, TOP - 0.31)
	for side: float in [-1, 1]:
		_post(side * (HALF - 0.12), TOP, 0.24)
		for face: float in [-1, 1]:
			var reach := 0.36 if window else 0.72
			for vertical: float in [-1, 1]:
				var rail := TOP - 0.29 if vertical > 0 else 0.29
				var start := Vector2(side * (HALF - 0.22), rail - vertical * reach)
				var end := Vector2(side * (HALF - 0.22 - reach), rail)
				_brace(start, end, face * 0.12, 0.148, 0.085)
				for t: float in [0.12, 0.88]:
					var pin := start.lerp(end, t)
					_peg(pin.x, pin.y, face * 0.169)


func _pin(at: Vector3, radius: float, height: float) -> void:
	var pin := CylinderMesh.new()
	pin.top_radius = radius
	pin.bottom_radius = radius
	pin.height = height
	pin.radial_segments = 10
	pin.rings = 0
	_fitting(pin, at, IRON, Basis.IDENTITY)


func _frame(part: String) -> void:
	var opening: Vector2 = Parts.DB[part].opening
	var head := opening.y + Parts.BOARD
	var lintel := TOP - head
	_plank(Vector3(0, TOP - lintel * 0.5, 0), Vector3(lintel, Parts.MODULE, 0.30), BEAM, ACROSS)
	if part == "gate":
		# The full-width gate hangs from the lintel, even without adjacent walls.
		for x: float in [-HALF, HALF]:
			_pin(Vector3(x, (TOP + 0.50) * 0.5, 0.15), 0.025, TOP - 0.50)
			for y: float in [0.60, head - 0.53]:
				_pin(Vector3(x, y, 0.15), 0.048, 0.23)
		return
	var jamb := opening.x * 0.5
	for side: float in [-1, 1]:
		_panel(side * (HALF + jamb) * 0.5, HALF - jamb - 0.18, 0, head)
		_post(side * (jamb + 0.11), head, 0.22)
		_post(side * (HALF - 0.10), head, 0.20)
	for y: float in [0.60, head - 0.53]:
		_plank(Vector3(-jamb - 0.09, y, 0.166), Vector3(0.18, 0.13, 0.04), IRON, Basis.IDENTITY, 0.01, false)
		_peg(-jamb - 0.13, y, 0.19, RIVET, 0.021)
		_pin(Vector3(-jamb, y, 0.15), 0.044, 0.23)
	for face: float in [-1, 1]:
		for side: float in [-1, 1]:
			_brace(Vector2(0, TOP - 0.07), Vector2(side * (jamb - 0.04), head + 0.08), face * 0.16, 0.105, 0.067)
		_plank(Vector3(0, head + 0.16, face * 0.166), Vector3(0.174, 0.174, 0.08),
			RIVET, Basis(Vector3.BACK, PI / 4.0), 0.018, false)
		_peg(0, head + 0.16, face * 0.213, PEG, 0.048)


## The right leaf mirrors the left so both hinge straps face the front.
func _leaf(part: String) -> void:
	var gate := part == "gate"
	var opening: Vector2 = Parts.DB[part].opening
	var width := opening.x * 0.5 if gate else opening.x
	var height := Parts.BOARD + opening.y
	var count := 5 if gate else 6
	var edge := -width * 0.5
	for i in count:
		var next := -width * 0.5 + width * (i + 1) / count
		if i + 1 < count:
			next += _rng.randf_range(-0.027, 0.027)
		var tint := PINE.darkened(_rng.randf_range(0.0, 0.17))
		_plank(Vector3((next + edge) * 0.5, height * 0.5, 0), Vector3(next - edge, height, 0.14),
			tint.darkened(0.14) if gate else tint)
		edge = next
	var outer := -width * 0.5 + 0.10
	var inner := width * 0.5 - 0.10
	if gate:
		_post(outer, height, 0.20)
		_plank(Vector3(inner + 0.031, height * 0.5, 0), Vector3(0.13, height, 0.20), BEAM)
	for face: float in [-1, 1]:
		var bottom := 0.60
		var top := height - 0.53
		_brace(Vector2(outer + 0.10, bottom), Vector2(inner, top), face * 0.083, 0.14, 0.071)
		for y: float in [bottom, top]:
			_plank(Vector3(0, y, face * 0.107), Vector3(0.168, width - 0.08, 0.09), BEAM, ACROSS)
			if face > 0:
				_plank(Vector3(outer + 0.12, y, 0.167), Vector3(0.44, 0.098, 0.038), IRON, Basis.IDENTITY, 0.01, false)
				_peg(outer + 0.25, y, 0.19, RIVET, 0.023)
				_peg(outer + 0.02, y, 0.19, RIVET, 0.023)
			for x: float in [0, inner - 0.10]:
				_peg(x, y, face * 0.16, PEG if gate else RIVET, 0.029)
		if gate:
			var x := inner - 0.15
			_plank(Vector3(x, 1.36, face * 0.096), Vector3(0.155, 0.155, 0.065),
				PEG, Basis(Vector3.BACK, PI / 4.0), 0.014, false)
			_peg(x, 1.36, face * 0.141, RIVET, 0.048)
			var pull := TorusMesh.new()
			pull.inner_radius = 0.077
			pull.outer_radius = 0.12
			pull.rings = 16
			pull.ring_segments = 6
			_fitting(pull, Vector3(x, 1.27, face * 0.158), RIVET)
		else:
			var knob := SphereMesh.new()
			knob.radius = 0.074
			knob.height = 0.148
			knob.radial_segments = 10
			knob.rings = 5
			_fitting(knob, Vector3(inner - 0.13, 1.11, face * 0.117), RIVET)


func _stairs() -> void:
	var size: Vector3 = Parts.DB.stairs.size
	var steps := 13
	var rise := (size.y + Parts.BOARD) / steps
	var run := size.z / steps
	var tread := 0.071
	var flat_across := FLAT * ACROSS
	for i in steps:
		var y := (i + 1) * rise
		var z := size.z * 0.5 - (i + 0.5) * run
		_plank(Vector3(0, y - tread * 0.5, z), Vector3(run, size.x, tread),
			PINE.darkened(_rng.randf_range(0, 0.15)), flat_across, 0.012)
		var front := z + run * 0.5 - 0.02
		var back := z - run * 0.5
		_plank(Vector3(0, y - (rise + tread) * 0.5, (front + back) * 0.5),
			Vector3(rise - tread, size.x - 0.05, front - back), BEAM, ACROSS, 0.012)
		if i == steps - 1:
			continue
		var length := size.z - run * (i + 1)
		var center := (length - size.z) * 0.5
		_plank(Vector3(0, y - rise * 0.5, center), Vector3(size.x - 0.12, length, rise),
			PINE.darkened(_rng.randf_range(0.13, 0.29)), FLAT, 0.016)
	# Stringers sit under the projecting tread edges.
	var slope := Basis(Vector3.RIGHT, -atan2(run, rise))
	var stringer_length := Vector2(run, rise).length() * (steps - 2.6)
	for side: float in [-1, 1]:
		var center := Vector3(side * (size.x * 0.5 - 0.034), rise * (steps * 0.5 - 1), 0)
		_plank(center, Vector3(0.058, stringer_length, 0.172), BEAM, slope)


const SHINGLE := Color("58434a")


func _battlement() -> void:
	var height: float = Parts.DB.battlement.size.y
	_panel(0, Parts.MODULE, 0.16, Parts.SILL - 0.12)
	for y: float in [0.09, Parts.SILL - 0.08]:
		_plank(Vector3(0, y, 0), Vector3(0.18, Parts.MODULE, 0.30), BEAM, ACROSS)
	for sign_x: float in [-1, 1]:
		var x := sign_x * (HALF - Parts.TOOTH * 0.5)
		for j in 3:
			_plank(Vector3(x + (j-1)*0.22, height*0.5, 0), Vector3(0.22, height-0.09, 0.25),
				BEAM if j != 1 else PINE.darkened(0.23))
		_plank(Vector3(x, height-0.065, 0), Vector3(0.13, Parts.TOOTH+0.07, 0.37), PEG, ACROSS)
		for face: float in [-1, 1]:
			for y: float in [0.35, height-0.27]:
				_plank(Vector3(x,y,face*0.135), Vector3(0.115,Parts.TOOTH,0.038), IRON, ACROSS, 0.01, false)
				for dx: float in [-0.22,0.22]:
					_peg(x+dx,y,face*0.16,RIVET)


func _ladder() -> void:
	for x: float in [-0.37,0.37]:
		_plank(Vector3(x,(TOP+Parts.BOARD)*0.5,0), Vector3(0.12,TOP+Parts.BOARD,0.16),BEAM)
		for y: float in [0.24,TOP-0.11]:
			_plank(Vector3(x,y,-0.16),Vector3(0.12,0.12,0.18),PEG)
			_plank(Vector3(x,y,0),Vector3(0.14,0.09,0.19),IRON,Basis.IDENTITY,0.01,false)
	for i in 9:
		var y := (i+1)*0.30
		_plank(Vector3(0,y,0), Vector3(0.09,0.83,0.105),PINE,ACROSS)
		for x: float in [-0.37,0.37]:
			_peg(x,y,0.08)


func _pillar() -> void:
	_post(0,TOP,0.36)
	for y: float in [0.11,TOP-0.11]:
		_plank(Vector3(0,y,0),Vector3(0.45,0.22,0.45),PEG)
	for i in 4:
		var rot := Basis(Vector3.UP,i*PI/2)
		_plank(rot*Vector3(0.57,TOP-0.47,0),Vector3(0.19,1.22,0.19),BEAM,rot*Basis(Vector3.BACK,-PI/4))
		_plank(rot*Vector3(0.62,TOP-0.085,0),Vector3(0.17,0.98,0.21),BEAM,rot*ACROSS)


func _attic(triangle: bool) -> void:
	var rise := Parts.RISE
	if not triangle:
		_panel(0, Parts.MODULE - 0.36, 0.17, rise - 0.17)
		for y: float in [0.09, rise - 0.09]:
			_plank(Vector3(0, y, 0), Vector3(0.18, Parts.MODULE - 0.36, 0.26), BEAM, ACROSS)
		for side: float in [-1, 1]:
			_post(side * (HALF - 0.105), rise, 0.21)
			for face: float in [-1, 1]:
				_brace(Vector2(side * 1.06, 0.47), Vector2(side * 0.38, rise - 0.16), face * 0.113, 0.135, 0.075)
				_peg(side * 0.98, 0.56, face * 0.155)
		return
	var width := Parts.MODULE / 12.0
	for i in range(1, 12):
		var x := (i + 0.5) * width - HALF
		var height := rise * (i + 0.5) / 12.0
		var tint := BEAM if i == 11 else PINE.darkened(_rng.randf_range(0.02, 0.21))
		_plank(Vector3(x, height * 0.5, 0), Vector3(width, height, 0.19), tint,
			Basis.IDENTITY, 0.012, true, rise / Parts.MODULE)
	for face: float in [-1, 1]:
		var z := face * 0.128
		_plank(Vector3(0, 0.07, z), Vector3(0.14, Parts.MODULE, 0.09), BEAM, ACROSS)
		_brace(Vector2(-HALF, 0.03), Vector2(HALF, rise + 0.03), z, 0.16, 0.10)
		for x: float in [0.0, HALF - 0.105]:
			var h := (x + HALF) * rise / Parts.MODULE
			_plank(Vector3(x, h * 0.5, z), Vector3(0.16, h, 0.105), BEAM)
			_peg(x, 0.085, face * 0.19)
			_peg(x, h - 0.055, face * 0.19)


func _roof(sloped: bool) -> void:
	var rise := Parts.RISE if sloped else 0.0
	var length := Vector2(Parts.MODULE,rise).length()
	var tilt := Basis(Vector3.RIGHT,atan2(rise,Parts.MODULE))
	var center := Vector3(0,(rise+Parts.BOARD)*0.5,0)
	if sloped:
		# Extend only the downhill end. The ridge and wall joints stay on the grid.
		var overhang := length * 0.36 / Parts.MODULE
		center += tilt * Vector3.BACK * (overhang * 0.5)
		length += overhang
	for i in 10:
		var z := length*((i+0.5)/10.0-0.5)
		var rot := tilt*Basis(Vector3.RIGHT,0.105 if sloped else 0.0)
		_plank(center+tilt*Vector3(0,0,z),Vector3(0.145,Parts.MODULE,length/10.0+0.012),
			SHINGLE.lightened(_rng.randf_range(0,0.085)),rot*ACROSS,0.012)
	if sloped:
		# A dark fascia hides the end grain of the individual courses.
		for side: float in [-1, 1]:
			var edge := center + tilt * Vector3(side * (HALF - 0.015), 0, 0)
			_plank(edge, Vector3(0.105, length + 0.09, 0.215), PEG, tilt * FLAT)
			_plank(edge + tilt * Vector3(side * 0.05, 0.045, 0), Vector3(0.034, length, 0.045), BEAM, tilt * FLAT)
		_plank(center + tilt * Vector3(0, 0.035, -length * 0.5), Vector3(0.21, Parts.MODULE, 0.18), PEG, tilt * ACROSS)
	for x: float in [-1.14,0,1.14]:
		_plank(center+tilt*Vector3(x,-0.15,0),Vector3(0.17,length,0.18),BEAM,tilt*FLAT)
	for side: float in [-1,1]:
		_plank(center+tilt*Vector3(0,-0.135,side*(length*0.5-0.07)),Vector3(0.19,Parts.MODULE,0.14),PEG,tilt*ACROSS)


func _crown(bottom: float, top: float, y: float, h: float, color: Color) -> void:
	var cap := CylinderMesh.new()
	cap.radial_segments = 8
	cap.rings = 0
	cap.height = h
	cap.bottom_radius = bottom
	cap.top_radius = top
	_fitting(cap, Vector3.UP * y, color, Basis.IDENTITY)


func _spire() -> void:
	_floorboards()
	for i in 9:
		var tier := CylinderMesh.new()
		tier.radial_segments = 4
		tier.rings = 0
		tier.height = 0.28
		tier.bottom_radius = (1.51-i*0.16)*sqrt(2.0)
		tier.top_radius = tier.bottom_radius-0.29
		_fitting(tier,Vector3(0,0.28+i*0.25,0),SHINGLE.lightened(0.025*(i%3)),Basis(Vector3.UP,PI/4),true)
	for i in 4:
		var rot := Basis(Vector3.UP,i*PI/2)
		_plank(rot*Vector3(0,0.12,1.34),Vector3(0.19,2.85,0.18),BEAM,rot*ACROSS)
		var ridge := Vector3(1.46,0.18,1.46)
		var tip := Vector3(0,2.48,0)
		_plank(rot*((ridge+tip)*0.5),Vector3(0.13,ridge.distance_to(tip),0.13),PEG,
			rot*Basis(Quaternion(Vector3.UP,ridge.direction_to(tip))))
	# Octagonal metal socket, iron bands and a faceted finial.
	_crown(0.32, 0.15, 2.385, 0.19, IRON)
	_crown(0.32, 0.31, 2.31, 0.045, RIVET)
	_crown(0.16, 0.13, 2.49, 0.07, PEG)
	_crown(0.17, 0.17, 2.53, 0.05, RIVET)
	_crown(0.09, 0.145, 2.59, 0.08, IRON)
	_crown(0.145, 0.0, 2.69, 0.12, RIVET)
