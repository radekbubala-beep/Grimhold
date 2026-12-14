extends Node3D
## Title screen: the cursed artifact in the dark, menu on the left.

var _ui := Control.new()
var _column: VBoxContainer
var _status: Label
var _name: LineEdit
var _ip: LineEdit
var _heart := Node3D.new()
var _sky := SkyCycle.new()


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_stage()
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui.theme = UI.theme()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	_column = VBoxContainer.new()
	_column.anchor_bottom = 1.0
	_column.offset_left = 130
	_column.offset_right = 600
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_ui.add_child(_column)
	Net.session_failed.connect(_on_failed)
	_show_main()
	if Net.message != "":
		_status.text = Net.message
		Net.message = ""


func _stage() -> void:
	add_child(_sky)
	Grey.box(self, Vector3(120, 1, 120), Vector3(0, -0.5, 0), Grey.grid(Color("4a4f48")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 22:
		var a := rng.randf_range(-1.9, 0.4) + PI * 0.5 + PI
		var d := rng.randf_range(11.0, 30.0)
		var h := rng.randf_range(2.0, 8.0)
		var b := Grey.box(self, Vector3(rng.randf_range(1.0, 4.0), h, rng.randf_range(1.0, 3.0)), Vector3(cos(a) * d + 3.0, h * 0.5, sin(a) * d), Grey.grid(Color("4e5256")))
		b.rotation.y = rng.randf() * TAU
	_heart.position = Vector3(2.3, 0, 0)
	add_child(_heart)
	Structure.build_visual(_heart, "heart")
	var l := OmniLight3D.new()
	l.light_color = Color("8f5cf0")
	l.light_energy = 4.0
	l.omni_range = 14.0
	l.position.y = 1.6
	_heart.add_child(l)
	for i in 5:
		var wall := Node3D.new()
		wall.position = Vector3(2.8 + (i - 2) * Parts.MODULE, 0, -4.0)
		add_child(wall)
		Structure.build_visual(wall, "gate" if i == 2 else "wall")
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.5, 6.2)
	cam.rotation_degrees = Vector3(1.5, 0, 0)
	cam.fov = 55
	add_child(cam)


func _process(delta: float) -> void:
	_sky.show_state(true, 0.0, "", delta * 4.0)
	_heart.rotation.y += delta * 0.3


func _clear() -> void:
	for c in _column.get_children():
		_column.remove_child(c)
		c.queue_free()
	_column.add_child(UI.label("GRIMHOLD", 92, UI.BONE, true))
	_column.add_child(UI.label("Buduj za dnia. Przetrwaj noc. Powstań znowu.", 20, UI.DIM))
	var gap := Control.new()
	gap.custom_minimum_size.y = 36
	_column.add_child(gap)


func _add_status() -> void:
	_status = UI.wrap(UI.label("", 18, UI.EMBER), 420)
	_column.add_child(_status)


func _btn(text: String, action: Callable) -> Button:
	var b := UI.button(text, action, 320)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_column.add_child(b)
	return b


func _show_main() -> void:
	_clear()
	_btn("Graj solo", Net.start_solo).grab_focus()
	_btn("Kooperacja", _show_coop)
	_btn("Drzewko progresji", _show_tree)
	_btn("Maestrie", _show_mastery)
	if OS.is_debug_build():
		_btn("Poligon (tryb testowy)", func() -> void: Net.start_sandbox())
		_btn("Profil: " + Settings.PROFILES[Settings.profile_mode], func() -> void:
			var modes := Settings.PROFILES.keys()
			Settings.use_profile(modes[(modes.find(Settings.profile_mode) + 1) % modes.size()])
			_show_main())
	_btn("Ustawienia", _show_settings)
	_btn("Wyjdź", get_tree().quit)
	var p := Settings.profile
	if int(p.best) > 0 or int(p.currency) > 0:
		_column.add_child(UI.label("Rekord: %d nocy   ·   popiół dusz: %d" % [p.best, p.currency], 17, UI.DIM))
	_add_status()


func _show_tree() -> void:
	var t := TreeScreen.new()
	_ui.add_child(t)
	t.closed.connect(func() -> void:
		t.queue_free()
		_show_main())


func _show_mastery() -> void:
	var m := MasteryScreen.new()
	_ui.add_child(m)
	m.closed.connect(func() -> void:
		m.queue_free()
		_show_main())


func _show_coop() -> void:
	_clear()
	_name = _field("Twoje imię", Settings.player_name)
	_name.max_length = 20
	_btn("Załóż grę", _host)
	_ip = _field("Adres IP hosta", Settings.last_ip)
	_btn("Dołącz", _join)
	_btn("Wróć", _show_main)
	_add_status()
	var ips := Array(IP.get_local_addresses()).filter(func(a: String) -> bool: return a.begins_with("192.168.") or a.begins_with("10."))
	if not ips.is_empty():
		_column.add_child(UI.label("Twój adres w sieci lokalnej: %s   (port UDP %d)" % [ips[0], Net.PORT], 16, UI.DIM))


func _field(title: String, value: String) -> LineEdit:
	_column.add_child(UI.label(title, 16, UI.DIM))
	var e := LineEdit.new()
	e.text = value
	e.custom_minimum_size = Vector2(320, 46)
	e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(e)
	return e


func _remember() -> void:
	var n := _name.text.strip_edges()
	Settings.player_name = n if n != "" else "Wędrowiec"
	Settings.last_ip = _ip.text.strip_edges()
	Settings.save()


func _host() -> void:
	_remember()
	if Net.host() != OK:
		_status.text = "Nie udało się założyć gry. Port %d może być zajęty." % Net.PORT


func _join() -> void:
	_remember()
	_status.text = "Łączenie z %s…" % Settings.last_ip
	if Net.join(Settings.last_ip) != OK:
		_status.text = "To nie wygląda na poprawny adres IP."


func _on_failed(text: String) -> void:
	_status.text = text


func _show_settings() -> void:
	var s := Panels.SettingsPanel.new()
	_ui.add_child(s)
	s.closed.connect(s.queue_free)
