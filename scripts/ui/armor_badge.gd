class_name ArmorBadge
extends Control
## The armour a player wears, shown as a small shield in its rarity colour with the rarity number on it.
## Armour is never shown on the body (skins stay free): it lives in the HUD frame of the health bar, on this badge
## next to it and in the team list, and above the head of the other players (Nameplate).

var rarity := 0:
	set(r):
		rarity = r
		queue_redraw()
var _time := 0.0


static func make(px: float) -> ArmorBadge:
	var b := ArmorBadge.new()
	b.custom_minimum_size = Vector2(px, px * 1.12)
	b.size = b.custom_minimum_size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Colour of a rarity's frame and badge. Without armour a dull iron.
static func tint(r: int) -> Color:
	return Color("6b6a66") if r <= 0 else Items.RARITY_COLORS[clampi(r, 0, 4)]


## Shield outline, 0..1 inside a square.
static func outline() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.5, 0.04), Vector2(0.9, 0.16), Vector2(0.86, 0.56), Vector2(0.5, 0.96),
		Vector2(0.14, 0.56), Vector2(0.1, 0.16)])


## White shield with a grey face, for a Sprite3D modulated with the rarity colour.
static func texture() -> ImageTexture:
	if _tex:
		return _tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var outer := outline()
	var inner := PackedVector2Array()
	for p in outer:
		inner.append(Vector2(0.5, 0.5) + (p - Vector2(0.5, 0.5)) * 0.74)
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5) / n, (y + 0.5) / n)
			if Geometry2D.is_point_in_polygon(p, inner):
				var shade := 0.42 if p.x > 0.5 else 0.55  # Lit left half, like the HUD icon.
				img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
			elif Geometry2D.is_point_in_polygon(p, outer):
				img.set_pixel(x, y, Color.WHITE)
	_tex = ImageTexture.create_from_image(img)
	return _tex


static var _tex: ImageTexture


func _process(delta: float) -> void:
	_time += delta
	if rarity >= 4:
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for p in outline():
		pts.append(o + p * s)
		inner.append(o + (Vector2(0.5, 0.5) + (p - Vector2(0.5, 0.5)) * 0.72) * s)
	var c := tint(rarity)
	if rarity >= 4:
		var glow := 0.5 + 0.5 * sin(_time * 2.4)
		var halo := PackedVector2Array()
		for p in outline():
			halo.append(o + (Vector2(0.5, 0.5) + (p - Vector2(0.5, 0.5)) * 1.22) * s)
		draw_colored_polygon(halo, Color(c, 0.18 + 0.14 * glow))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.75))
	var rim := PackedVector2Array()
	for p in outline():
		rim.append(o + (Vector2(0.5, 0.5) + (p - Vector2(0.5, 0.5)) * 0.9) * s)
	draw_colored_polygon(rim, c if rarity > 0 else c.darkened(0.2))
	draw_colored_polygon(inner, c.darkened(0.55) if rarity > 0 else Color(0.08, 0.08, 0.09))
	# Lit left half of the face.
	var half := PackedVector2Array([inner[0], inner[3], inner[4], inner[5]])
	draw_colored_polygon(half, Color(1, 1, 1, 0.06))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.9), maxf(1.0, s * 0.03), true)
	if rarity > 0:
		var font := get_theme_default_font()
		var fs := int(s * 0.46)
		var txt := str(rarity)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := o + Vector2(s * 0.5 - tw * 0.5, s * 0.5 + font.get_ascent(fs) * 0.42)
		draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
		draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c.lightened(0.45))
