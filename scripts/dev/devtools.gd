class_name Devtools
extends CanvasLayer
## Test range tools: panel (F1), shortcuts, statistics and debug drawing. Exists only while Net.sandbox is on, so every
## switch reads as "off" in a normal run. Game code asks Devtools.on("god") or Devtools.num("speed", 1.0).

const FORT_PATH := "user://sandbox_fort.json"
const FLAG_NAMES := {
	"god": "Nieśmiertelność  [F4]", "energy": "Nieskończona kondycja i mana", "ammo": "Nieskończone strzały", "tools": "Narzędzia zawsze pod ręką", "cds": "Bez odnowienia (umiejętności, hak, balista, dzwon, artefakt)",
	"fly": "Latanie przez ściany  [F2]", "freeze": "Zamroź potwory", "clock": "Zatrzymaj zegar dnia i nocy",
	"build": "Darmowe budowanie (także nocą)", "solid": "Niezniszczalny artefakt i budowle",
	"stats": "Statystyki i inspektor celownika  [F3]", "paths": "Ścieżki i cele potworów", "nav": "Siatka nawigacji (20 m)",
	"shapes": "Kształty kolizji", "nohud": "Ukryj interfejs i dłonie",
}

## Points of an account's life to jump to: mastery of every class, unlocked nodes, ash.
const STAGES := {
	"Nowe konto": [1, [], 0],
	"Po kilku podejściach": [2, ["slit", "bomb", "shrine"], 40],
	"Środek gry": [3, ["slit", "tar", "bomb", "hook", "shrine", "frost"], 60],
	"Wszystko": [6, [], 0],  # The whole tree, whatever it holds.
}

static var inst: Devtools

var flags := {"god": true, "ammo": true, "tools": true, "clock": true, "stats": true}
var nums := {}
var open := false

var _checks := {}  ## flag -> CheckBox
var _root := Control.new()
var _panel := PanelContainer.new()
var _tabs := TabContainer.new()
var _info: Label
var _kind := "ghoul"
var _count := 1
var _dummy := false
var _night: SpinBox
var _event: OptionButton
var _abil_box: VBoxContainer
var _mastery_btns: Array[Button] = []
var _perk_box: VBoxContainer
var _ash: Label
var _tree_screen: TreeScreen
var _node_btns := {}  ## progression node -> Button
var _bal_table: OptionButton
var _bal_entry: OptionButton
var _bal_grid: GridContainer
var _tables := {"Potwory": Bestiary.DB, "Klasy": Classes.DB, "Umiejętności": Classes.ABIL, "Bronie": Items.LINES, "Przedmioty": Items.DB, "Budowle": Parts.DB}
var _originals := {}
var _hits: Array = []  ## [[time in ms, amount]]
var _draw := MeshInstance3D.new()
var _shape_t := 0.0
var _line_mat := StandardMaterial3D.new()
var _busy := false  ## A layout is being placed piece by piece.
var _history: Array[String] = []
var mannequin: ClassBody  ## See spawn_mannequin.
var _mannequin_state := "idle"
var _history_i := 0


static func on(flag: String) -> bool:
	return inst != null and inst.flags.get(flag, false)


static func num(key: String, fallback: float) -> float:
	return inst.nums.get(key, fallback) if inst else fallback


static func note_damage(amount: float) -> void:
	if inst:
		inst._hits.append([Time.get_ticks_msec(), amount])


func _enter_tree() -> void:
	inst = self
	if natural():
		flags = {"stats": true}


func _exit_tree() -> void:
	if inst == self:
		inst = null
	Engine.time_scale = 1.0
	get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
	for t: String in _tables:
		_restore(t)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	for t: String in _tables:
		_originals[t] = _tables[t].duplicate(true)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.disable_fog = true
	_draw.material_override = mat
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.albedo_color = Color("3fd0ff")
	_line_mat.disable_fog = true
	_draw.mesh = ImmediateMesh.new()
	_draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_draw)
	_build_ui()


## The run has just started.
func begin() -> void:
	Game.inst.structures.place("heart", Vector3(0, 0, -6), 0.0)
	if not natural():
		_me().inv.full_kit()


## The test profile plays by the normal rules: nothing is free until it is switched on.
func natural() -> bool:
	return Settings.profile_mode == "test"


func _game() -> Game:
	return Game.inst


func _me() -> Player:
	return Game.inst.me()


# --- Input ------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if open and e.is_action_pressed("pause"):
		show_panel(false)
		get_viewport().set_input_as_handled()
		return
	if not (e is InputEventKey and e.pressed and not e.echo) or not _game().started:
		return
	var handled := true
	match (e as InputEventKey).keycode:
		KEY_F1: show_panel(not open)
		KEY_F2: set_flag("fly", not on("fly"))
		KEY_F3: set_flag("stats", not on("stats"))
		KEY_F4: set_flag("god", not on("god"))
		KEY_F5: spawn()
		KEY_F6: next_phase()
		KEY_F7: give_materials(30)
		KEY_F8: spawn("boss", 1)
		KEY_F9: get_tree().paused = not get_tree().paused
		KEY_F10: step()
		KEY_F11: clear_enemies()
		KEY_F12: teleport(aim_point())
		_: handled = false
	if handled:
		get_viewport().set_input_as_handled()


func show_panel(v: bool) -> void:
	if v and (_game().hud.modal() or _game().phase == Game.Phase.OVER):
		return
	open = v
	_panel.visible = v
	if v:
		_show_progress()
	else:
		_close_tree()
		get_viewport().gui_release_focus()


func set_flag(flag: String, v: bool) -> void:
	flags[flag] = v
	if _checks.has(flag):
		_checks[flag].set_pressed_no_signal(v)
	match flag:
		"shapes":
			_shape_t = 0.0
			if not v:
				get_tree().call_group("dev_shapes", "queue_free")
		"nohud":
			_me().view.scale = Vector3.ONE * (0.0001 if v else 1.0)
			_game().hud.visible = not v


## One first-person swing at a seventh of the speed, to see that the arm comes from below the screen all the way
## through it (FPHand.shoulder_point / pull).
func slow_swing() -> void:
	Engine.time_scale = 0.15
	_me().view.swing()
	await get_tree().create_timer(0.4, true, false, true).timeout
	Engine.time_scale = 1.0


## Lets a paused game run for a single physics step.
func step() -> void:
	get_tree().paused = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	if inst == self and is_inside_tree():
		get_tree().paused = true


# --- Player -----------------------------------------------------------------------

func aim_point() -> Vector3:
	var p := _me()
	var hit := p.aim_ray(90.0, Tuning.L_WORLD | Tuning.L_BUILD)
	if hit:
		return hit.position
	return p.global_position + (p.aim_dir() * Vector3(1, 0, 1)).normalized() * 15.0


func teleport(to: Vector3) -> void:
	var edge := Tuning.MAP_HALF - 2.0
	_me().global_position = Vector3(clampf(to.x, -edge, edge), maxf(to.y, 0.0) + 0.1, clampf(to.z, -edge, edge))
	_me().velocity = Vector3.ZERO


func set_class(cls: String, abil: Array = []) -> void:
	var g := _game()
	var p := _me()
	var rarity := Items.rarity_of(p.inv.main())
	var armed := not p.act.unarmed()
	if cls != p.cls:
		p.perks = Settings.perks(cls).duplicate()
	p.cls = cls
	p.abil = Classes.valid_abilities(cls, abil, _known(cls))
	p.frenzy_t = 0.0
	p.ward = 0.0
	p.max_hp = p.info().hp
	p.max_mana = p.info().mana
	p.mana = p.max_mana
	p.blocking = false
	p.slow_walk = false
	p.act.cds.clear()
	p.act.charge = 0.0
	# Weapons of the old class do not fit the new one: its first weapon (and a shield) of the same rarity instead.
	for slot: String in Items.ARMOR_SLOTS:
		if p.inv.gear[slot] != "":
			p.inv.gear[slot] = Items.armor_id(cls, slot, Items.rarity_of(p.inv.gear[slot]))
	p.inv.gear.main = "%s_%d" % [Items.weapon_line(cls), rarity] if armed else ""
	p.inv.gear.off = "shield_%d" % rarity if armed and "shield" in Items.hands_of(cls).off else ""
	p.inv.push()
	p.restore(p.max_hp)
	p.view.show_tool(p.act.tool_name())
	Net.sandbox_cls = cls
	g._my_cls = cls
	# The HUD is laid out for one class, so it is made again.
	var old := g.hud
	g.remove_child(old)
	old.queue_free()
	g.hud = g._add(Hud.new(), "Hud")
	g.hud.visible = not on("nohud")
	g.move_child(self, -1)  # Input reaches the last sibling first.
	_show_progress()


