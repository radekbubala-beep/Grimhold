class_name HudSlot
extends Control
## Square HUD slot: icon, key, cooldown wedge, optional count. Used by the hotbar and abilities.

var icon := ""
var key := ""
var tint := UI.BONE
var selected := false
var cooldown := 0.0  ## Seconds left
var cooldown_max := 1.0
var affordable := true
var count := -1
var _flash := 0.0
var _was := 0.0


static func make(px: float, icon_name: String, key_name: String, color: Color) -> HudSlot:
	var s := HudSlot.new()
	s.custom_minimum_size = Vector2(px, px + 20)
	s.icon = icon_name
	s.key = key_name
	s.tint = color
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _process(delta: float) -> void:
	if _was > 0.0 and cooldown <= 0.0:
		_flash = 1.0
	_was = cooldown
	_flash = maxf(0.0, _flash - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var px := size.x
	var r := Rect2(0, 0, px, px)
	draw_rect(r, Color(UI.INK, 0.78))
	var ready_now := cooldown <= 0.0 and affordable and count != 0
	Icons.draw(self, icon, r.grow(-px * 0.18), tint if ready_now else Color(tint.darkened(0.3), 0.45))
	if cooldown > 0.0:
		# Wedge sweeping clockwise from the top, clipped to the square.
		var f := clampf(cooldown / cooldown_max, 0.0, 1.0)
		var c := r.get_center()
		var pts := PackedVector2Array([c])
		for i in 33:
			var a := -PI / 2.0 + TAU * (1.0 - f) + TAU * f * i / 32.0
			var d := Vector2.from_angle(a)
			pts.append(c + d * (px * 0.5 / maxf(absf(d.x), absf(d.y))))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
		_text(str(ceili(cooldown)), r, int(px * 0.4), UI.BONE)
	var edge := UI.EMBER if selected else Color(UI.BONE, 0.28)
	draw_rect(r, edge.lerp(Color.WHITE, _flash), false, 3.0 if selected or _flash > 0.0 else 1.0)
	_text(key, Rect2(0, px + 1, px, 19), 15, UI.BONE if selected else UI.DIM)
	if count >= 0:
		_text(str(count), Rect2(px * 0.5, px * 0.62, px * 0.5, px * 0.36), 16, UI.BONE)


func _text(t: String, r: Rect2, fs: int, c: Color) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(r.position.x + (r.size.x - w) * 0.5, r.get_center().y + font.get_ascent(fs) * 0.5 - font.get_descent(fs) * 0.3)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
