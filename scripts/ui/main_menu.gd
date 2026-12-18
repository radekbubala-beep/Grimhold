extends Node3D
## Title navigation owns no persistent data. A page is discarded when switching tabs.

const Style := preload("res://scripts/ui/title_style.gd")
const Stage := preload("res://scripts/ui/title_stage.gd")
const PAGE_SIZE := 6

const Avatar := preload("res://scripts/player/avatar.gd")
var _veil: ColorRect
var _preview: ShowStage
var _choices: Array
var _values: Array[Label] = []
var _styles := []

var _ui := Control.new()
var _column := VBoxContainer.new()
var _page: VBoxContainer
var _dev: Button
var _status: Label
var _name: LineEdit
var _ip: LineEdit
var _back: Callable
var _connecting := false
var _return_focus := "Graj"


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless":
		add_child(Stage.new())
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui.theme = Style.theme()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	var shade := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/title_shade.gdshader")
	shade.material = mat
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(shade)
	_column.anchor_left = 0.214
	_column.anchor_right = 0.214
	_column.anchor_bottom = 1.0
	_column.offset_left = -322
	_column.offset_right = 322
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_ui.add_child(_column)
	if OS.is_debug_build():
		_dev = UI.button("Dev Tools", _show_dev, 136)
		_dev.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_dev.offset_left = 30
		_dev.offset_top = -85
		_dev.offset_right = 166
		_dev.offset_bottom = -37
		_dev.add_theme_font_size_override("font_size", 16)
		_dev.add_theme_color_override("font_color", Style.MUTED)
		_dev.add_theme_stylebox_override("normal", Style.surface(Color.TRANSPARENT, Color.TRANSPARENT, 14))
		_ui.add_child(_dev)
	Net.session_failed.connect(_on_failed)
	_show_main()


func _input(event: InputEvent) -> void:
	if _column.visible and _back.is_valid() and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_back.call()


func _clear(back: Callable) -> void:
	if is_instance_valid(_preview):
		_veil.queue_free()
		_preview.queue_free()
		_preview = null
	_back = back
	_status = null
	if _dev:
		_dev.visible = not back.is_valid()
	for c in _column.get_children():
		_column.remove_child(c)
		c.queue_free()
	_page = UI.vbox(_column, 10)
	_page.modulate.a = 0.12
	_page.create_tween().tween_property(_page, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)


func _show_main() -> void:
	_clear(Callable())
	_page.add_child(Style.logo(618))
	var gap := Control.new()
	gap.custom_minimum_size.y = 42
	_page.add_child(gap)
	var actions := {"Graj": _show_play, "Progresja": _show_progress, "Postać": _show_avatar, "Kronika": _show_chronicle,
			"Ustawienia": _show_settings, "Wyjdź": get_tree().quit}
	for title: String in actions:
		var b := Style.Entry.new(title, actions[title], Style.display())
		_page.add_child(b)
		if _return_focus == title:
			b.grab_focus()
	if _return_focus == "Dev Tools" and _dev:
		_dev.grab_focus()
	if Net.message != "":
		_note(Net.message, Style.LIGHT)
		Net.message = ""


func _panel(title: String, back := _show_main) -> void:
	_clear(back)
	if back == _show_main:
		_return_focus = title
	_page.add_child(Style.logo(368))
	_page.add_theme_constant_override("separation", 30)
	var card := PanelContainer.new()
	_page.add_child(card)
	_page = UI.vbox(card, 18)
	_page.add_child(Style.heading(title, 36))
	Style.rule(_page)


func _note(text: String, tint := Style.MUTED) -> Label:
	var l := UI.wrap(UI.label(text, 19, tint))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.add_child(l)
	return l


func _btn(text: String, action: Callable) -> Button:
	var b := UI.button(text, action)
	b.custom_minimum_size.y = 64
	_page.add_child(b)
	return b


func _back_button() -> Button:
	var back := _btn("Wróć", _back)
	back.add_theme_stylebox_override("normal", Style.surface(Color.TRANSPARENT, Color.TRANSPARENT, 14))
	back.add_theme_color_override("font_color", Style.MUTED)
	back.add_theme_font_size_override("font_size", 21)
	back.custom_minimum_size = Vector2(220, 52)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return back