func give_materials(n: int) -> void:
	for id: String in Items.DB:
		if Items.DB[id].kind == "mat":
			_me().inv.give(id, n)


## Weapons of your class and armour go straight on (what they replace is gone), anything else into the bag.
func give(id: String) -> void:
	var p := _me()
	var d: Dictionary = Items.DB[id]
	if d.kind in ["weapon", "armor"] and p.inv.put_on(id):
		return
	p.inv.give(id, d.stack)


## Both hands at once: lines from Items.LINES ("" = empty hand), in the given rarity.
func arm(main_line: String, off_line: String, r := 0) -> void:
	var inv := _me().inv
	inv.gear.main = "%s_%d" % [main_line, r] if main_line != "" else ""
	inv.gear.off = "%s_%d" % [off_line, r] if off_line != "" else ""
	inv.push()


## All four armour pieces of one tier, -1 takes the armour off.
func wear_set(r: int) -> void:
	var inv := _me().inv
	for slot: String in Items.ARMOR_SLOTS:
		inv.gear[slot] = Items.armor_id(_me().cls, slot, r) if r >= 0 else ""
	inv.push()


## Hand sets a class can hold, for the buttons: [label, main line, off line].
static func hand_sets(cls: String) -> Array:
	if cls == "warrior":
		return [["Miecz + tarcza", "sword", "shield"], ["Topór + tarcza", "waraxe", "shield"], ["Dwa topory", "waraxe", "waraxe"],
			["Wielki miecz", "greatsword", ""], ["Miecz bez tarczy", "sword", ""]]
	return [[Items.LINES[Items.weapon_line(cls)].names[0], Items.weapon_line(cls), ""]]


func clear_inventory() -> void:
	_me().inv.box.slots.fill(null)
	_me().inv.push()


# --- Monsters and time --------------------------------------------------------------

func spawn(kind := "", count := 0) -> void:
	if _game().phase == Game.Phase.OVER:
		return
	if kind == "":
		kind = _kind
	if count <= 0:
		count = _count
	var c := aim_point()
	for i in count:
		var a := i * 2.4  # Golden angle: an even disc for any number.
		var r := 1.1 * sqrt(i)
		var e := _game().raid.spawn_at(kind, Vector3(c.x + cos(a) * r, c.y, c.z + sin(a) * r))
		if _dummy:
			e.dummy = true
			e.max_hp = 1000.0
			e.hp = 1000.0


func spawn_edge() -> void:
	if _game().phase != Game.Phase.OVER:
		for i in _count:
			_game().raid.spawn(_kind)


func clear_enemies() -> void:
	var raid := _game().raid
	raid._queue.clear()
	for id: int in raid.all.keys():
		raid._die.rpc(id)


func next_phase() -> void:
	match _game().phase:
		Game.Phase.DAY:
			_game().start_night()
		Game.Phase.NIGHT:
			go_day(true)


## Dawn with rewards and healing, or just a change of the sky.
func go_day(dawn := false) -> void:
	var g := _game()
	if g.phase == Game.Phase.OVER:
		return
	clear_enemies()
	g.raid.stop()
	if dawn:
		show_panel(false)
		g.end_night()
	else:
		g.raid.prepare(g.night + 1)
		g._set_phase.rpc(Game.Phase.DAY, g.tempo().day, g.night, "")


## An empty night has no raid and lasts until it is changed by hand.
func go_night(n: int, event: String, wave: bool) -> void:
	var g := _game()
	if g.phase == Game.Phase.OVER:
		return
	clear_enemies()
	g.raid.stop()
	g.phase = Game.Phase.DAY
	g.night = n - 1
	g.raid.prepare(n)
	g.start_night(event)
	if not wave:
		g.raid.stop()


# --- Building -----------------------------------------------------------------------

func clear_structures() -> void:
	var st := _game().structures
	for sid: int in st.all.keys():
		if st.all[sid].part != "heart":
			st._drop_piece(sid)


func set_structures_hp(frac: float) -> void:
	for s: Structure in _game().structures.all.values():
		_game().structures._set_hp.rpc(s.sid, float(s.def().hp) * frac)


func save_fort() -> void:
	var out := []
	for s: Structure in _game().structures.all.values():
		if s.part != "heart":
			out.append([s.part, s.position.x, s.position.y, s.position.z, s.rotation.y, s.support])
	var f := FileAccess.open(FORT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"pieces": out, "module": Parts.MODULE, "storey": Parts.STOREY}))
	_game().hud.toast("Zapisano układ: %d elementów" % out.size() if f else "Nie udało się zapisać układu")


func load_fort() -> void:
	var f := FileAccess.open(FORT_PATH, FileAccess.READ)
	var data: Variant = JSON.parse_string(f.get_as_text()) if f else null
	# Legacy arrays used 2 m bays. The first dictionary format used 3 m bays.
	var module := 2.0
	var storey := 2.0
	if data is Dictionary:
		module = data.get("module", 3.0)
		storey = data.get("storey", 3.5)
		data = data.get("pieces")
	if data is Array and module > 0 and storey > 0:
		var origin := _game().structures.heart().position
		for piece: Array in data:
			if piece.size() != 6:
				continue
			piece[1] = origin.x + (piece[1] - origin.x) * Parts.MODULE / module
			piece[3] = origin.z + (piece[3] - origin.z) * Parts.MODULE / module
			piece[2] += floorf((piece[2] + 0.01) / storey) * (Parts.STOREY - storey)
	if not data is Array:
		_game().hud.toast("Nie ma zapisanego układu")
		return
	await place_all(data)


## Any piece, at the crosshair and facing the player.
func drop_piece(id: String) -> void:
	var at := aim_point()
	var to := _me().global_position - at
	_game().structures.place(id, Vector3(at.x, maxf(at.y, 0.0), at.z), roundf(atan2(to.x, to.z) / (PI / 2.0)) * PI / 2.0)


## A sample fort around the artifact.
func sample_fort() -> void:
	var heart := _game().structures.heart()
	if heart == null:
		return
	var c := heart.position
	var out := []
	for side in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		for i in 5:
			var part := "gate" if i == 2 and side % 2 == 0 else ("wall_stone" if side % 2 == 1 else "wall")
			for y: float in [0.0, Parts.STOREY]:
				var v := c + rot * Vector3((i - 2) * Parts.MODULE, y, 2.5 * Parts.MODULE)
				out.append(["wall" if y > 0.0 else part, v.x, v.y, v.z, side * PI / 2.0, 1.0 if y < 1.0 else 0.85])
		for i: float in [-3.0, 3.0]:
			var v := c + rot * Vector3(i, 0, 2.5 * Parts.MODULE + 2.0)
			out.append(["spikes", v.x, v.y, v.z, side * PI / 2.0, 1.0])
	for d: Array in [["turret", -3, -3], ["turret", 3, 3], ["torch", 3, -3.5], ["torch", -3, 3.5], ["workbench", -3.5, 0.5],
			["forge", 3.5, 0.5], ["alchemy", 3, -1.8], ["chest", -3.2, 2]]:
		out.append([d[0], c.x + d[1], 0.0, c.z + d[2], 0.0, 1.0])
	await place_all(out)


## Replaces everything but the artifact. One piece per physics step, so that neighbours find each other.
func place_all(list: Array) -> void:
	if _busy:
		return
	_busy = true
	clear_structures()
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	for d: Array in list:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		if d.size() == 6 and Parts.DB.has(d[0]):
			_game().structures.place(d[0], Vector3(d[1], d[2], d[3]), d[4], d[5])
	_busy = false


# --- Panel --------------------------------------------------------------------------

