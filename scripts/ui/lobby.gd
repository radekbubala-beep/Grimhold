extends Control
## Start of a run, read from left to right: class, its model on a stage, subclass and abilities, party and start.
## Everything is filled from Classes and Mastery, so a new class appears here by itself.

const KEYS: Array[String] = ["Q", "R", "F"]

var _cls := "warrior"
var _picks := {}  ## class -> chosen abilities (kept while browsing)
var _ways := {}  ## class -> subclass whose nodes are shown (also before one is chosen)
var _held := ""  ## Ability waiting to change places with the next one clicked.
var _ready_flag := false
var _grid: ClassGrid
var _stage: ShowStage
var _party: VBoxContainer
var _class_icon: IconRect
var _class_name: Label
var _class_note: Label
var _stats: GridContainer
var _path_hint: Label
var _paths: HBoxContainer
var _nodes: HBoxContainer
var _points: Label
var _reset: Button
var _slots: HBoxContainer
var _info_title: Label
var _info_text: Label
var _tempo: OptionButton
var _start: Button


func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 40)
	add_child(m)
	var cols := UI.hbox(m, 24)
	_build_left(UI.vbox(cols, 16))
	_build_stage(UI.vbox(cols, 8))
	var main := UI.vbox(cols, 16)
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	_build_main(main)
	_build_side(UI.vbox(cols, 14))

	for c in Classes.ORDER:
		_picks[c] = Classes.default_abilities(c, Settings.perks(c))
		_ways[c] = maxi(0, Mastery.chosen(c, Settings.perks(c)))
	Net.roster_changed.connect(_refresh)
	var mine := Net.me()
	_cls = mine.cls
	_picks[_cls] = Classes.valid_abilities(_cls, mine.abil, Settings.perks(_cls))
	_select(_cls)


func _build_left(v: VBoxContainer) -> void:
	v.add_child(UI.label("Wybierz klasę", 34, UI.BONE, true))
	_grid = ClassGrid.make(2, Vector2(124, 124), 6)
	_grid.picked.connect(_select)
	v.add_child(_grid)


## The class model on its stage, its name and the meters to compare classes.
func _build_stage(v: VBoxContainer) -> void:
	v.custom_minimum_size.x = 420
	_stage = ShowStage.new()
	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_stage)
	var head := UI.hbox(v, 14)
	_class_icon = IconRect.make("", 44, UI.BONE)
	_class_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(_class_icon)
	_class_name = UI.label("", 40, UI.BONE, true)
	head.add_child(_class_name)
	_class_note = UI.label("", 17, UI.DIM)
	v.add_child(_class_note)
	_stats = GridContainer.new()
	_stats.columns = 4
	_stats.add_theme_constant_override("h_separation", 12)
	_stats.add_theme_constant_override("v_separation", 6)
	v.add_child(_stats)


func _build_main(v: VBoxContainer) -> void:
	var title := UI.hbox(v, 16)
	title.add_child(UI.label("Podklasa", 24, UI.BONE, true))
	_path_hint = UI.label("", 16, UI.DIM)
	_path_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_path_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_child(_path_hint)
	_points = UI.label("", 16)
	_points.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_child(_points)
	_reset = UI.button("Rozdaj od nowa", func() -> void:
		Settings.reset_perks(_cls)
		_perks_changed(), 200)
	_reset.custom_minimum_size.y = 40
	_hint(_reset, "Rozdaj od nowa", "Za darmo zwraca punkty tej klasy, żeby wydać je inaczej.")
	title.add_child(_reset)
	_paths = UI.hbox(v, 16)
	_nodes = UI.hbox(v, 12)

	v.add_child(_gap(4))
	v.add_child(UI.label("Umiejętności", 24, UI.BONE, true))
	_slots = UI.hbox(v, 16)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 136
	v.add_child(panel)
	var about := UI.vbox(panel, 4)
	_info_title = UI.label("", 20, UI.BONE)
	about.add_child(_info_title)
	_info_text = UI.wrap(UI.label("", 17, UI.DIM), 400)
	about.add_child(_info_text)


