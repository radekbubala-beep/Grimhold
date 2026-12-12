class_name ShowStage
extends SubViewportContainer
## Start screen: the chosen class on a small lit stage. Drag with the mouse to turn it around.

var body: ClassBody
var _view := SubViewport.new()
var _pivot := Node3D.new()
var _rim: SpotLight3D
var _drag := false
var _turn := PI - 0.4  ## Radians; where the drag left it. Bodies face -Z, the camera looks from +Z.


func _ready() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_DRAG
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UI.INK.darkened(0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("3a4252")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = UI.INK
	env.fog_density = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)

	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.25, 5.6)
	_view.add_child(cam)
	cam.look_at(Vector3(0, 0.98, 0))

	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2c0")
	key.light_energy = 1.3
	key.shadow_enabled = true
	key.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-35), 0)
	_view.add_child(key)
	_rim = _spot(Vector3(1.6, 2.6, -2.2), 6.0, 34.0)  # Behind: outlines the class in its colour.
	var fill := _spot(Vector3(-2.4, 1.4, 2.2), 1.2, 50.0)
	fill.light_color = Color("8fa8d8")

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("1c1f26")
	floor_mat.roughness = 0.95
	var disc := CylinderMesh.new()
	disc.top_radius = 1.5
	disc.bottom_radius = 1.6
	disc.height = 0.08
	Grey.mesh(_view, disc, Vector3(0, -0.04, 0), floor_mat)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = UI.EMBER
	ring_mat.emission_enabled = true
	ring_mat.emission = UI.EMBER
	ring_mat.emission_energy_multiplier = 1.4
	var ring := TorusMesh.new()
	ring.inner_radius = 1.47
	ring.outer_radius = 1.5
	Grey.mesh(_view, ring, Vector3(0, 0.005, 0), ring_mat)
	_view.add_child(_pivot)


func _spot(pos: Vector3, energy: float, angle: float) -> SpotLight3D:
	var s := SpotLight3D.new()
	s.position = pos
	s.light_energy = energy
	s.spot_angle = angle
	s.spot_range = 9.0
	_view.add_child(s)
	s.look_at(Vector3(0, 1.0, 0))
	return s


## A new class steps on the stage and presents itself.
func show_class(cls: String) -> void:
	if body and body.cls == cls:
		return
	if body:
		_pivot.remove_child(body)
		body.queue_free()
	body = ClassBody.make(cls)
	_pivot.rotation.y = _turn
	body.set_armed(true)
	_pivot.add_child(body)
	_rim.light_color = Color(Classes.DB[cls].color).lightened(0.2)
	body.show_off()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		_turn += e.relative.x * 0.01
		accept_event()


func _process(delta: float) -> void:
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, _turn, 1.0 - exp(-10.0 * delta))
