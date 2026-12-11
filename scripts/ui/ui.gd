class_name UI
## Palette, theme and small builders shared by every screen. All texts are Polish source strings.

const INK := Color("0e1013")
const PANEL := Color("15171c")
const RAISED := Color("1f2228")
const LINE := Color("3a3d42")
const BONE := Color("d9d2c3")
const DIM := Color("8e8a80")
const EMBER := Color("d9783a")
const CURSE := Color("a06be0")
const BLOOD := Color("b5362e")
const STAMINA := Color("c9a53b")
const MANA := Color("4c7fc9")
const MOSS := Color("7fae5c")

static var _theme: Theme
static var _serif: SystemFont


## Display face. System font on purpose: the prototype ships no assets.
static func serif() -> SystemFont:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
		_serif.font_weight = 700
	return _serif


static func box(bg: Color, border := Color.TRANSPARENT, width := 1, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width if border.a > 0.0 else 0)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", BONE)
	t.set_stylebox("panel", "PanelContainer", box(Color(PANEL, 0.96), LINE, 1, 20))
	for kind: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, _btn(RAISED, LINE))
		t.set_stylebox("hover", kind, _btn(Color("2b2622"), EMBER))
		t.set_stylebox("pressed", kind, _btn(Color("3a2a1f"), EMBER))
		t.set_stylebox("disabled", kind, _btn(Color(RAISED, 0.5), Color(LINE, 0.5)))
		t.set_stylebox("focus", kind, _btn(Color.TRANSPARENT, EMBER))
		t.set_color("font_color", kind, BONE)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color(DIM, 0.6))
		t.set_font_size("font_size", kind, 20)
	t.set_stylebox("normal", "LineEdit", box(INK, LINE, 1, 10))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, EMBER, 1, 10))
	t.set_color("font_color", "LineEdit", BONE)
	t.set_stylebox("panel", "TooltipPanel", box(INK, LINE, 1, 10))
	t.set_color("font_color", "TooltipLabel", BONE)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	_theme = t
	return t


static func _btn(bg: Color, border: Color) -> StyleBoxFlat:
	var s := box(bg, border, 1, 10)
	s.content_margin_left = 18
	s.content_margin_right = 18
	return s


static func label(text: String, size := 18, color := BONE, display := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if display:
		l.add_theme_font_override("font", serif())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Label readable on top of the 3D view.
static func hud_label(text: String, size := 18, color := BONE, display := false) -> Label:
	var l := label(text, size, color, display)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 6)
	return l


static func wrap(l: Label, width := 0.0) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(text: String, action: Callable, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 48)
	b.pressed.connect(action)
	return b


static func vbox(parent: Node, sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


static func hbox(parent: Node, sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


static func put(parent: Node, c: Control) -> Control:
	parent.add_child(c)
	return c


## Full-screen dimmed layer with a centred panel. Returns the panel's VBox.
static func modal(root: Control, width: float) -> VBoxContainer:
	root.theme = theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.03, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	return vbox(panel, 14)


static func clock(seconds: float) -> String:
	var s := ceili(seconds)
	return "%02d:%02d" % [s / 60, s % 60]


static func cost_of(a: Dictionary) -> String:
	var text := "%d many" % a.mana if a.has("mana") else "%d kondycji" % a.sta
	return text + ("   ·   strzały: %d" % a.arrows if a.has("arrows") else "")


## A button in its own colours; the border lights up under the mouse.
static func paint(b: Button, bg: Color, edge: Color, width := 1) -> void:
	b.add_theme_stylebox_override("normal", box(bg, edge, width))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.06), edge.lightened(0.3), width))
	b.add_theme_stylebox_override("pressed", box(bg.lightened(0.1), edge.lightened(0.3), width))
