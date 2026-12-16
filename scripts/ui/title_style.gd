extends RefCounted
## Title typography and controls. Build a local theme so in-game HUD metrics stay intact.

const FACE := preload("res://assets/menu/Cinzel.ttf")
const IVORY := Color("e6decb")
const GOLD := Color("e7c186")
const LIGHT := Color("ffe1a3")
const MUTED := Color("b4aea1")
const GRAPHITE := Color("11151af5")
const EDGE := Color("796242")
const ROW := Color("1e2228")
const LINE := Color("434142")

static var _display: FontVariation
static var _theme: Theme


static func display() -> FontVariation:
	if not _display:
		_display = FontVariation.new()
		_display.base_font = FACE
		_display.variation_opentype = {"wght": 550.0}
		_display.spacing_glyph = 3
	return _display


static func surface(fill: Color, edge: Color, padding: int) -> StyleBoxFlat:
	var style := UI.box(fill, edge, 2, padding)
	style.set_corner_radius_all(0)
	return style


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := UI.theme().duplicate() as Theme
	t.default_font_size = 20
	var card := surface(GRAPHITE, EDGE, 36)
	card.shadow_color = Color(0, 0, 0, 0.45)
	card.shadow_size = 24
	t.set_stylebox("panel", "PanelContainer", card)
	for kind in ["Button", "LineEdit"]:
		t.set_stylebox("normal", kind, surface(ROW if kind == "Button" else UI.INK, LINE, 14))
		t.set_stylebox("focus", kind, surface(Color.TRANSPARENT, GOLD, 14))
		t.set_stylebox("hover", kind, surface(Color("302a24"), EDGE, 14))
		t.set_stylebox("pressed", kind, surface(Color("443629"), GOLD, 14))
		t.set_color("font_color", kind, IVORY)
		t.set_color("font_hover_color", kind, LIGHT)
		t.set_color("font_focus_color", kind, LIGHT)
		t.set_color("font_pressed_color", kind, Color.WHITE)
		t.set_font_size("font_size", kind, 24)
	t.set_font("font", "Button", FACE)
	t.set_stylebox("slider", "HSlider", surface(Color("3a3937"), Color.TRANSPARENT, 2))
	for state in ["grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(state, "HSlider", surface(GOLD, Color.TRANSPARENT, 2))
	_theme = t
	return t


static func heading(text: String, size: int) -> Label:
	var l := UI.label(text, size, GOLD)
	l.add_theme_font_override("font", display())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func choice(parent: Control, title: String, detail: String, action: Callable) -> Button:
	var button := UI.button(title, action)
	button.custom_minimum_size.y = 82
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var hint := UI.label(detail, 18, MUTED)
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(hint)
	parent.add_child(button)
	return button


static func rule(parent: Control) -> void:
	var line := HSeparator.new()
	line.add_theme_stylebox_override("separator", StyleBoxEmpty.new())
	line.custom_minimum_size.y = 14
	line.draw.connect(func() -> void:
		var mid := line.size * 0.5
		line.draw_line(Vector2(0, mid.y), mid - Vector2(16, 0), EDGE, 1.5, true)
		line.draw_line(mid + Vector2(16, 0), Vector2(line.size.x, mid.y), EDGE, 1.5, true)
		line.draw_set_transform(mid, PI * 0.25)
		line.draw_rect(Rect2(-5, -5, 10, 10), GOLD, false, 1.6, true)
		line.draw_rect(Rect2(-2, -2, 4, 4), GOLD))
	parent.add_child(line)


static func logo(width: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = preload("res://assets/menu/grimhold.svg")
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(width, width * 338.0 / 640.0)
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var foil := ShaderMaterial.new()
	foil.shader = preload("res://scripts/ui/title_foil.gdshader")
	rect.material = foil
	return rect


## One highlighted entry, shared by mouse and focus navigation.
class Entry:
	extends Button
	var _weight := 0.0
	var _wash := TextureRect.new()
	var _tween: Tween

	func _init(title: String, action: Callable, face: Font) -> void:
		text = title
		custom_minimum_size = Vector2(484, 74)
		size_flags_horizontal = SIZE_SHRINK_CENTER
		for state in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_font_override("font", face)
		add_theme_font_size_override("font_size", 34)
		add_theme_color_override("font_color", IVORY)
		add_theme_color_override("font_hover_color", LIGHT)
		add_theme_color_override("font_focus_color", LIGHT)
		add_theme_color_override("font_pressed_color", Color.WHITE)
		add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		add_theme_constant_override("outline_size", 3)
		var wash := GradientTexture1D.new()
		wash.gradient = Gradient.new()
		wash.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		wash.gradient.colors = PackedColorArray([Color(Color.WHITE, 0), Color.WHITE, Color(Color.WHITE, 0)])
		_wash.texture = wash
		_wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wash.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
		_wash.show_behind_parent = true
		_wash.mouse_filter = MOUSE_FILTER_IGNORE
		_wash.modulate = Color("b7914e00")
		add_child(_wash)
		focus_entered.connect(_animate.bind(1.0))
		focus_exited.connect(_animate.bind(0.0))
		pressed.connect(action)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative != Vector2.ZERO and not has_focus():
			grab_focus()

	func _animate(target: float) -> void:
		if _tween:
			_tween.kill()
		_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_tint, _weight, target, 0.19)

	func _tint(value: float) -> void:
		_weight = value
		_wash.modulate.a = value * 0.24
		queue_redraw()

	func _draw() -> void:
		if _weight <= 0.0:
			return
		var c := size * 0.5
		var tint := Color(GOLD, _weight)
		var reach := 150.0 + 60.0 * _weight
		for side: int in [-1, 1]:
			var p := c + Vector2(side * (reach - 29), 0)
			draw_set_transform(p, PI * 0.25)
			draw_rect(Rect2(-6, -6, 12, 12), tint, false, 1.5, true)
			draw_rect(Rect2(-2.5, -2.5, 5, 5), tint)
			draw_set_transform(Vector2.ZERO)
			draw_line(p + Vector2(10 * side, 0), p + Vector2(side * 38, 0), tint, 1.0, true)
			var y := c.y + side * (c.y - 5)
			draw_texture_rect(_wash.texture, Rect2(c.x - reach, y - 1, reach * 2, 2), false, Color(GOLD, _weight * 0.61))
