class_name ClassGrid
extends ScrollContainer
## Tiles of every class in Classes.ORDER. Up to `rows` rows are shown at once, more of them scroll.

signal picked(cls: String)

const GAP := 12

var tiles := {}  ## class -> Button
var _notes := {}  ## class -> Label
var _columns := 3
var _tile := Vector2(140, 140)
var _rows := 4  ## Shown at once; more of them scroll.


static func make(columns: int, tile: Vector2, rows := 4) -> ClassGrid:
	var g := ClassGrid.new()
	g._columns = columns
	g._tile = tile
	g._rows = rows
	return g


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	var rows := mini(_rows, ceili(float(Classes.ORDER.size()) / _columns))
	custom_minimum_size = Vector2(_columns, rows) * (_tile + Vector2.ONE * GAP) - Vector2.ONE * GAP
	if Classes.ORDER.size() > _rows * _columns:
		custom_minimum_size.x += get_v_scroll_bar().get_combined_minimum_size().x
	var grid := GridContainer.new()
	grid.columns = _columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	add_child(grid)
	for c in Classes.ORDER:
		grid.add_child(_make_tile(c))
	refresh()


func _make_tile(c: String) -> Button:
	var d: Dictionary = Classes.DB[c]
	var b := UI.button("", func() -> void: picked.emit(c))
	b.name = "Class_" + c
	b.custom_minimum_size = _tile
	var v := UI.vbox(b, 4)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var ic := IconRect.make(d.icon, _tile.y * 0.42, Color(d.color).lightened(0.25))
	ic.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(ic)
	var big := _tile.x > 200.0
	var note := UI.label("", 18 if big else 14, UI.DIM)
	for l: Label in [UI.label(d.name, 30 if big else 18, UI.BONE, big), note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(l)
	_notes[c] = note
	tiles[c] = b
	return b


## Mastery under every name; the selected class stands out.
func refresh(selected := "") -> void:
	for c: String in tiles:
		var n := Settings.mastery_points(c)
		_notes[c].text = "Punkty: %d" % n if n > 0 else "Maestria %d" % Settings.mastery_level(c)
		_notes[c].add_theme_color_override("font_color", UI.EMBER if n > 0 else UI.DIM)
		var color: Color = Classes.DB[c].color
		if c == selected:
			UI.paint(tiles[c], color.darkened(0.72), color, 2)
		else:
			UI.paint(tiles[c], UI.RAISED, UI.LINE)
