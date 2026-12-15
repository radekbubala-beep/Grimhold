extends MeshInstance3D
## A short strip of sampled edge positions. Age in seconds keeps the same fade at low FPS.
var strip := ImmediateMesh.new()
var edges: Array[Vector3] = []
var times: Array[float] = []
var clock := 0.0
var lifetime := 0.085


func _init(tint: Color, seconds: float) -> void:
	lifetime = seconds
	var mat := Grey.flat_unique(tint)
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = mat
	mesh = strip


func reset() -> void:
	times.clear()
	edges.clear()
	strip.clear_surfaces()


func sample(delta: float, active: bool, a := Vector3.ZERO, b := Vector3.ZERO) -> void:
	clock += delta
	while not times.is_empty() and clock - times[0] > lifetime:
		times.pop_front()
		edges.pop_front()
		edges.pop_front()
	if active and (times.is_empty() or edges[-1].distance_squared_to(b) > 0.000001):
		edges.append(a)
		edges.append(b)
		times.append(clock)
	if strip.get_surface_count():
		strip.clear_surfaces()
	if times.size() < 2:
		return
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in times.size():
		var fade := 1.0 - (clock - times[i]) / lifetime
		strip.surface_set_color(Color(1, 1, 1, fade * 0.08))
		strip.surface_add_vertex(edges[i * 2])
		strip.surface_set_color(Color(1, 1, 1, fade * fade))
		strip.surface_add_vertex(edges[i * 2 + 1])
	strip.surface_end()
