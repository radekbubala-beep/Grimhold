class_name TreeScreen
extends Control
## Account progression: new buildings, items and mechanics bought with the ash of lost runs.

signal closed

const NODE := 92.0

var picked := "slit"
var _web: Web
var _buttons := {}
var _ash: Label
var _side: VBoxContainer
var _refund: Button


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
		m.add_theme_constant_override("margin_" + side, 48)
	add_child(m)
	var cols := UI.hbox(m, 40)
	_web = Web.new()
	_web.size_flags_horizontal = SIZE_EXPAND_FILL
	cols.add_child(_web)
	_web.add_child(UI.label("Drzewko progresji", 42, UI.BONE, true))
	for id: String in Progress.TREE:
		_web.add_child(_node(id))
	for i in Progress.BRANCHES.size():
		var l := UI.label(Progress.BRANCHES[i], 26, Progress.BRANCH_COLORS[i].lightened(0.25), true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(300, 40)
		_web.titles.append(l)
		_web.add_child(l)
	_web.resized.connect(_layout)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 440
	cols.add_child(panel)
	var v := UI.vbox(panel, 14)
	_ash = UI.label("", 26, UI.CURSE.lightened(0.25), true)
	v.add_child(_ash)
	v.add_child(UI.wrap(UI.label("Popiół dostajesz za każdą przetrwaną noc.", 16, UI.DIM), 390))
	_side = UI.vbox(v, 14)
	_side.size_flags_vertical = SIZE_EXPAND_FILL
	_refund = UI.button("Odzyskaj cały popiół", func() -> void:
		Settings.refund_tree()
		_refresh())
	_refund.tooltip_text = "Za darmo cofa wszystkie odblokowania, żeby wydać popiół inaczej."
	v.add_child(_refund)
	v.add_child(UI.button("Wróć", func() -> void: closed.emit()))
	_layout.call_deferred()
	_refresh()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _node(id: String) -> Button:
	var d: Dictionary = Progress.TREE[id]
	var b := UI.button("", func() -> void:
		picked = id
		_refresh())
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
	for id: String in _buttons:
		_buttons[id].button.position = _web.spot(id) - Vector2.ONE * NODE * 0.5
	for i in _web.titles.size():
		_web.titles[i].position = _web.center() + Vector2((i - 1) * 380.0 - 150.0, -660.0)
	_web.queue_redraw()


func _refresh() -> void:
	var owned: Array = Settings.profile.tree
	for id: String in _buttons:
		var color: Color = Progress.BRANCH_COLORS[Progress.TREE[id].branch]
		var mine := id in owned
		var open := Progress.reachable(id, owned)
		var b: Button = _buttons[id].button
		var edge := UI.EMBER if id == picked else (color if mine else (UI.DIM if open else UI.LINE))
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, UI.box(color.darkened(0.6) if mine else UI.PANEL, edge, 3 if id == picked or mine else 1))
		_buttons[id].icon.tint = color.lightened(0.45) if mine else (UI.BONE if open else UI.DIM.darkened(0.45))
		(_buttons[id].label as Label).add_theme_color_override("font_color", UI.BONE if mine or open else UI.DIM)
	_ash.text = "Popiół dusz: %d" % int(Settings.profile.currency)
	_refund.disabled = owned.is_empty()
	_show_picked()
	_web.queue_redraw()


func _show_picked() -> void:
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	var d: Dictionary = Progress.TREE[picked]
	var owned: Array = Settings.profile.tree
	var color: Color = Progress.BRANCH_COLORS[d.branch].lightened(0.25)
	var gap := Control.new()
	gap.custom_minimum_size.y = 20
	_side.add_child(gap)
	var ic := IconRect.make(d.icon, 96, color)
	ic.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_side.add_child(ic)
	_side.add_child(UI.label(d.name, 34, UI.BONE, true))
	_side.add_child(UI.label(d.kind, 18, color))
	_side.add_child(UI.wrap(UI.label(d.desc, 19), 390))
	var price := _price(picked)
	if price != "":
		_side.add_child(UI.wrap(UI.label("Materiały: " + price, 16, UI.DIM), 390))
	if picked in owned:
		_side.add_child(UI.label("Odblokowane", 22, UI.MOSS, true))
		return
	if not Progress.reachable(picked, owned):
		var names: Array = d.req.map(func(r: String) -> String: return Progress.TREE[r].name)
		_side.add_child(UI.wrap(UI.label("Najpierw odblokuj: " + " albo ".join(names), 18, UI.EMBER), 390))
		return
	var id := picked
	var buy := UI.button("Odblokuj za %d" % d.cost, func() -> void:
		if Settings.buy_node(id):
			Sfx.play("awaken")
		_refresh())
	buy.disabled = not Progress.can_buy(id, owned, int(Settings.profile.currency))
	buy.custom_minimum_size.y = 60
	_side.add_child(buy)
	if buy.disabled:
		_side.add_child(UI.label("Brakuje popiołu: %d" % (int(d.cost) - int(Settings.profile.currency)), 17, UI.EMBER))


## What one piece costs during a run.
func _price(id: String) -> String:
	var cost := {}
	for p: String in Parts.DB:
		if Parts.DB[p].get("node", "") == id:
			cost = Parts.DB[p].cost
	for r: Dictionary in Recipes.LIST:
		if r.get("node", "") == id:
			cost = r.cost
	var out := PackedStringArray()
	for m: String in cost:
		out.append("%s %d" % [Items.get_name_of(m).to_lower(), cost[m]])
	return ", ".join(out)


## Draws the connections behind the nodes and the root.
class Web:
	extends Control
	var titles: Array[Label] = []

	func center() -> Vector2:
		return Vector2(size.x * 0.5, size.y * 0.5 + 340.0)

	func spot(id: String) -> Vector2:
		return center() + (Vector2.ZERO if id == Progress.ROOT else Progress.TREE[id].at)

	func _draw() -> void:
		var owned: Array = Settings.profile.tree
		for id: String in Progress.TREE:
			var d: Dictionary = Progress.TREE[id]
			for r: String in d.req:
				var lit: bool = id in owned and (r == Progress.ROOT or r in owned)
				draw_line(spot(r), spot(id), Progress.BRANCH_COLORS[d.branch] if lit else UI.LINE, 5.0 if lit else 2.0, true)
		var c := spot(Progress.ROOT)
		draw_circle(c, 56.0, UI.PANEL, true, -1.0, true)
		draw_arc(c, 56.0, 0.0, TAU, 64, UI.CURSE, 3.0, true)
		Icons.draw(self, "heart", Rect2(c - Vector2.ONE * 34.0, Vector2.ONE * 68.0), UI.CURSE.lightened(0.2))
