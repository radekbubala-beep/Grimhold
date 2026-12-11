class_name MasteryScreen
extends Control
## Class masteries: first pick a class, then walk one of its two subclasses. During a run only the player's own class is
## shown and nothing can be taken back.

signal closed
signal changed(cls: String)

const NODE := 92.0
const SIDE := 330.0  ## Distance of a subclass from the middle.

var only := ""  ## Set before adding: the one class shown (during a run).
var cls := ""
var picked := ""
var _page: Control
var _web: Web
var _buttons := {}
var _side: VBoxContainer
var _points: Label
var _reset: Button


func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	if only != "":
		open(only)
	else:
		_show_classes()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") or (only != "" and e.is_action_pressed("mastery")):
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	if cls != "" and only == "":
		_show_classes()
	else:
		closed.emit()


func _new_page() -> MarginContainer:
	if _page:
		remove_child(_page)
		_page.queue_free()
	_buttons.clear()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 48)
	add_child(m)
	_page = m
	return m


# --- Page 1: classes ----------------------------------------------------------------

func _show_classes() -> void:
	cls = ""
	var v := UI.vbox(_new_page(), 24)
	v.add_child(UI.label("Maestrie", 42, UI.BONE, true))
	v.add_child(UI.label("Wybierz klasę, żeby zobaczyć jej drzewko. Punkty dostajesz za poziomy maestrii: za zabite potwory i przetrwane noce.", 18, UI.DIM))
	var row := UI.hbox(v, 24)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	for c in Classes.ORDER:
		row.add_child(_class_card(c))
	var back := UI.button("Wróć", func() -> void: closed.emit(), 280)
	back.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(back)


func _class_card(c: String) -> Button:
	var d: Dictionary = Classes.DB[c]
	var color: Color = d.color
	var b := UI.button("", func() -> void: open(c))
	b.name = "Class_" + c
	b.tooltip_text = d.name
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.size_flags_vertical = SIZE_EXPAND_FILL
	var v := UI.vbox(b, 14)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 32)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var ic := IconRect.make(d.icon, 110, color.lightened(0.25))
	ic.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(ic)
	v.add_child(UI.label(d.name, 36, UI.BONE, true))
	v.add_child(UI.label(Progress.mastery_text(Settings.mastery(c)), 20, color.lightened(0.35)))
	var n := Settings.mastery_points(c)
	v.add_child(UI.label("Punkty do wydania: %d" % n, 20, UI.EMBER if n > 0 else UI.DIM))
	v.add_child(_gap(20))
	var mine := Mastery.chosen(c, Settings.perks(c))
	for i in 2:
		var p: Dictionary = Mastery.PATHS[c][i]
		var off := mine >= 0 and mine != i
		var h := UI.hbox(v, 16)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		h.modulate.a = 0.4 if off else 1.0
		h.add_child(IconRect.make(p.icon, 56, Color(p.color).lightened(0.2)))
		var t := UI.vbox(h, 2)
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.add_child(UI.label(p.name, 24, UI.BONE, true))
		t.add_child(UI.label(p.role + ("   ·   %d / 5" % Settings.perks(c).size() if mine == i else ""), 17, Color(p.color).lightened(0.3)))
		var about := UI.wrap(UI.label(p.desc, 18, UI.DIM), 300)
		about.modulate.a = h.modulate.a
		v.add_child(about)
		v.add_child(_gap(8))
	return b


