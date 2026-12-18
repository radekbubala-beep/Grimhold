class_name Panels
## Smaller modal screens of a run: rewards, pause, settings, end of the run.


class RewardPanel:
	extends Control
	signal done

	func show_options(options: Array, night: int) -> void:
		for c in get_children():
			c.queue_free()
		var v := UI.modal(self, 860)
		v.add_child(UI.label("Świt po nocy %d" % night, 34, UI.BONE, true))
		v.add_child(UI.label("Artefakt dał ci %d odłamki świtu. Wybierz dodatkową nagrodę." % Items.DAWN_YIELD, 18, UI.DIM))
		var row := UI.hbox(v, 16)
		for i in options.size():
			row.add_child(_card(options[i], i))
		visible = true

	func _card(o: Dictionary, i: int) -> Button:
		var it: Dictionary = Items.DB[o.id]
		var b := UI.button("", func() -> void:
			Game.inst.pick_reward.rpc_id(1, i)
			visible = false
			done.emit())
		b.custom_minimum_size = Vector2(270, 250)
		var v := UI.vbox(b, 8)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = MOUSE_FILTER_IGNORE
		var ic := IconRect.make(it.icon, 84, it.color)
		ic.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(ic)
		var lines: Array = [[it.name + (" ×%d" % o.n if o.n > 1 else ""), 20, UI.BONE]]
		if it.has("rarity"):
			lines.append([Items.RARITY_NAMES[it.rarity], 16, it.color])
		lines.append([it.get("desc", "Surowiec"), 15, UI.DIM])
		for l: Array in lines:
			var lab := UI.wrap(UI.label(l[0], l[1], l[2]), 230)
			lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(lab)
		return b


class SettingsPanel:
	extends Control
	signal closed

	func _ready() -> void:
		var v := UI.modal(self, 620)
		v.add_child(UI.label("Ustawienia", 30, UI.BONE, true))
		add_fields(v)
		v.add_child(UI.button("Gotowe", func() -> void:
			Settings.save()
			closed.emit()))

	static func add_fields(v: VBoxContainer) -> void:
		_slider(v, "Czułość myszy", 0.05, 2.0, 0.05, Settings.sensitivity, func(x: float) -> void: Settings.sensitivity = x)
		_slider(v, "Pole widzenia", 60, 110, 1, Settings.fov, func(x: float) -> void: Settings.fov = x)
		_slider(v, "Głośność", 0.0, 1.0, 0.05, Settings.vol_master, func(x: float) -> void:
			Settings.vol_master = x
			Sfx.apply_volumes())
		_slider(v, "Muzyka", 0.0, 1.0, 0.05, Settings.vol_music, func(x: float) -> void:
			Settings.vol_music = x
			Sfx.apply_volumes())
		_slider(v, "Efekty", 0.0, 1.0, 0.05, Settings.vol_sfx, func(x: float) -> void:
			Settings.vol_sfx = x
			Sfx.apply_volumes())
		var row := UI.hbox(v, 12)
		var t := UI.label("Pełny ekran", 18)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(t)
		var chk := CheckButton.new()
		chk.button_pressed = Settings.fullscreen
		chk.toggled.connect(func(on: bool) -> void: Settings.fullscreen = on)
		row.add_child(chk)

	static func _slider(v: VBoxContainer, title: String, lo: float, hi: float, step: float, now: float, set_value: Callable) -> void:
		var row := UI.hbox(v, 12)
		var t := UI.label(title, 18)
		t.custom_minimum_size.x = 190
		row.add_child(t)
		var s := HSlider.new()
		s.min_value = lo
		s.max_value = hi
		s.step = step
		s.value = now
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(s)
		var n := UI.label(str(snappedf(now, 0.01)), 18, UI.DIM)
		n.custom_minimum_size.x = 60
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(n)
		s.value_changed.connect(func(x: float) -> void:
			n.text = str(snappedf(x, 0.01))
			set_value.call(x))


class PausePanel:
	extends Control
	signal resume
	var _menu: VBoxContainer

	func _ready() -> void:
		_menu = UI.modal(self, 420)
		_menu.add_child(UI.label("Pauza" if not Net.online else "Menu", 30, UI.BONE, true))
		if Net.online:
			_menu.add_child(UI.label("W kooperacji gra toczy się dalej.", 16, UI.DIM))
		_menu.add_child(UI.button("Wróć do gry", func() -> void: resume.emit()))
		_menu.add_child(UI.button("Ustawienia", _settings))
		if not Net.online and not Net.sandbox and Game.inst.phase == Game.Phase.DAY:
			if Game.RunSave.available():
				_menu.add_child(UI.label("Masz już zapisane podejście solo.", 16, UI.DIM))
			elif not Game.inst._dawn_pending and Game.inst._pending_rewards.is_empty():
				_menu.add_child(UI.button("Zapisz i wyjdź", func() -> void:
					if not Game.RunSave.suspend(Game.inst):
						_menu.add_child(UI.label("Nie udało się zapisać gry.", 16, UI.BLOOD))))
		_menu.add_child(UI.button("Opuść podejście", func() -> void: Net.leave_to_menu()))

	func _settings() -> void:
		var s := SettingsPanel.new()
		add_child(s)
		s.closed.connect(s.queue_free)


class GameOverPanel:
	extends Control

	func show_stats(reason: String, st: Dictionary, earned: int) -> void:
		var v := UI.modal(self, 620)
		v.add_child(UI.label("Koniec podejścia", 40, UI.BONE, true))
		v.add_child(UI.label(reason, 20, UI.BLOOD.lightened(0.25)))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 40)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		for pair: Array in [["Przetrwane noce", str(st.nights)], ["Rekord", str(Settings.profile.best)],
				["Pokonane potwory", str(st.kills)], ["Zbudowane elementy", str(st.built)], ["Czas podejścia", UI.clock(st.time)]]:
			grid.add_child(UI.label(pair[0], 18, UI.DIM))
			grid.add_child(UI.label(pair[1], 20))
		v.add_child(UI.label("+%d popiołu dusz   (razem %d)" % [earned, Settings.profile.currency], 22, UI.CURSE.lightened(0.2)))
		if not Game.inst._test:
			var cls: String = st.cls
			v.add_child(UI.label("+%d maestrii   (%s: %s)" % [st.get("mastery", 0), Classes.DB[cls].name, Progress.mastery_text(Settings.mastery(cls))], 18, Color(Classes.DB[cls].color).lightened(0.3)))
			v.add_child(UI.button("Drzewko progresji", func() -> void:
				var t := TreeScreen.new()
				add_child(t)
				t.closed.connect(t.queue_free)))
		if multiplayer.is_server():
			v.add_child(UI.button("Nowe podejście", func() -> void: Net.return_to_lobby()))
		else:
			v.add_child(UI.label("Host może rozpocząć nowe podejście…", 17, UI.DIM))
		v.add_child(UI.button("Menu główne", func() -> void: Net.leave_to_menu()))
		visible = true