func _build_ui() -> void:
	_root.theme = UI.theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_info = UI.hud_label("", 15, UI.BONE)
	_info.position = Vector2(24, 150)
	_root.add_child(_info)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -760
	_panel.offset_right = -20
	_panel.offset_top = 80
	_panel.offset_bottom = -140
	_panel.visible = false
	_root.add_child(_panel)
	var v := UI.vbox(_panel, 8)
	v.add_child(UI.label("Poligon", 26, UI.BONE, true))
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override("font_size", 15)
	_tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE
	v.add_child(_tabs)
	_tab_player()
	_tab_progress()
	_tab_enemies()
	_tab_time()
	_tab_items()
	_tab_build()
	_tab_balance()
	_tab_view()
	_tab_console()


func _tab(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(sc)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	sc.add_child(m)
	return UI.vbox(m, 8)


func _head(v: Control, text: String) -> void:
	v.add_child(UI.label(text, 16, UI.EMBER))


func _flow(v: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	v.add_child(f)
	return f


func _btn(to: Control, text: String, action: Callable) -> Button:
	var b := UI.button(text, action)
	b.custom_minimum_size.y = 34
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_NONE
	to.add_child(b)
	return b


func _check(v: Control, flag: String) -> void:
	var c := CheckBox.new()
	c.text = FLAG_NAMES[flag]
	c.button_pressed = flags.get(flag, false)
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(x: bool) -> void: set_flag(flag, x))
	v.add_child(c)
	_checks[flag] = c


## Row of buttons of which one is chosen.
func _choice(v: Control, values: Array, names: Array, now: Variant, action: Callable) -> void:
	var f := _flow(v)
	var group := ButtonGroup.new()
	for i in values.size():
		var b := _btn(f, names[i], func() -> void: action.call(values[i]))
		b.toggle_mode = true
		b.button_group = group
		b.set_pressed_no_signal(values[i] == now)


func _spin(lo: float, hi: float, step_by: float, now: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step_by
	s.value = now
	s.custom_minimum_size.x = 130
	return s


func _tab_player() -> void:
	var v := _tab("Gracz")
	for f: String in ["god", "energy", "ammo", "tools", "cds", "fly"]:
		_check(v, f)
	_head(v, "Obrażenia gracza")
	_choice(v, [0.0, 0.5, 1.0, 5.0, 1000.0], ["0", "×0,5", "×1", "×5", "Zabija od razu"], 1.0, func(x: float) -> void: nums.damage = x)
	_head(v, "Szybkość ruchu")
	_choice(v, [0.5, 1.0, 2.0, 4.0], ["×0,5", "×1", "×2", "×4"], 1.0, func(x: float) -> void: nums.speed = x)
	_head(v, "Klasa")
	_choice(v, Classes.ORDER, Classes.ORDER.map(func(c: String) -> String: return Classes.DB[c].name), _me().cls,
		func(c: String) -> void: set_class(c))
	_head(v, "Umiejętności Q / R / F (kliknij, aby przesunąć na Q)")
	_abil_box = UI.vbox(v, 6)
	_fill_abilities()
	_head(v, "Życie i położenie")
	var f := _flow(v)
	_btn(f, "Ulecz / wskrześ", func() -> void: _me().restore(_me().max_hp))
	_btn(f, "Rana −25", func() -> void: _me().hurt(25.0, _me().global_position))
	_head(v, "Pasek życia (kolor, bicie serca, strata i leczenie)")
	f = _flow(v)
	for share: float in [1.0, 0.6, 0.4, 0.2, 0.08]:
		_btn(f, "Życie %d%%" % roundi(share * 100.0), set_hp.bind(share))
	_btn(f, "Cios −15 (mimo nieśmiertelności)", func() -> void: set_hp(maxf(0.01, (_me().hp - 15.0) / _me().max_hp)))
	_btn(f, "Pokaż / ukryj wiersz drużyny", func() -> void: _game().hud.preview_mate = not _game().hud.preview_mate)
	_head(v, "Broń w rękach (rzadkość jak niżej)")
	f = _flow(v)
	for hs: Array in hand_sets(_me().cls):
		for tier in Items.TIERS:
			_btn(f, hs[0] + " · " + Items.SET_NAMES[tier], arm.bind(hs[1], hs[2], tier))
	_btn(f, "Puste ręce", arm.bind("", "", 0))
	_btn(f, "Zamach w zwolnionym tempie (ręka z ciała)", slow_swing)
	_head(v, "Pancerz: cały komplet (ikona napierśnika przy pasku, w drużynie i nad głową manekina)")
	f = _flow(v)
	for r in Items.TIERS:
		_btn(f, "%d  %s" % [r, Items.SET_NAMES[r]], wear_set.bind(r)).add_theme_color_override("font_color", ArmorBadge.tint(r).lightened(0.2))
	_btn(f, "Zdejmij pancerz", wear_set.bind(-1))
	_btn(f, "Do celownika  [F12]", func() -> void: teleport(aim_point()))
	_btn(f, "Do artefaktu", func() -> void: teleport(_game().structures.heart().position + Vector3(0, 0, 2.5)))


## Mastery nodes whose abilities can be put on a key: the test profile keeps to its own, otherwise all of the class.
func _known(cls: String) -> Array:
	var out := _me().perks if cls == _me().cls else Settings.perks(cls)
	if natural():
		return out
	return out + Mastery.all_nodes(cls).filter(func(id: String) -> bool: return id not in out)


func _fill_abilities() -> void:
	for c in _abil_box.get_children():
		_abil_box.remove_child(c)
		c.queue_free()
	var p := _me()
	var known := Classes.unlocked(p.cls, _known(p.cls))
	# In the order of the mastery tree: the one the first node brings, then each subclass from its first node to its last.
	_abil_row("Z pierwszym punktem", Classes.DB[p.cls].pool.slice(0, 1).filter(func(id: String) -> bool: return id in known))
	if known.is_empty():
		_abil_box.add_child(UI.label("Brak umiejętności: na start gracz nie ma żadnej.", 15, UI.DIM))
	for i in 2:
		_abil_row(Mastery.PATHS[p.cls][i].name, Mastery.path_nodes(p.cls, i).filter(func(id: String) -> bool: return id in known))


func _abil_row(title: String, ids: Array) -> void:
	if ids.is_empty():
		return
	var p := _me()
	_abil_box.add_child(UI.label(title, 15, UI.DIM))
	var f := _flow(_abil_box)
	for id: String in ids:
		var slot := p.abil.find(id)
		var key: String = "[%s]  " % ["Q", "R", "F"][slot] if slot >= 0 else ""
		_btn(f, key + Classes.ABIL[id].name, func() -> void:
			var rest := p.abil.filter(func(a: String) -> bool: return a != id)
			set_class(p.cls, [id] + rest))


func _tab_progress() -> void:
	var v := _tab("Progresja")
	_head(v, "Profil (zmiana zaczyna poligon od nowa)")
	_choice(v, ["all", "test"], ["Wszystko, bez zapisu", "Testowy, normalne zasady"], Settings.profile_mode, set_profile)
	_head(v, "Skok do etapu (wszystkie klasy)")
	var stages := _flow(v)
	for s: String in STAGES:
		_btn(stages, s, func() -> void: go_stage(s))
	if natural():
		_btn(stages, "Wyzeruj profil testowy", reset_profile)
	_head(v, "Poziom maestrii klasy (punkty idą w jej podklasę)")
	var levels := _flow(v)
	for n in range(1, Progress.MASTERY.size() + 1):
		var b := _btn(levels, str(n), func() -> void: set_mastery(n))
		b.toggle_mode = true
		_mastery_btns.append(b)
	_perk_box = UI.vbox(v, 6)
	_head(v, "Popiół dusz")
	_ash = UI.label("", 16)
	v.add_child(_ash)
	var shop := _flow(v)
	_btn(shop, "Popiół +50", func() -> void: add_ash(50))
	_btn(shop, "Otwórz drzewko (zakupy za popiół)", open_tree)
	_head(v, "Drzewko: kliknij, aby odblokować lub zablokować")
	for i in Progress.BRANCHES.size():
		v.add_child(UI.label(Progress.BRANCHES[i], 16, Progress.BRANCH_COLORS[i].lightened(0.25)))
		var f := _flow(v)
		for id: String in Progress.TREE:
			if Progress.TREE[id].branch == i:
				var b := _btn(f, Progress.TREE[id].name, func() -> void: toggle_node(id))
				b.toggle_mode = true
				_node_btns[id] = b
	var row := _flow(v)
	_btn(row, "Odblokuj wszystko", func() -> void: set_tree(Progress.TREE.keys()))
	_btn(row, "Zablokuj wszystko", func() -> void: set_tree([]))
	v.add_child(UI.wrap(UI.label("Twój prawdziwy profil się nie zmienia. Profil testowy zapisuje się osobno i możesz grać na nim także z menu głównego.", 15, UI.DIM), 400))
	_show_progress()


func _show_progress() -> void:
	var level := Settings.mastery_level(_me().cls)
	for i in _mastery_btns.size():
		_mastery_btns[i].set_pressed_no_signal(i + 1 == level)
	for id: String in _node_btns:
		_node_btns[id].set_pressed_no_signal(id in _me().tree)
	_ash.text = "Masz: %d" % int(Settings.profile.currency)
	_fill_perks()
	_fill_abilities()


func _fill_perks() -> void:
	for c in _perk_box.get_children():
		_perk_box.remove_child(c)
		c.queue_free()
	var p := _me()
	_perk_box.add_child(UI.wrap(UI.label("Podklasa wydaje wszystkie punkty w swoją drogę. Pojedyncze węzły możesz dowolnie mieszać, żeby je sprawdzić.", 15, UI.DIM), 400))
	for i in 2:
		var f := _flow(_perk_box)
		_btn(f, "Podklasa: " + Mastery.PATHS[p.cls][i].name, func() -> void: set_path(i))
		for id: String in Mastery.path_nodes(p.cls, i):
			var b := _btn(f, Mastery.info(id).name, func() -> void: toggle_perk(id))
			b.toggle_mode = true
			b.set_pressed_no_signal(id in p.perks)
	var row := _flow(_perk_box)
	_btn(row, "Druga podklasa (jak przed podejściem)", swap_path)
	_btn(row, "Cofnij wybory maestrii", func() -> void:
		Settings.reset_perks(p.cls)
		_apply_perks(Settings.perks(p.cls)))
	_btn(row, "Otwórz ekran maestrii  [K]", func() -> void:
		show_panel(false)
		_game().hud.open_mastery())


## Spends every point of the class on one subclass.
func set_path(i: int) -> void:
	var p := _me()
	Settings.profile.perks[p.cls] = Mastery.path_nodes(p.cls, i).slice(0, Mastery.points(Settings.mastery_level(p.cls)))
	Settings.save_profile()
	_apply_perks(Settings.perks(p.cls))


## The free change from the start screen: each subclass remembers where its points went.
func swap_path() -> void:
	var cls := _me().cls
	Settings.switch_path(cls, 1 if Mastery.chosen(cls, Settings.perks(cls)) == 0 else 0)
	_apply_perks(Settings.perks(cls))


## Any mix of nodes, for this run only.
func toggle_perk(id: String) -> void:
	var now := _me().perks.duplicate()
	if id in now:
		now.erase(id)
	else:
		now.append(id)
	_apply_perks(now)


func _apply_perks(now: Array) -> void:
	var p := _me()
	p.perks = now.duplicate()
	p.abil = Classes.valid_abilities(p.cls, p.abil, p.perks)
	p.act.cds.clear()
	_game().hud.fill_abilities()
	_show_progress()


func set_profile(mode: String) -> void:
	if mode == Settings.profile_mode:
		return
	Net.sandbox_profile = mode
	Net.start_sandbox(Net.match_seed)


func go_stage(stage: String) -> void:
	var s: Array = STAGES[stage]
	var tree: Array = Progress.TREE.keys() if stage == "Wszystko" else s[1]
	Settings.set_stage(s[0], tree, s[2])
	set_tree(tree)
	set_mastery(s[0])


## A brand new account, run history included.
func reset_profile() -> void:
	Settings.profile = Settings.empty_profile()
	go_stage("Nowe konto")


func add_ash(n: int) -> void:
	Settings.profile.currency = int(Settings.profile.currency) + n
	Settings.save_profile()
	_show_progress()


func open_tree() -> void:
	if _tree_screen:
		return
	_tree_screen = TreeScreen.new()
	_root.add_child(_tree_screen)
	_tree_screen.closed.connect(_close_tree)


func _close_tree() -> void:
	if _tree_screen == null:
		return
	_tree_screen.queue_free()
	_tree_screen = null
	set_tree(Settings.profile.tree)


func set_mastery(level: int) -> void:
	var p := _me()
	Settings.profile.mastery[p.cls] = Progress.MASTERY[level - 1]
	set_path(maxi(0, Mastery.chosen(p.cls, Settings.perks(p.cls))))


func toggle_node(id: String) -> void:
	var now := _me().tree.duplicate()
	if id in now:
		now.erase(id)
	else:
		now.append(id)
	set_tree(now)


func set_tree(nodes: Array) -> void:
	_me().tree = nodes.duplicate()
	Settings.profile.tree = nodes.duplicate()
	Settings.save_profile()
	_show_progress()


func _tab_enemies() -> void:
	var v := _tab("Wrogowie")
	_check(v, "freeze")
	var dummy := CheckBox.new()
	dummy.text = "Przywołuj jako manekiny (stoją i nie giną)"
	dummy.focus_mode = Control.FOCUS_NONE
	dummy.toggled.connect(func(x: bool) -> void: _dummy = x)
	v.add_child(dummy)
	_head(v, "Rodzaj")
	var kinds := Bestiary.DB.keys()
	_choice(v, kinds, kinds.map(func(k: String) -> String: return Bestiary.DB[k].name), _kind, func(k: String) -> void: _kind = k)
	_head(v, "Ile")
	_choice(v, [1, 3, 5, 10, 25], ["1", "3", "5", "10", "25"], _count, func(n: int) -> void: _count = n)
	var f := _flow(v)
	_btn(f, "Przy celowniku  [F5]", func() -> void: spawn())
	_btn(f, "Na skraju mapy", spawn_edge)
	_head(v, "Wszystkie")
	f = _flow(v)
	_btn(f, "Usuń  [F11]", clear_enemies)
	_btn(f, "Zabij (z łupem)", func() -> void: _game().raid.kill_all())
	_btn(f, "Ogłusz na 5 s", func() -> void: _each(func(e: Enemy) -> void: e.stun(5.0)))
	_btn(f, "Podpal", func() -> void: _each(func(e: Enemy) -> void: e.burn(8.0, 4.0, 0)))
	_btn(f, "Spowolnij", func() -> void: _each(func(e: Enemy) -> void: e.slow(0.45, 5.0)))
	_btn(f, "Ściągnij na mnie", func() -> void: _each(func(e: Enemy) -> void: e.taunt(_me(), 10.0)))
	v.add_child(UI.wrap(UI.label("Siła potworów zależy od numeru nocy (zakładka Czas).", 15, UI.DIM), 400))


func _each(action: Callable) -> void:
	for e: Enemy in _game().raid.all.values():
		action.call(e)


func _tab_time() -> void:
	var v := _tab("Czas")
	_check(v, "clock")
	_head(v, "Tempo gry")
	_choice(v, [0.1, 0.25, 0.5, 1.0, 2.0, 4.0], ["×0,1", "×0,25", "×0,5", "×1", "×2", "×4"], 1.0, func(x: float) -> void: Engine.time_scale = x)
	var f := _flow(v)
	_btn(f, "Zamroź / wznów grę  [F9]", func() -> void: get_tree().paused = not get_tree().paused)
	_btn(f, "Jeden krok  [F10]", step)
	_head(v, "Noc")
	var row := UI.hbox(v, 10)
	_night = _spin(1, 50, 1, 1)
	_night.prefix = "Noc"
	row.add_child(_night)
	_event = OptionButton.new()
	for ev: String in Game.EVENT_NAMES:
		_event.add_item(Game.EVENT_NAMES[ev] if ev != "" else "Bez wydarzenia")
		_event.set_item_metadata(-1, ev)
	_event.select(0)
	row.add_child(_event)
	f = _flow(v)
	_btn(f, "Zacznij z najazdem", func() -> void: go_night(int(_night.value), _event.get_selected_metadata(), true))
	_btn(f, "Zacznij pustą", func() -> void: go_night(int(_night.value), _event.get_selected_metadata(), false))
	_head(v, "Dzień")
	f = _flow(v)
	_btn(f, "Dzień", func() -> void: go_day())
	_btn(f, "Świt z nagrodą", func() -> void: go_day(true))
	for d: Array in [["Południe", 0.5], ["Zmierzch", 0.1]]:
		_btn(f, d[0], func() -> void:
			if _game().phase == Game.Phase.NIGHT:
				go_day()
			_game().clock = _game().tempo().day * d[1])
	_head(v, "Poligon")
	f = _flow(v)
	_btn(f, "Od nowa, ta sama mapa", func() -> void: Net.start_sandbox(Net.match_seed))
	_btn(f, "Nowa mapa", func() -> void: Net.start_sandbox())


func _tab_items() -> void:
	var v := _tab("Przedmioty")
	var f := _flow(v)
	_btn(f, "+30 wszystkich surowców  [F7]", func() -> void: give_materials(30))
	_btn(f, "Opróżnij plecak", clear_inventory)
	_btn(f, "Komplet klasy", func() -> void: _me().inv.full_kit())
	_head(v, "Zbieranie: drzewa i skały (słaby punkt po pierwszym ciosie)")
	f = _flow(v)
	_btn(f, "Odnów wszystkie surowce", regrow_all)
	_btn(f, "Pokaż słabe punkty", show_weak_points)
	_head(v, "Rozkład surowców: idź do najbliższego miejsca")
	f = _flow(v)
	_btn(f, "Las (gałązki pod drzewami)", func() -> void: go_to_resource("tree"))
	_btn(f, "Skałki (kamyki u podnóża)", func() -> void: go_to_resource("rock"))
	_btn(f, "Żyła żelaza", func() -> void: go_to_resource("iron"))
	_btn(f, "Kryształy na polanach", func() -> void: go_to_resource("crystal"))
	_head(v, "Obrażenia ciosu w słaby punkt")
	_choice(v, [1, 2, 3, 5], ["×1 (wyłączone)", "×2", "×3 (gra)", "×5"], ResNode.weak_dmg, func(x: int) -> void: ResNode.weak_dmg = x)
	for group: Array in [["Surowce (stos)", "mat"], ["Użytkowe (stos)", "use"], ["Pozostałe (stos)", ""], ["Broń (własną od razu zakładasz)", "weapon"], ["Pancerz, po jednej części (od razu zakładasz)", "armor"]]:
		_head(v, group[0])
		f = _flow(v)
		for id: String in Items.DB:
			var d: Dictionary = Items.DB[id]
			# Kinds without a group of their own land in "Pozostałe", so a new item always shows up.
			if d.kind == group[1] or (group[1] == "" and d.kind not in ["mat", "use", "weapon", "armor"]):
				_btn(f, d.name, func() -> void: give(id)).add_theme_color_override("font_color", d.color)


func _tab_build() -> void:
	var v := _tab("Budowa")
	_check(v, "build")
	_check(v, "solid")
	_head(v, "Twierdza (zastępuje wszystko poza artefaktem)")
	var f := _flow(v)
	_btn(f, "Postaw przykładową", sample_fort)
	_btn(f, "Zapisz układ", save_fort)
	_btn(f, "Wczytaj układ", load_fort)
	_btn(f, "Usuń budowle", clear_structures)
	_head(v, "Postaw element przy celowniku (za darmo)")
	f = _flow(v)
	for id: String in Parts.DB:
		if id != "heart":
			_btn(f, Parts.DB[id].name, func() -> void: drop_piece(id))
	_btn(_flow(v), "Podpal smołę", func() -> void: _game().structures.ignite(_me().global_position, 200.0))
	_head(v, "Wytrzymałość wszystkiego")
	f = _flow(v)
	for d: Array in [["100%", 1.0], ["50%", 0.5], ["5%", 0.05]]:
		_btn(f, d[0], func() -> void: set_structures_hp(d[1]))


func _tab_balance() -> void:
	var v := _tab("Balans")
	v.add_child(UI.wrap(UI.label("Zmiany działają od razu i znikają po wyjściu z poligonu. Życie i rozmiar dotyczą nowych potworów i budowli.", 15, UI.DIM), 400))
	var row := UI.hbox(v)
	_bal_table = OptionButton.new()
	for t: String in _tables:
		_bal_table.add_item(t)
	row.add_child(_bal_table)
	_bal_entry = OptionButton.new()
	row.add_child(_bal_entry)
	_bal_grid = GridContainer.new()
	_bal_grid.columns = 4
	_bal_grid.add_theme_constant_override("h_separation", 24)
	v.add_child(_bal_grid)
	_bal_table.item_selected.connect(func(_i: int) -> void: _fill_entries())
	_bal_entry.item_selected.connect(func(_i: int) -> void: _fill_values())
	var f := _flow(v)
	_btn(f, "Przywróć tę tabelę", func() -> void:
		_restore(_bal_table.get_item_text(_bal_table.selected))
		_fill_values())
	_btn(f, "Kopiuj zmiany do schowka", func() -> void:
		DisplayServer.clipboard_set(changes())
		_game().hud.toast("Skopiowano zmiany"))
	_fill_entries()


func _fill_entries() -> void:
	_bal_entry.clear()
	var table: Dictionary = _tables[_bal_table.get_item_text(_bal_table.selected)]
	for k: String in table:
		_bal_entry.add_item(str(table[k].get("name", k)))
		_bal_entry.set_item_metadata(-1, k)
	_bal_entry.select(0)
	_fill_values()


func _fill_values() -> void:
	for c in _bal_grid.get_children():
		_bal_grid.remove_child(c)
		c.queue_free()
	var d: Dictionary = _tables[_bal_table.get_item_text(_bal_table.selected)][_bal_entry.get_selected_metadata()]
	for k: String in d:
		# "cat" is a menu index, not balance.
		if k in ["cat", "rarity"] or not (d[k] is float or d[k] is int):
			continue
		_bal_grid.add_child(UI.label(k, 16))
		var whole := d[k] is int
		var s := _spin(0, 100000, 1.0 if whole else 0.05, d[k])
		s.value_changed.connect(func(x: float) -> void:
			if whole:
				d[k] = int(x)
			else:
				d[k] = x)
		_bal_grid.add_child(s)


func _restore(t: String) -> void:
	for k: String in _originals[t]:
		for f: String in _originals[t][k]:
			var old: Variant = _originals[t][k][f]
			if old is float or old is int:
				_tables[t][k][f] = old


## Edited values as text, ready to be carried over to the data scripts.
func changes() -> String:
	var out := ""
	for t: String in _tables:
		for k: String in _tables[t]:
			for f: String in _tables[t][k]:
				var old: Variant = _originals[t][k].get(f)
				if (old is float or old is int) and old != _tables[t][k][f]:
					out += "%s / %s / %s: %s -> %s\n" % [t, k, f, old, _tables[t][k][f]]
	return out


func _tab_view() -> void:
	var v := _tab("Podgląd")
	for f: String in ["stats", "paths", "nav", "shapes", "nohud"]:
		_check(v, f)
	_head(v, "Renderowanie")
	_choice(v, [Viewport.DEBUG_DRAW_DISABLED, Viewport.DEBUG_DRAW_UNSHADED, Viewport.DEBUG_DRAW_LIGHTING, Viewport.DEBUG_DRAW_OVERDRAW],
		["Normalne", "Bez światła", "Samo światło", "Overdraw"], Viewport.DEBUG_DRAW_DISABLED,
		func(x: int) -> void: get_viewport().debug_draw = x as Viewport.DebugDraw)
	_head(v, "Model klasy (jak widzą cię inni gracze)")
	var f := _flow(v)
	_btn(f, "Postaw manekina", spawn_mannequin)
	_btn(f, "Schowaj / wyjmij broń", func() -> void:
		if mannequin:
			mannequin.set_armed(not mannequin._armed))
	_btn(f, "Obróć o 90°", turn_mannequin.bind(90.0))
	_btn(f, "Sprawdź symetrię", func() -> void:
		if not is_instance_valid(mannequin):
			spawn_mannequin()
		_game().hud.toast("Symetria (bez rąk): %d%% punktów ma odbicie po drugiej stronie, z rękami %d%%" % [
			roundi(body_symmetry(mannequin) * 100.0), roundi(body_symmetry(mannequin, true) * 100.0)]))
	_btn(f, "Sprawdź spodnie pod szatą", func() -> void:
		if not is_instance_valid(mannequin):
			spawn_mannequin()
		var walk := 0
		for at: float in [0.0, 0.25, 0.5, 0.75]:
			walk = maxi(walk, ModelChecks.skirt_clip(mannequin, "idle", at) + ModelChecks.skirt_clip(mannequin, "walk", at))
		var w: Array = ModelChecks.worst_skirt_clip(mannequin)
		spawn_mannequin()
		_game().hud.toast("Punkty spodni przebijające szatę: stanie i chód %d, najgorzej %d (%s)" % [walk, w[0], w[1]]))
	_btn(f, "Sprawdź naramienniki", func() -> void:
		if not is_instance_valid(mannequin):
			spawn_mannequin()
		var parts := []
		for c: Array in [["idle", "stoi"], ["ready", "gotowość"], ["attack", "cios"], ["block", "blok"]]:
			var fit := ModelChecks.pauldron_fit(mannequin, c[0], 0.5)
			parts.append("%s %.1f cm, dookoła %d/12" % [c[1], fit.x * 100.0, ModelChecks.pauldron_wrap(mannequin, c[0], 0.5)])
		spawn_mannequin()
		_game().hud.toast("Środek naramienników od barku: " + ", ".join(parts)))
	_btn(f, "Sprawdź broń w ciele", func() -> void:
		if not is_instance_valid(mannequin):
			spawn_mannequin()
		var parts := []
		for c: Array in [["idle", 0.25, "stoi"], ["walk", 0.25, "chód"], ["run", 0.0, "bieg"], ["attack", 0.5, "cios"], ["block", 0.5, "blok"], ["show", 0.3, "pokaz"]]:
			var r := ModelChecks.prop_clip(mannequin, c[0], c[1])
			var g := mannequin.guard
			parts.append("%s %d (nadgarstek %d°, ręka %d cm)" % [c[2], r[0], roundi(rad_to_deg(maxf(g.turned.R, g.turned.L))),
				roundi(maxf(g.shifted.R, g.shifted.L) * 100.0)])
		spawn_mannequin()
		_game().hud.toast("Broń w ciele (cm, po obrocie nadgarstka): " + ", ".join(parts)))
	_btn(f, "Sprawdź ręce w tułowiu", func() -> void:
		if not is_instance_valid(mannequin):
			spawn_mannequin()
		var parts := []
		for c: Array in [["idle", "stoi"], ["ready", "gotowość"], ["walk", "chód"], ["attack", "cios"], ["block", "blok"], ["show", "pokaz"]]:
			var worst := 0
			for k in 10:
				worst = maxi(worst, ModelChecks.arm_clip(mannequin, c[0], k / 10.0)[0])
			parts.append("%s %d" % [c[1], worst])
		spawn_mannequin()
		_game().hud.toast("Ręce w tułowiu (cm, najgorsza chwila ruchu): " + ", ".join(parts)))
	_btn(f, "Sprawdź chwyt dłoni", func() -> void:
		if not is_instance_valid(mannequin):
			spawn_mannequin()
		var parts := []
		for side: String in ["R", "L"]:
			var h: Dictionary = hand_report(mannequin, side)
			parts.append("%s: %s, palce zgięte %d°, uchwyt %.1f cm od dłoni" % ["prawa" if side == "R" else "lewa",
				h.prop if h.prop != "" else "pusta", roundi(h.curl), h.gap * 100.0])
		_game().hud.toast("  ·  ".join(parts)))
	_btn(f, "Sprawdź rozciąganie przy biodrach", func() -> void:
		spawn_mannequin()
		var worst := 0.0
		var back := 0.0
		for c: Array in [["idle", 0.3], ["walk", 0.25], ["attack", 0.5], ["block", 0.5]]:
			worst = maxf(worst, hip_stretch(mannequin, c[0], c[1]))
			back = maxf(back, hip_stretch(mannequin, c[0], c[1], true))
		spawn_mannequin()
		_game().hud.toast("Krawędzie przy biodrach rozciągnięte lub zgniecione (najgorsza poza): %.1f%%, na tylnej poli %.1f%%" % [worst * 100.0, back * 100.0]))
	_btn(f, "Usuń manekina", clear_mannequin)
	_btn(f, "Wszystkie klasy obok siebie", spawn_lineup)
	var hands := _flow(v)
	for t: Array in [["weapon", "W dłoni: broń"], ["axe", "Siekiera"], ["pick", "Kilof"], ["hammer", "Młotek"]]:
		_btn(hands, t[1], mannequin_hold.bind(t[0]))
	var skins := _flow(v)
	for sk: Dictionary in Skins.list(_me().cls):
		_btn(skins, "Skórka: " + sk.name, set_skin.bind(sk.id))
	var weapons := _flow(v)
	for hs: Array in hand_sets(_me().cls):
		_btn(weapons, "Manekin: " + hs[0], mannequin_hands.bind(hs[1], hs[2]))
	var anims := _flow(v)
	for st: Array in [["idle", "Stoi"], ["ready", "Gotowość (ekran startu)"], ["walk", "Idzie"], ["run", "Biegnie"], ["block", "Blok"], ["attack", "Cios"],
			["down", "Powalony"], ["show", "Pokaz (ekran startu)"]]:
		_btn(anims, st[1], mannequin_play.bind(st[0]))


func _tab_console() -> void:
	var v := _tab("Konsola")
	v.add_child(UI.wrap(UI.label("Wyrażenie GDScript. Dostępne: g (Game), p (gracz), raid, build (budowle), tools.\nNp.  p.inv.give(\"iron\", 5)     raid.spawn(\"brute\")     build.all.size()", 15, UI.DIM), 400))
	var line := LineEdit.new()
	v.add_child(line)
	var out := UI.wrap(UI.label("", 15), 400)
	v.add_child(out)
	line.text_submitted.connect(func(text: String) -> void:
		_history.append(text)
		_history_i = _history.size()
		out.text = ("> %s\n%s\n\n%s" % [text, run(text), out.text]).left(3000)
		line.clear()
		line.edit.call_deferred())
	line.gui_input.connect(func(e: InputEvent) -> void:
		var by := int(e.is_action_pressed("ui_down")) - int(e.is_action_pressed("ui_up"))
		if by != 0 and not _history.is_empty():
			_history_i = clampi(_history_i + by, 0, _history.size() - 1)
			line.text = _history[_history_i]
			line.caret_column = line.text.length()
			line.accept_event())


## Your class as the other players see it, a few steps in front of you.
func spawn_mannequin() -> void:
	clear_mannequin()
	var p := _me()
	mannequin = ClassBody.make(p.cls)
	mannequin.name = "Mannequin"
	_game().add_child(mannequin)
	var ahead := -p.global_basis.z * Vector3(1, 0, 1)
	mannequin.global_position = p.global_position + ahead.normalized() * 3.0
	mannequin.look_at(Vector3(p.global_position.x, mannequin.global_position.y, p.global_position.z))
	mannequin.set_armed(true)
	mannequin.add_child(Nameplate.make("Manekin", p.info().color))
	_mannequin_state = "idle"


## Every class model in a row in front of you, each with its first weapon, to compare them (cleared with the mannequin).
func spawn_lineup() -> void:
	clear_mannequin()
	var p := _me()
	var ahead := (-p.global_basis.z * Vector3(1, 0, 1)).normalized()
	var right := ahead.cross(Vector3.UP)
	for i in Classes.ORDER.size():
		var c: String = Classes.ORDER[i]
		var b := ClassBody.make(c)
		b.name = "Lineup_" + c
		b.add_to_group("lineup")
		_game().add_child(b)
		b.global_position = p.global_position + ahead * 4.0 + right * (i - (Classes.ORDER.size() - 1) / 2.0) * 1.6
		b.look_at(Vector3(p.global_position.x, b.global_position.y, p.global_position.z))
		b.set_armed(true)
		b.add_child(Nameplate.make(Classes.DB[c].name, Classes.DB[c].color))


## What the mannequin holds: weapon lines for both hands.
func mannequin_hands(main_line: String, off_line: String) -> void:
	if not is_instance_valid(mannequin):
		spawn_mannequin()
	mannequin.set_hands(main_line, off_line)
	mannequin.hold("weapon")


func clear_mannequin() -> void:
	if is_instance_valid(mannequin):
		mannequin.queue_free()
	mannequin = null
	for b in get_tree().get_nodes_in_group("lineup"):
		b.remove_from_group("lineup")
		b.queue_free()


## Turns the mannequin in place, to look at its sides and back.
func turn_mannequin(degrees: float) -> void:
	if not is_instance_valid(mannequin):
		spawn_mannequin()
	mannequin.rotate_y(deg_to_rad(degrees))


## How much of the body (without what it holds) has a mirror twin across its middle, 0..1, in the model's rest pose: a
## plate on one calf only or a different boot shows as cells without a twin. Mesh points go into 1 cm cells; a cell
## counts when its mirrored cell or a neighbour of it is also filled. The arms (slots arm_*, forearm_*, hand_*) are left
## out unless asked for: they follow the rig's own joints, and the rig's right hand is 2 cm off the left one's mirror.
static func body_symmetry(body: ClassBody, arms := false) -> float:
	var pts := _body_points(body, arms)
	if pts.is_empty():
		return 0.0
	var lo := pts[0]
	var hi := pts[0]
	for q in pts:
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo.x + hi.x) / 2.0
	var cell := (hi - lo).length() / 250.0
	var cells := {}
	for q in pts:
		cells[Vector3i(((q - Vector3(mid, 0, 0)) / cell).round())] = true
	var twins := 0
	for c: Vector3i in cells:
		var m := Vector3i(-c.x, c.y, c.z)
		var found := false
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					if cells.has(m + Vector3i(dx, dy, dz)):
						found = true
		if found:
			twins += 1
	return float(twins) / cells.size()


## How much the cloth and plates around the hips stretch in a pose: the body is skinned on the CPU at that frame of
## the clip and every edge between 20% and 45% of the height is compared with its rest length. Returns the share of
## those edges stretched past 1.6 times or squashed under 0.4 times; a panel that buckles or tears shows up here.
## back_only: only the edges behind the legs (the back of the tabard), whose stretch is never a joint bending.
static func hip_stretch(body: ClassBody, clip: String, at: float, back_only := false) -> float:
	if body.anim == null or not body.anim.has_animation(clip):
		return -1.0
	body.anim.play(clip)
	body.anim.seek(body.anim.current_animation_length * at, true)
	body.anim.pause()
	var bad := 0
	var total := 0
	for mi: MeshInstance3D in Skins.parts(body.model):
		if mi.skin == null:
			continue
		var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if skel == null:
			continue
		var mats: Array[Transform3D] = []
		for b in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(b)
			if bone < 0:
				bone = skel.find_bone(mi.skin.get_bind_name(b))
			mats.append(skel.get_bone_global_pose(bone) * mi.skin.get_bind_pose(b))
		var lo := 1e9
		var hi := -1e9
		for i in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				lo = minf(lo, v.y)
				hi = maxf(hi, v.y)
		for i in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if bones.is_empty() or idx.is_empty():
				continue
			var per := bones.size() / verts.size()
			var posed := PackedVector3Array()
			posed.resize(verts.size())
			for k in verts.size():
				var p := Vector3.ZERO
				for j in per:
					var w := weights[k * per + j]
					if w > 0.0:
						p += (mats[bones[k * per + j]] * verts[k]) * w
				posed[k] = p
			for t in range(0, idx.size(), 3):
				for e in 3:
					var a := idx[t + e]
					var b := idx[t + (e + 1) % 3]
					var hgt := (verts[a].y - lo) / (hi - lo)
					if hgt < 0.2 or hgt > 0.45 or (back_only and (verts[a].z > -0.1 or verts[b].z > -0.1)):
						continue
					var rest := verts[a].distance_to(verts[b])
					if rest < 1e-5:
						continue
					var r := posed[a].distance_to(posed[b]) / rest
					total += 1
					if r > 1.6 or r < 0.4:
						bad += 1
	return float(bad) / maxf(1.0, total)


## Slots that are on one side by design (the archer's quiver over the right shoulder), left out of the symmetry check.
const ONE_SIDED: Array[String] = ["quiver"]


## Points on the surface of the model's own slots at rest (no props), at most 8 mm apart: the corners of every triangle
## and points across it, so a smooth model with big triangles is measured by its shape, not by where its vertices fall.
static func _body_points(body: ClassBody, arms := true) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for mi: MeshInstance3D in Skins.parts(body.model):
		var slot := Skins.slot_of(mi)
		if not arms and (slot.begins_with("arm_") or slot.begins_with("forearm_") or slot.begins_with("hand_")):
			continue
		if slot in ONE_SIDED:
			continue
		for i in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				pts.append_array(verts)
				continue
			for t in range(0, idx.size() - 2, 3):
				var a := verts[idx[t]]
				var b := verts[idx[t + 1]]
				var c := verts[idx[t + 2]]
				var n := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.008))
				for u in n + 1:
					for v in n + 1 - u:
						pts.append(a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n))
	return pts


