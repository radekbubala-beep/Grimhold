class_name Bar
extends Control
## Flat value bar with a trailing "recent loss" segment and an optional caption.

var value := 1.0
var max_value := 1.0
var color := UI.BLOOD
var caption := ""
var show_numbers := false
var _trail := -1.0


static func make(w: float, h: float, c: Color) -> Bar:
	var b := Bar.new()
	b.custom_minimum_size = Vector2(w, h)
	b.size = Vector2(w, h)
	b.color = c
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func put(v: float, m: float) -> void:
	value = v
	max_value = maxf(m, 0.001)
	if _trail < 0.0:
		_trail = clampf(value / max_value, 0.0, 1.0)


func _process(delta: float) -> void:
	var f := clampf(value / max_value, 0.0, 1.0)
	_trail = maxf(f, move_toward(_trail, f, delta * 0.5))
	queue_redraw()


func _draw() -> void:
	var f := clampf(value / max_value, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(0, 0, size.x * maxf(_trail, 0.0), size.y), Color(UI.BONE, 0.45))
	draw_rect(Rect2(0, 0, size.x * f, size.y), color)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.8), false, 1.0)
	var text := caption
	if show_numbers:
		text = ("%s  " % caption if caption != "" else "") + "%d / %d" % [ceili(value), roundi(max_value)]
	if text != "":
		var font := get_theme_default_font()
		var fs := int(size.y * 0.66)
		var y := size.y * 0.5 + font.get_ascent(fs) * 0.5 - font.get_descent(fs) * 0.5
		draw_string_outline(font, Vector2(8, y), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, fs, 5, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(8, y), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, fs, UI.BONE)