func _show_play(focus_coop := false) -> void:
	_panel("Graj")
	var solo := Style.choice(_page, "Graj solo", "1 gracz", Net.start_solo)
	if Game.RunSave.available():
		Style.choice(_page, "Wznów solo", "Zapisany dzień", func() -> void:
			if not Game.RunSave.resume_day():
				_page.add_child(UI.label("Nie udało się odczytać zapisu.", 17, UI.BLOOD)))
	var coop := Style.choice(_page, "Kooperacja", "Do %d graczy" % Net.MAX_PLAYERS, _show_coop)
	_back_button()
	(coop if focus_coop else solo).grab_focus()


func _show_progress(focus_tree := false) -> void:
	_panel("Progresja")
	var available := 0
	for cls in Classes.ORDER:
		available += Settings.mastery_points(cls)
	var mastery := Style.choice(_page, "Maestrie", "Wolne punkty   ·   %d" % available, _show_mastery)
	var ash := "Popiół dusz   ·   %d" % int(Settings.profile.currency)
	var tree := Style.choice(_page, "Drzewko progresji", ash, _show_tree)
	_back_button()
	(tree if focus_tree else mastery).grab_focus()


func _show_tree() -> void:
	_column.hide()
	var t := TreeScreen.new()
	_ui.add_child(t)
	t.closed.connect(_close_progress.bind(t))


func _show_mastery() -> void:
	_column.hide()
	var m := MasteryScreen.new()
	_ui.add_child(m)
	m.closed.connect(_close_progress.bind(m))


func _close_progress(screen: Control) -> void:
	screen.queue_free()
	_column.show()
	_show_progress(screen is TreeScreen)


func _show_coop() -> void:
	_panel("Kooperacja", _leave_coop)
	_name = _field("Twoje imię", Settings.player_name)
	_name.max_length = 20
	_btn("Załóż grę", _host).grab_focus()
	_ip = _field("Adres IP hosta", Settings.last_ip)
	_ip.text_submitted.connect(func(_value: String) -> void: _join())
	_btn("Dołącz", _join)
	var ips := Array(IP.get_local_addresses()).filter(func(a: String) -> bool:
		return a.begins_with("192.168.") or a.begins_with("10."))
	if not ips.is_empty():
		_note("Twój adres w sieci lokalnej   %s   ·   UDP %d" % [ips[0], Net.PORT])
	_status = _note("", Style.LIGHT)
	_back_button()


func _leave_coop() -> void:
	if _connecting:
		Net.leave()
		_connecting = false
	_show_play(true)


func _field(title: String, value: String) -> LineEdit:
	var row := UI.hbox(_page, 16)
	var label := UI.label(title, 19, Style.IVORY)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.custom_minimum_size.x = 170
	row.add_child(label)
	var edit := LineEdit.new()
	edit.text = value
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	return edit


func _remember() -> void:
	var n := _name.text.strip_edges()
	Settings.player_name = n if n != "" else "Wędrowiec"
	Settings.last_ip = _ip.text.strip_edges()
	Settings.save()


func _host() -> void:
	_remember()
	_connecting = false
	if Net.host() != OK:
		_status.text = "Nie udało się założyć gry. Port %d może być zajęty." % Net.PORT


func _join() -> void:
	if _connecting:
		return
	if _ip.text.strip_edges().is_empty():
		_status.text = "Podaj adres IP hosta."
		return
	_remember()
	_status.text = "Łączenie z %s…" % Settings.last_ip
	_connecting = Net.join(Settings.last_ip) == OK
	if not _connecting:
		_status.text = "To nie wygląda na poprawny adres IP."


func _on_failed(text: String) -> void:
	_connecting = false
	if _status:
		_status.text = text
	else:
		Net.message = text
		_show_main()