func _gap(y: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = y
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


# --- Page 2: tree -------------------------------------------------------------------

func open(c: String) -> void:
	cls = c
	picked = ""
	var cols := UI.hbox(_new_page(), 40)
	_web = Web.new()
	_web.cls = c
	_web.size_flags_horizontal = SIZE_EXPAND_FILL
	cols.add_child(_web)
	_web.add_child(UI.label("Maestria: " + Classes.DB[c].name, 42, UI.BONE, true))
	for id: String in Mastery.all_nodes(c):
		_web.add_child(_node(id))
	for i in 2:
		var p: Dictionary = Mastery.PATHS[c][i]
		var head := UI.vbox(_web, 0)
		head.mouse_filter = MOUSE_FILTER_IGNORE
		head.size = Vector2(440, 60)
		for pair: Array in [[p.name, 30, UI.BONE, true], [p.role, 18, Color(p.color).lightened(0.3), false]]:
			var l := UI.label(pair[0], pair[1], pair[2], pair[3])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			head.add_child(l)
		_web.heads.append(head)
	_web.resized.connect(_layout)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 440
	cols.add_child(panel)
	var v := UI.vbox(panel, 14)
	v.add_child(UI.label(Progress.mastery_text(Settings.mastery(c)), 24, Color(Classes.DB[c].color).lightened(0.35), true))
	_points = UI.label("", 20)
	v.add_child(_points)
	_side = UI.vbox(v, 14)
	_side.size_flags_vertical = SIZE_EXPAND_FILL
	_reset = UI.button("Zacznij od nowa", func() -> void:
		Settings.reset_perks(cls)
		picked = ""
		changed.emit(cls)
		_refresh())
	_reset.tooltip_text = "Za darmo zwraca wszystkie punkty, żeby pójść inną drogą."
	_reset.visible = only == ""
	v.add_child(_reset)
	v.add_child(UI.button("Wróć do gry" if only != "" else "Inna klasa", _back))
	if only == "":
		v.add_child(UI.button("Gotowe", func() -> void: closed.emit()))
	_layout.call_deferred()
	_refresh()


func _node(id: String) -> Button:
	var d := Mastery.info(id)
	var b := UI.button("", func() -> void:
		picked = id
		_refresh())
	b.name = "Node_" + id
	b.size = Vector2(NODE, NODE)
	var ic := IconRect.make(d.icon, NODE - 28, UI.BONE)
	ic.position = Vector2(14, 14)
	ic.size = Vector2(NODE - 28, NODE - 28)
	b.add_child(ic)
	var l := UI.label(d.name, 17)
	l.add_theme_color_override("font_outline_color", UI.INK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(-60, NODE + 2)
	l.size = Vector2(NODE + 120, 26)
	b.add_child(l)
	_buttons[id] = {"button": b, "icon": ic, "label": l}
	return b


func _layout() -> void:
	if cls == "":
		return
	for id: String in _buttons:
		_buttons[id].button.position = _web.spot(id) - Vector2.ONE * NODE * 0.5
	for i in 2:
		_web.heads[i].position = _web.center() + Vector2((-SIDE if i == 0 else SIDE) - 220.0, -735.0)
	_web.queue_redraw()


func _refresh() -> void:
	var owned := Settings.perks(cls)
	var way := Mastery.chosen(cls, owned)
	var n := Settings.mastery_points(cls)
	for id: String in _buttons:
		var i := Mastery.path_of(cls, id)
		var color: Color = Mastery.PATHS[cls][i].color
		var mine := id in owned
		var can := Mastery.reachable(cls, id, owned) and n > 0
		var b: Button = _buttons[id].button
		var edge := UI.EMBER if id == picked else (color if mine or can else UI.LINE)
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, UI.box(color.darkened(0.6) if mine else UI.PANEL, edge, 3 if id == picked or mine else 1))
		_buttons[id].icon.tint = color.lightened(0.45) if mine else (UI.BONE if can else UI.DIM.darkened(0.45))
		(_buttons[id].label as Label).add_theme_color_override("font_color", UI.BONE if mine or can else UI.DIM)
		# Darkened, not see-through: the lines run behind the nodes.
		b.modulate = Color(0.4, 0.4, 0.4) if way >= 0 and way != i else Color.WHITE
	for i in 2:
		_web.heads[i].modulate = Color(0.4, 0.4, 0.4) if way >= 0 and way != i else Color.WHITE
	_points.text = "Punkty do wydania: %d" % n
	_points.add_theme_color_override("font_color", UI.EMBER if n > 0 else UI.DIM)
	_reset.disabled = owned.is_empty()
	_show_side()
	_web.queue_redraw()


func _show_side() -> void:
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	_side.add_child(_gap(12))
	if picked == "":
		_show_paths()
		return
	var owned := Settings.perks(cls)
	var i := Mastery.path_of(cls, picked)
	var p: Dictionary = Mastery.PATHS[cls][i]
	var d := Mastery.info(picked)
	var color := Color(p.color).lightened(0.25)
	var ic := IconRect.make(d.icon, 96, color)
	ic.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_side.add_child(ic)
	_side.add_child(UI.label(d.name, 34, UI.BONE, true))
	var skill := Classes.ABIL.has(picked)
	_side.add_child(UI.label("%s   ·   %s" % [p.name, "umiejętność" if skill else "cecha, działa sama"], 18, color))
	_side.add_child(UI.wrap(UI.label(d.desc, 19), 390))
	if skill:
		_side.add_child(UI.label("%d s   ·   %s" % [d.cd, UI.cost_of(d)], 17, UI.STAMINA.darkened(0.1)))
	_side.add_child(_gap(8))
	if picked in owned:
		_side.add_child(UI.label("Wybrane", 22, UI.MOSS, true))
		return
	var way := Mastery.chosen(cls, owned)
	if way >= 0 and way != i:
		var how := "Zacznij od nowa, żeby zmienić drogę." if only == "" else "Drogę zmienisz po tym podejściu."
		_side.add_child(UI.wrap(UI.label("Idziesz drogą: %s. %s" % [Mastery.PATHS[cls][way].name, how], 18, UI.EMBER), 390))
		return
	if not Mastery.reachable(cls, picked, owned):
		var names := Mastery.requires(cls, picked).map(func(r: String) -> String: return Mastery.info(r).name)
		_side.add_child(UI.wrap(UI.label("Najpierw wybierz: " + " albo ".join(names), 18, UI.EMBER), 390))
		return
	var id := picked
	var buy := UI.button("Wybierz za 1 punkt", func() -> void:
		if Settings.buy_perk(cls, id):
			Sfx.play("awaken")
			changed.emit(cls)
		_refresh())
	buy.disabled = Settings.mastery_points(cls) < 1
	buy.custom_minimum_size.y = 60
	_side.add_child(buy)
	if buy.disabled:
		var level := Settings.mastery_level(cls)
		_side.add_child(UI.label("Następny punkt: maestria %d" % (level + 1) if level < Progress.MASTERY.size() else "Wydano wszystkie punkty.", 17, UI.DIM))
	if way < 0:
		_side.add_child(UI.wrap(UI.label("To wybór podklasy: %s. Druga droga się zamknie." % p.name, 17, UI.DIM), 390))


## Nothing picked yet: what the two subclasses are about.
func _show_paths() -> void:
	for i in 2:
		var p: Dictionary = Mastery.PATHS[cls][i]
		var h := UI.hbox(_side, 14)
		h.add_child(IconRect.make(p.icon, 56, Color(p.color).lightened(0.2)))
		var t := UI.vbox(h, 0)
		t.add_child(UI.label(p.name, 28, UI.BONE, true))
		t.add_child(UI.label(p.role, 17, Color(p.color).lightened(0.3)))
		_side.add_child(UI.wrap(UI.label(p.desc, 18), 390))
		_side.add_child(_gap(8))
	_side.add_child(UI.wrap(UI.label("Możesz iść tylko jedną drogą naraz. Zmiana między podejściami jest darmowa.", 17, UI.DIM), 390))


## Draws the connections behind the nodes and the starting ability.
class Web:
	extends Control
	var cls := ""
	var heads: Array[Control] = []

	func center() -> Vector2:
		return Vector2(size.x * 0.5, size.y * 0.5 + 395.0)

	func spot(id: String) -> Vector2:
		var i := Mastery.path_of(cls, id)
		var at: Vector2 = Mastery.SHAPE[Mastery.path_nodes(cls, i).find(id)]
		return center() + at + Vector2(-SIDE if i == 0 else SIDE, 0)

	func _draw() -> void:
		var owned := Settings.perks(cls)
		for id: String in Mastery.all_nodes(cls):
			var color: Color = Mastery.PATHS[cls][Mastery.path_of(cls, id)].color
			var req := Mastery.requires(cls, id)
			if req.is_empty():
				_link(center(), spot(id), color, id in owned)
			for r: String in req:
				_link(spot(r), spot(id), color, id in owned and r in owned)
		var first: Dictionary = Classes.ABIL[Classes.DB[cls].pool[0]]
		var c := center()
		var tint: Color = Classes.DB[cls].color
		draw_circle(c, 52.0, UI.PANEL, true, -1.0, true)
		draw_arc(c, 52.0, 0.0, TAU, 64, tint, 3.0, true)
		Icons.draw(self, first.icon, Rect2(c - Vector2.ONE * 32.0, Vector2.ONE * 64.0), tint.lightened(0.35))
		var font := get_theme_default_font()
		draw_string(font, c + Vector2(-150, 76), first.name, HORIZONTAL_ALIGNMENT_CENTER, 300, 17, UI.BONE)

	func _link(a: Vector2, b: Vector2, color: Color, lit: bool) -> void:
		draw_line(a, b, color if lit else UI.LINE, 5.0 if lit else 2.0, true)