## One hand of a class model: what it holds, how far its fingers are bent (degrees at the middle finger's first
## joint; a relaxed hand about 20, round a handle 50-75) and how far the handle's centre is from the hand bone (m).
static func hand_report(body: ClassBody, side: String) -> Dictionary:
	var g: Node3D = body._grip if side == "R" else body._left_grip
	var prop := body.in_hands()[0 if side == "R" else 1]
	var out := {"prop": prop, "curl": 0.0, "gap": 0.0}
	if body.hands:
		out.curl = rad_to_deg(body.hands.curl(side))
	if g and g.get_parent() and g.get_parent().get_parent() is BoneAttachment3D:
		out.gap = g.global_position.distance_to((g.get_parent().get_parent() as Node3D).global_position)
	return out


## Your skin: on the mannequin and on your own first-person hands.
func set_skin(id: String) -> void:
	if not is_instance_valid(mannequin):
		spawn_mannequin()
	mannequin.apply_skin(id)
	_me().view.set_skin(id)


## state: idle, walk, run, block, down (kept until changed), attack, show (once).
## Health of the local player set directly (works with immortality on), to see the bar at any share.
func set_hp(share: float) -> void:
	var p := _me()
	p.restore(p.max_hp * clampf(share, 0.0, 1.0))


## What the mannequin's weapon hand holds: weapon, axe, pick or hammer.
func mannequin_hold(t: String) -> void:
	if not is_instance_valid(mannequin):
		spawn_mannequin()
	mannequin.hold(t)


