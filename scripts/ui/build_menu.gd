class_name BuildMenu
extends Control
## Hammer menu (right mouse button): pick a piece to place, or repair mode.

signal picked

var _body: VBoxContainer
var _info: Label


func _ready() -> void:
	var v := UI.modal(self, 1080)
	var top := UI.hbox(v, 16)
	top.add_child(UI.label("Budowanie", 30, UI.BONE, true))
	_info = UI.label("", 17, UI.DIM)
	_info.size_flags_vertical = SIZE_SHRINK_CENTER
	_info.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_info)
	top.add_child(UI.button("Naprawa", func() -> void:
		Game.inst.me().builder.choose("")
		picked.emit()))
	_body = UI.vbox(v, 12)
	v.add_child(UI.label("LPM postaw   ·   R lub kółko: obrót o 90°   ·   Alt bez łączenia   ·   X rozbierz (zwrot połowy)", 16, UI.DIM))
	visible = false


func open() -> void:
	for c in _body.get_children():
		c.queue_free()
	var me := Game.inst.me()
	var can_build := Game.inst.phase == Game.Phase.DAY or Devtools.on("build")
	_info.text = "" if can_build else "Nocą można tylko naprawiać"
	for cat in Parts.CATS.size():
		_body.add_child(UI.label(Parts.CATS[cat], 18, UI.EMBER))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		_body.add_child(grid)
		for id: String in Parts.ids_in(cat).filter(Parts.known.bind(me)):
			grid.add_child(_tile(id, me, can_build))
	visible = true


func _tile(id: String, me: Player, can_build: bool) -> Button:
	var d: Dictionary = Parts.DB[id]
	var b := UI.button("", func() -> void:
		me.builder.choose(id)
		picked.emit())
	b.custom_minimum_size = Vector2(256, 74)
	b.tooltip_text = "%s  ·  odstęp %s s" % [d.name, str(Parts.build_seconds(id))]
	b.disabled = not can_build
	if me.builder.part == id:
		b.add_theme_stylebox_override("normal", UI.box(UI.RAISED, UI.EMBER, 2))
	var h := UI.hbox(b, 12)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	var payable := ItemBox.can_pay([me.inv.box], d.cost)
	h.add_child(IconRect.make(d.icon, 44, Color(d.color).lightened(0.25) if payable else UI.DIM.darkened(0.3)))
	var v := UI.vbox(h, 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.add_child(UI.label(d.name, 14 if id == "loom" else 17, UI.BONE if payable else UI.DIM))
	var c := UI.hbox(v, 4)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	for m: String in d.cost:
		var have := me.inv.box.count(m)
		c.add_child(IconRect.make(Items.DB[m].icon, 18, Items.DB[m].color))
		c.add_child(UI.label("%d/%d" % [have, d.cost[m]], 14, UI.DIM if have >= d.cost[m] else UI.BLOOD.lightened(0.2)))
	return b