## Party on top (up to four players), the session settings and the start below.
func _build_side(v: VBoxContainer) -> void:
	v.custom_minimum_size.x = 340
	v.add_child(UI.label("Drużyna", 28, UI.BONE, true))
	_party = UI.vbox(v, 10)
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(spacer)
	v.add_child(UI.label("Długość doby", 17, UI.DIM))
	_tempo = OptionButton.new()
	for t: Dictionary in Tuning.TEMPOS:
		_tempo.add_item(t.name)
	_tempo.custom_minimum_size.y = 48
	_tempo.item_selected.connect(func(i: int) -> void: Net.set_tempo(i))
	v.add_child(_tempo)
	_start = UI.button("", _on_start)
	_start.custom_minimum_size.y = 72
	_start.add_theme_font_size_override("font_size", 26)
	for st: Array in [["normal", 0.55], ["hover", 0.4], ["pressed", 0.3]]:
		_start.add_theme_stylebox_override(st[0], UI.box(UI.EMBER.darkened(st[1]), UI.EMBER, 2))
	v.add_child(_start)
	v.add_child(UI.button("Wróć do menu", Net.leave_to_menu))


func _gap(y: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = y
	return c


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


## Button with a row or column of things inside that let the mouse through.
func _tile(parent: Container, id: String, height: float, inside: BoxContainer, action: Callable) -> Button:
	var b := UI.button("", action)
	b.name = id
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = height
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(inside)
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
	parent.add_child(b)
	return b


# --- Explanation of what is under the mouse ------------------------------------------

func _hint(b: Control, title: String, text: String) -> void:
	for s: Signal in [b.mouse_entered, b.focus_entered]:
		s.connect(_show_info.bind(title, text))
	for s: Signal in [b.mouse_exited, b.focus_exited]:
		s.connect(_show_class_info)


func _show_info(title: String, text: String) -> void:
	_info_title.text = title
	_info_text.text = text


func _show_class_info() -> void:
	var d: Dictionary = Classes.DB[_cls]
	_show_info(d.tag, "Lewy przycisk myszy: %s.   Prawy: %s.\nNajedź na podklasę, cechę albo umiejętność, żeby zobaczyć opis." % [d.primary, d.secondary])


func _describe(id: String) -> String:
	var d := Mastery.info(id)
	return d.desc + ("\n%d s   ·   %s" % [d.cd, UI.cost_of(d)] if Classes.ABIL.has(id) else "")


# --- Class ---------------------------------------------------------------------------

func _select(c: String) -> void:
	_cls = c
	_held = ""
	_picks[c] = Classes.valid_abilities(c, _picks[c], Settings.perks(c))
	_show_class()
	_push()


func _show_class() -> void:
	var d: Dictionary = Classes.DB[_cls]
	_grid.refresh(_cls)
	_class_icon.icon = d.icon
	_class_icon.tint = Color(d.color).lightened(0.25)
	_class_name.text = d.name
	_class_note.text = "%s   ·   %s" % [Progress.mastery_text(Settings.mastery(_cls)), d.level]
	_stage.show_class(_cls)
	_fill_stats(d)
	_fill_paths()
	_fill_nodes()
	_fill_slots()
	_show_class_info()


## Points moved: the known abilities may be different now.
func _perks_changed() -> void:
	_held = ""
	_picks[_cls] = Classes.valid_abilities(_cls, _picks[_cls], Settings.perks(_cls))
	_show_class()
	_push()


## Four meters for comparing classes; speed comes from the movement numbers, so a new class only needs its data.
func _fill_stats(d: Dictionary) -> void:
	_clear(_stats)
	var bars: Dictionary = d.bars
	var speed: float = d.speed
	var rows := [
		["heart", "Życie", bars["Życie"], "%d" % d.hp],
		["sword", "Obrażenia", bars["Obrażenia"], _grade(bars["Obrażenia"], ["niskie", "średnie", "wysokie", "bardzo wysokie"])],
		["target", "Zasięg", bars["Zasięg"], _grade(bars["Zasięg"], ["bliski", "średni", "daleki", "bardzo daleki"])],
		["dash", "Szybkość", clampf((speed - 4.0) / 1.2, 0.1, 1.0), ("%.1f m/s" % speed).replace(".", ",")],
	]
	var color: Color = d.color
	for r: Array in rows:
		_stats.add_child(IconRect.make(r[0], 22, color.lightened(0.3)))
		var name_l := UI.label(r[1], 16, UI.DIM)
		name_l.custom_minimum_size.x = 92
		_stats.add_child(name_l)
		var meter := Meter.new()
		meter.value = r[2]
		meter.color = color
		_stats.add_child(meter)
		var val := UI.label(r[3], 16)
		val.custom_minimum_size.x = 120
		_stats.add_child(val)


func _grade(x: float, words: Array) -> String:
	return words[(0 if x < 0.35 else 1 if x < 0.65 else 2 if x < 0.9 else 3)]


# --- Subclass ------------------------------------------------------------------------

func _fill_paths() -> void:
	_clear(_paths)
	var chosen := Mastery.chosen(_cls, Settings.perks(_cls))
	var level := Settings.mastery_level(_cls)
	_path_hint.text = ""
	if level < 2:
		_path_hint.text = "Podklasę wybierzesz na maestrii 2"
	elif chosen < 0:
		_path_hint.text = "Kliknij podklasę, żeby nią pójść"
	for i: int in Mastery.PATHS[_cls].size():
		var p: Dictionary = Mastery.PATHS[_cls][i]
		var color: Color = p.color
		var on := i == chosen
		var look: bool = chosen < 0 and i == _ways[_cls]  # Only shown, not chosen.
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		h.add_child(IconRect.make(p.icon, 60, color.lightened(0.25) if on else UI.DIM))
		var t := UI.vbox(h, 0)
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.alignment = BoxContainer.ALIGNMENT_CENTER
		t.add_child(UI.label(p.name, 26, UI.BONE if on or look else UI.DIM, true))
		t.add_child(UI.label(p.role, 17, color.lightened(0.3) if on else UI.DIM))
		var b := _tile(_paths, "Path_" + p.id, 124, h, _pick_path.bind(i))
		UI.paint(b, color.darkened(0.72) if on else UI.RAISED, color if on else (UI.DIM if look else UI.LINE), 2 if on else 1)
		var how := "Zmiana podklasy przed podejściem jest darmowa." if level >= 2 else "Pierwszy punkt maestrii dostaniesz na poziomie 2. Do tego czasu możesz tylko obejrzeć obie drogi."
		_hint(b, "%s   ·   %s" % [p.name, p.role], p.desc + "\n" + how)


func _pick_path(i: int) -> void:
	_ways[_cls] = i
	if Mastery.points(Settings.mastery_level(_cls)) > 0:
		Settings.switch_path(_cls, i)
	_perks_changed()


func _fill_nodes() -> void:
	_clear(_nodes)
	var owned := Settings.perks(_cls)
	var left := Settings.mastery_points(_cls)
	var path: Dictionary = Mastery.PATHS[_cls][_ways[_cls]]
	var color: Color = path.color
	for id: String in path.nodes:
		var d := Mastery.info(id)
		var mine := id in owned
		var can := left > 0 and Mastery.reachable(_cls, id, owned)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var tint := color.lightened(0.45) if mine else (UI.BONE if can else UI.DIM.darkened(0.45))
		var ic := IconRect.make(d.icon, 40, tint)
		ic.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := UI.label(d.name, 15, UI.BONE if mine or can else UI.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var b := _tile(_nodes, "Perk_" + id, 116, v, _buy.bind(id))
		UI.paint(b, color.darkened(0.6) if mine else UI.PANEL, color if mine else (UI.EMBER if can else UI.LINE), 2 if mine or can else 1)
		var kind := "umiejętność" if Classes.ABIL.has(id) else "cecha, działa sama"
		var state := ""
		if can:
			state = "\nKliknij, żeby wydać punkt."
		elif not mine and left > 0:
			var req := Mastery.requires(_cls, id).map(func(r: String) -> String: return Mastery.info(r).name)
			state = "\nNajpierw wybierz: " + " albo ".join(req)
		elif not mine:
			state = "\nPunkt dostaniesz za następny poziom maestrii."
		_hint(b, "%s   ·   %s" % [d.name, kind], _describe(id) + state)
	var level := Settings.mastery_level(_cls)
	if left > 0:
		_points.text = "Wolne punkty: %d" % left
	else:
		_points.text = "Wszystkie punkty wydane" if level >= Progress.MASTERY.size() else "Punkt za maestrię %d" % (level + 1)
	_points.add_theme_color_override("font_color", UI.EMBER if left > 0 else UI.DIM)
	_reset.disabled = owned.is_empty()


func _buy(id: String) -> void:
	if Settings.buy_perk(_cls, id):
		Sfx.play("awaken")
		_perks_changed()


# --- Abilities -----------------------------------------------------------------------

## One tile per key, then the known abilities left without one.
func _fill_slots() -> void:
	_clear(_slots)
	var chosen: Array = _picks[_cls]
	var known := Classes.unlocked(_cls, Settings.perks(_cls))
	var row := chosen + known.filter(func(id: String) -> bool: return id not in chosen)
	for i in maxi(Classes.ABILITY_SLOTS, row.size()):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		var on := i < chosen.size()
		var color: Color = Classes.DB[_cls].color
		var key := UI.label(KEYS[i] if i < KEYS.size() else "", 30, UI.BONE if on else UI.DIM)
		key.size_flags_vertical = SIZE_SHRINK_CENTER
		if i < KEYS.size():
			h.add_child(key)
		if i >= row.size():
			h.add_child(IconRect.make("lock", 40, UI.DIM.darkened(0.4)))
			h.add_child(_lines("Pusty klawisz", "Wydaj punkt powyżej" if Settings.mastery_points(_cls) > 0 else "Odblokujesz maestrią", UI.DIM))
			var none := _tile(_slots, "Slot_%d" % i, 120, h, func() -> void: pass)
			none.disabled = true
			continue
		var id: String = row[i]
		var a: Dictionary = Classes.ABIL[id]
		h.add_child(IconRect.make(a.icon, 48, color.lightened(0.3) if on else UI.DIM))
		h.add_child(_lines(a.name, "%d s   ·   %s" % [a.cd, UI.cost_of(a)] if on else "W zapasie", UI.BONE if on else UI.DIM))
		var b := _tile(_slots, "Slot_%d" % i, 120, h, _swap.bind(id))
		var held := id == _held
		UI.paint(b, color.darkened(0.72) if on else UI.RAISED, UI.EMBER if held else (color if on else UI.LINE), 3 if held else (2 if on else 1))
		_hint(b, a.name, _describe(id) + "   ·   Kliknij dwie umiejętności, żeby zamienić je miejscami.")


func _lines(top: String, low: String, color: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	for l: Label in [UI.label(top, 20, color), UI.label(low, 14, UI.DIM)]:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(l)
	return v


## The first click takes an ability, the second one puts it in the other one's place.
func _swap(id: String) -> void:
	if _held == "" or _held == id:
		_held = id if _held == "" else ""
	else:
		var chosen: Array = _picks[_cls]
		var a := chosen.find(_held)
		var b := chosen.find(id)
		if a >= 0:
			chosen[a] = id
		if b >= 0:
			chosen[b] = _held
		_held = ""
		_push()
	_fill_slots()


# --- Session -------------------------------------------------------------------------

func _push() -> void:
	Net.set_my_loadout(_cls, _picks[_cls], _ready_flag)


func _on_start() -> void:
	if Net.is_host():
		Net.start_match()
	else:
		_ready_flag = not _ready_flag
		_push()


func _refresh() -> void:
	_clear(_party)
	for id: int in Net.players:
		var p: Dictionary = Net.players[id]
		var d: Dictionary = Classes.DB[p.cls]
		var h := UI.hbox(_party, 12)
		h.add_child(IconRect.make(d.icon, 36, Color(d.color).lightened(0.25)))
		var v := UI.vbox(h, 0)
		v.add_child(UI.label(p.name + ("  (ty)" if id == Net.my_id() and Net.online else ""), 18))
		var state: String = "" if not Net.online else ("  ·  host" if id == 1 else ("  ·  gotowy" if p.ready else "  ·  wybiera"))
		v.add_child(UI.label(Mastery.title(p.cls, p.perks) + state, 14, UI.MOSS if p.ready else UI.DIM))
	_tempo.select(Net.tempo)
	_tempo.disabled = not Net.is_host()
	if Net.is_host():
		_start.text = "Rozpocznij podejście" if Net.everyone_ready() else "Czekamy na drużynę"
		_start.disabled = not Net.everyone_ready()
	else:
		_start.text = "Nie jestem gotowy" if _ready_flag else "Jestem gotowy"


## Ten segments in the class colour.
class Meter:
	extends Control
	var value := 0.0
	var color := UI.BONE

	func _init() -> void:
		custom_minimum_size = Vector2(170, 12)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := (size.x - 9.0 * 3.0) / 10.0
		var lit := roundi(value * 10.0)
		for i in 10:
			draw_rect(Rect2(i * (w + 3.0), 0, w, size.y), color if i < lit else UI.LINE.darkened(0.3))