func mannequin_play(state: String) -> void:
	if not is_instance_valid(mannequin):
		spawn_mannequin()
	match state:
		"attack":
			mannequin.attack()
		"show":
			mannequin.show_off()
		_:
			_mannequin_state = state


func _drive_mannequin() -> void:
	if not is_instance_valid(mannequin):
		return
	var st := _mannequin_state
	var plate := mannequin.get_node_or_null("Nameplate") as Nameplate
	if plate:
		plate.set_armor(_me().inv.badge_rarity())  # Wears your armour icon, as a team mate would see it.
	mannequin.stance = "ready" if st == "ready" else "idle"
	mannequin.play_state(st in ["walk", "run"], st == "block", st == "down", 4.5 if st == "run" else 1.2)


func run(text: String) -> String:
	var ex := Expression.new()
	if ex.parse(text, ["g", "p", "raid", "build", "tools"]) != OK:
		return "Błąd: " + ex.get_error_text()
	var g := _game()
	var result: Variant = ex.execute([g, _me(), g.raid, g.structures, self], g, false)
	return "Błąd: " + ex.get_error_text() if ex.has_execute_failed() else str(result)


# --- Every frame ----------------------------------------------------------------------

func _process(delta: float) -> void:
	var p := _me()
	if p == null:
		return
	if _game().phase == Game.Phase.OVER and open:
		show_panel(false)
	_drive_mannequin()
	if on("energy"):
		p.stamina = 100.0
		p.mana = p.max_mana
	if on("cds"):
		p.act.cds.clear()
		for s: Structure in _game().structures.all.values():
			s.ready_at = 0.0
	_info.visible = not on("nohud")
	_info.text = _info_text(p)
	_draw_debug(p)
	_shape_t -= delta
	if on("shapes") and _shape_t <= 0.0:
		_shape_t = 0.5
		_show_shapes()