func _show_chronicle(page := 0) -> void:
	_panel("Kronika")
	var profile := Settings.profile
	var runs: Array = profile.runs
	_note("Rekord nocy   ·   %d          Popiół dusz   ·   %d" % [int(profile.best), int(profile.currency)], Style.IVORY)
	if runs.is_empty():
		_note("Tu pojawią się zakończone podejścia.")
	else:
		_history_row(["Data", "Klasa", "Gracze", "Noce", "Pokonani"], Style.GOLD)
		for i in range(page * PAGE_SIZE, mini((page + 1) * PAGE_SIZE, runs.size())):
			var r: Dictionary = runs[i]
			var cls: Dictionary = Classes.DB.get(r.get("cls", ""), {})
			_history_row([r.get("date", "—"), cls.get("name", "—"), int(r.get("party", 1)),
					int(r.get("nights", 0)), int(r.get("kills", 0))], Style.IVORY)
		if runs.size() > PAGE_SIZE:
			var pages := ceili(float(runs.size()) / PAGE_SIZE)
			var row := UI.hbox(_page, 12)
			var prev := UI.button("Nowsze", _show_chronicle.bind(page - 1), 180)
			prev.disabled = page == 0
			row.add_child(prev)
			var n := UI.label("%d / %d" % [page + 1, pages], 18, Style.MUTED)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(n)
			var next := UI.button("Starsze", _show_chronicle.bind(page + 1), 180)
			next.disabled = page == pages - 1
			row.add_child(next)
	_back_button().grab_focus()


func _history_row(cells: Array, tint: Color) -> void:
	var row := UI.hbox(_page, 8)
	for i in cells.size():
		var l := UI.label(str(cells[i]), 18, tint)
		l.custom_minimum_size.x = [128, 132, 72, 64, 96][i]
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if i >= 2:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(l)


func _show_settings() -> void:
	_panel("Ustawienia", _save_settings)
	_return_focus = "Ustawienia"
	Panels.SettingsPanel.add_fields(_page)
	_btn("Gotowe", _save_settings).grab_focus()


func _save_settings() -> void:
	Settings.save()
	_show_main()


func _show_dev() -> void:
	if not OS.is_debug_build():
		return
	_panel("Dev Tools")
	_btn("Poligon", func() -> void: Net.start_sandbox())
	_btn("Profil: " + Settings.PROFILES[Settings.profile_mode], _cycle_profile).grab_focus()
	_note("Kliknij profil, aby go zmienić. Poligon korzysta z osobnego profilu testowego.")
	_back_button()


func _cycle_profile() -> void:
	var modes := Settings.PROFILES.keys()
	Settings.use_profile(modes[(modes.find(Settings.profile_mode) + 1) % modes.size()])
	_show_dev()


func _show_avatar() -> void:
	_panel("Postać")
	_choices = Avatar.current.duplicate()
	_styles = [[2, 1], [3, 0]]
	_values.clear()
	_veil = ColorRect.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color("080b11b0")
	_ui.add_child(_veil)
	_ui.move_child(_veil, _column.get_index())
	_preview = ShowStage.new()
	_preview.anchor_left = 0.46
	_preview.anchor_right = 0.92
	_preview.anchor_top = 0.08
	_preview.anchor_bottom = 0.92
	_ui.add_child(_preview)
	_preview.show_outfit("warrior", {}, true)
	var titles := ["Sylwetka", "Skóra", "Fryzura", "Zarost", "Kolor włosów"]
	for i in titles.size():
		var row := UI.hbox(_page, 8)
		var title := UI.label(titles[i], 20, Style.MUTED)
		title.custom_minimum_size.x = 164
		row.add_child(title)
		row.add_child(UI.button("◀", _cycle_avatar.bind(i, -1), 54))
		var value := UI.label("", 22, Style.LIGHT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)
		_values.append(value)
		row.add_child(UI.button("▶", _cycle_avatar.bind(i, 1), 54))
	_note("Przeciągnij, aby obrócić. Kółkiem przybliż twarz.")
	_btn("Zapisz", _save_avatar).grab_focus()
	_back_button()
	_cycle_avatar(0, 0)


func _cycle_avatar(index: int, step: int) -> void:
	_styles[_choices[0]] = [_choices[2], _choices[3]]
	_choices[index] = posmod(_choices[index] + step, Avatar.OPTIONS[index].size())
	if index == 0:
		_choices[2] = _styles[_choices[0]][0]
		_choices[3] = _styles[_choices[0]][1]
	for i in _values.size():
		_values[i].text = Avatar.OPTIONS[i][_choices[i]]
	_preview.body.profile = _choices
	_preview.body.apply_skin("default")


func _save_avatar() -> void:
	if Avatar.save(_choices) == OK:
		_show_main()
	else:
		_note("Nie udało się zapisać wyglądu.", UI.BLOOD)