func _info_text(p: Player) -> String:
	var g := _game()
	var out := "POLIGON   F1 narzędzia"
	if get_tree().paused:
		out += "   ·   ZAMROŻONE (F9 wznów, F10 krok)"
	if Engine.time_scale != 1.0:
		out += "   ·   tempo ×%s" % Engine.time_scale
	var names := {"god": "nieśmiertelność", "fly": "lot", "freeze": "potwory zamrożone", "clock": "zegar stoi", "build": "darmowa budowa", "solid": "niezniszczalne"}
	var active := PackedStringArray()
	for f: String in names:
		if on(f):
			active.append(names[f])
	out += "\n" + ", ".join(active)
	if not on("stats"):
		return out
	var now := Time.get_ticks_msec()
	_hits = _hits.filter(func(h: Array) -> bool: return now - h[0] < 5000)
	var sum := 0.0
	for h: Array in _hits:
		sum += h[1]
	out += "\n\n%d FPS   ·   CPU %.1f ms   ·   fizyka %.1f ms" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]
	out += "\nrysowania %d   ·   trójkąty %d   ·   węzły %d   ·   RAM %d MB" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0]
	out += "\npozycja %.1f  %.1f  %.1f   ·   prędkość %.1f m/s" % [p.position.x, p.position.y, p.position.z, p.velocity.length()]
	out += "\npotwory %d (w kolejce %d)   ·   budowle %d   ·   mapa %d" % [g.raid.all.size(), g.raid._queue.size(), g.structures.all.size(), Net.match_seed]
	out += "\nDPS z 5 s: %.1f   (suma %.0f, trafień %d)" % [sum / 5.0, sum, _hits.size()]
	var hit := p.aim_ray(60.0, Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_ENEMY | Tuning.L_RES)
	if hit and hit.collider is Enemy:
		var e: Enemy = hit.collider
		out += "\n\n%s #%d   ·   życie %.0f / %.0f   ·   siła ×%.2f" % [e.def().name, e.eid, e.hp, e.max_hp, e.power]
		out += "\ncel: %s   ·   przeszkoda: %s   ·   ścieżka: %d" % [_label_of(e._target), _label_of(e._blocker), e._path.size()]
		out += "\natak za %.1f s   ·   ogłuszenie %.1f   ·   spowolnienie %.1f   ·   ogień %.1f" % [maxf(0, e._cd), maxf(0, e._stun_t), maxf(0, e._slow_t), maxf(0, e._burn_t)]
	elif hit and hit.collider is Structure:
		var s: Structure = hit.collider
		out += "\n\n%s #%d   ·   %.0f / %d   ·   podparcie %d%%   ·   sąsiedzi %d" % [s.def().name, s.sid, s.hp, s.def().hp, roundi(s.support * 100), s.links.size()]
		if s.wait() > 0:
			out += "\ngotowe za %d s" % s.wait()
		if s.fire_t > 0.0:
			out += "\npłonie jeszcze %.1f s" % s.fire_t
	elif hit and hit.collider is ResNode:
		var n: ResNode = hit.collider
		out += "\n\n%s #%d   ·   wytrzymałość %d / %d   ·   łup %d × %s" % [ResNode.KINDS[n.kind].name, n.rid, n.hp, n.hits(), ResNode.KINDS[n.kind].n, Items.DB[ResNode.KINDS[n.kind].item].name]
		out += "\nsłaby punkt: %s   ·   cios w niego ×%d" % [("celujesz w niego" if n.on_weak(hit.position) else "widoczny") if n.weak.is_finite() else "po pierwszym ciosie", ResNode.weak_dmg]
	return out


## Brings back every felled tree, rock and pickup on the map, at full strength.
func regrow_all() -> void:
	var w := _game().world
	for n in w.nodes:
		if not n.alive:
			n.regrow_night = -1
			w._regrow.rpc(n.rid)
		elif n.hp < n.hits():
			n.hp = n.hits()
			w._hit_fx.rpc(n.rid, n.hp, Vector2.INF, false)


## Jumps next to the closest living resource of a kind, a few steps out, facing it.
func go_to_resource(kind: String) -> ResNode:
	var best: ResNode = null
	for n in _game().world.nodes:
		if n.kind == kind and n.alive and (best == null
				or n.global_position.distance_squared_to(_me().global_position) < best.global_position.distance_squared_to(_me().global_position)):
			best = n
	if best != null:
		var away := (_me().global_position - best.global_position) * Vector3(1, 0, 1)
		var spot := best.global_position + (away.normalized() if away.length() > 0.1 else Vector3.BACK) * 3.5
		teleport(spot)
		_me().yaw = atan2(-(best.global_position.x - spot.x), -(best.global_position.z - spot.z))
	return best


## Puts a weak point on every tree and rock within 30 m, facing you, without striking them.
func show_weak_points() -> void:
	var w := _game().world
	for n in w.nodes:
		if n.alive and n.is_big() and n.global_position.distance_to(_me().global_position) < 30.0:
			w._hit_fx.rpc(n.rid, n.hp, n.roll_weak(_me().global_position, w._rng), false)


func _label_of(n: Variant) -> String:
	if not is_instance_valid(n):
		return "brak"
	if n is Structure:
		return n.def().name
	return n.nick if n is Player else str(n.name)


func _draw_debug(p: Player) -> void:
	var im: ImmediateMesh = _draw.mesh
	im.clear_surfaces()
	var pts := []  # Plain arrays: packed ones are copied into lambdas.
	var cols := []
	var seg := func(a: Vector3, b: Vector3, c: Color) -> void:
		pts.append(a)
		pts.append(b)
		cols.append(c)
		cols.append(c)
	if on("paths"):
		for e: Enemy in _game().raid.all.values():
			var from := e.global_position + Vector3(0, 0.3, 0)
			for q in e._path:
				seg.call(from, q + Vector3(0, 0.3, 0), Color.YELLOW)
				from = q + Vector3(0, 0.3, 0)
			var goal: Variant = e._blocker if is_instance_valid(e._blocker) else e._target
			if is_instance_valid(goal):
				seg.call(e.center(), goal.global_position + Vector3(0, 1, 0), Color.RED)
	if on("nav"):
		var nav := _game().world.nav
		var c := _game().world.cell(p.global_position)
		for x in range(c.x - 20, c.x + 21):
			for z in range(c.y - 20, c.y + 21):
				var q := Vector2i(x, z)
				if not nav.is_in_boundsv(q):
					continue
				var solid := nav.is_point_solid(q)
				if solid or nav.get_point_weight_scale(q) > 1.0:
					var col := Color.RED if solid else Color.ORANGE
					seg.call(Vector3(x + 0.1, 0.1, z + 0.1), Vector3(x + 0.9, 0.1, z + 0.9), col)
					seg.call(Vector3(x + 0.9, 0.1, z + 0.1), Vector3(x + 0.1, 0.1, z + 0.9), col)
	if pts.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in pts.size():
		im.surface_set_color(cols[i])
		im.surface_add_vertex(pts[i])
	im.surface_end()


## Outlines every collision shape that has none yet.
func _show_shapes() -> void:
	for c: CollisionShape3D in _game().find_children("*", "CollisionShape3D", true, false):
		if c.shape and not c.has_node("DevShape") and not c.get_parent() is Player:
			var mi := MeshInstance3D.new()
			mi.name = "DevShape"
			# The debug mesh also has filled faces; only its lines are wanted.
			var full := c.shape.get_debug_mesh()
			var lines := ArrayMesh.new()
			for i in full.get_surface_count():
				if full.surface_get_primitive_type(i) == Mesh.PRIMITIVE_LINES:
					lines.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, full.surface_get_arrays(i))
			mi.mesh = lines
			mi.material_override = _line_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_to_group("dev_shapes")
			c.add_child(mi)
