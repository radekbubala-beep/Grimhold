class_name Bar
extends Control
## Value bar with depth: a shaded fill, a "recent loss" chunk that waits and then drains, a glow where a heal is
## still filling in, a slow sheen, and an optional caption.
## A health bar (health = true) also changes colour with the share of health left, flashes and shakes when hit and
## beats like a heart when low. armor >= 0 draws a frame in the colour of that armour rarity (see ArmorBadge).

const HOLD := 0.45  ## Seconds the lost chunk stays before it drains.
const DRAIN := 0.9  ## Share of the bar per second the lost chunk drains.
const FILL_IN := 2.2  ## Share per second a heal fills in.
## Health colours from full to low: deep blood, hotter rust, vivid red.
const HEALTH_STOPS: Array[Color] = [Color("a8302a"), Color("c4452a"), Color("e5392d")]
const LOW := 0.3  ## Share of health under which the bar beats.

var value := 1.0
var max_value := 1.0
var color := UI.BLOOD
var caption := ""
var show_numbers := false
var health := false
var armor := -1  ## Armour rarity framing the bar, -1 = plain frame.
var ticks := 0  ## Faint notches splitting the bar into this many parts (0 = none).

var _shown := -1.0  ## Displayed fill, catches up with a heal.
var _trail := -1.0  ## End of the lost chunk.
var _hold := 0.0
var _flash := 0.0  ## 1 right after a hit.
var _shake := 0.0
var _time := 0.0


static func make(w: float, h: float, c: Color) -> Bar:
	var b := Bar.new()
	b.custom_minimum_size = Vector2(w, h)
	b.size = Vector2(w, h)
	b.color = c
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func put(v: float, m: float) -> void:
	var before := frac()
	value = v
	max_value = maxf(m, 0.001)
	var f := frac()
	if _shown < 0.0:
		_shown = f
		_trail = f
		return
	if f < before - 0.0005:
		var lost := before - f
		_hold = HOLD
		_trail = maxf(_trail, before)
		_shown = minf(_shown, f)
		if health and lost > 0.005:
			_flash = 1.0
			_shake = clampf(lost * 4.0, 0.25, 1.0)


func frac() -> float:
	return clampf(value / max_value, 0.0, 1.0)


## Fill colour now: the health colour for the share left, or the bar's own colour.
func fill_color() -> Color:
	if not health:
		return color
	var f := frac()
	if f >= 0.6:
		return HEALTH_STOPS[0]
	if f >= LOW:
		return HEALTH_STOPS[0].lerp(HEALTH_STOPS[1], (0.6 - f) / (0.6 - LOW))
	return HEALTH_STOPS[1].lerp(HEALTH_STOPS[2], clampf((LOW - f) / LOW * 2.0, 0.0, 1.0))


## 0..1 heartbeat when health is low, 0 otherwise. Beats faster the lower it gets.
func beat() -> float:
	var f := frac()
	if not health or f >= LOW or value <= 0.0:
		return 0.0
	var rate := lerpf(1.6, 0.8, f / LOW)
	var p := fmod(_time, rate) / rate
	# Two quick thumps per beat, like a heart.
	return maxf(exp(-pow((p - 0.08) * 18.0, 2.0)), 0.6 * exp(-pow((p - 0.28) * 18.0, 2.0)))


func _process(delta: float) -> void:
	_time += delta
	var f := frac()
	if _shown < 0.0:
		_shown = f
		_trail = f
	_shown = move_toward(_shown, f, delta * FILL_IN) if _shown < f else f
	_hold -= delta
	if _hold <= 0.0:
		_trail = move_toward(_trail, f, delta * DRAIN)
	_trail = maxf(_trail, f)
	_flash = maxf(0.0, _flash - delta * 4.0)
	_shake = maxf(0.0, _shake - delta * 3.5)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var f := frac()
	if _shake > 0.0:
		var a := _shake * minf(3.0, h * 0.12)
		draw_set_transform(Vector2(sin(_time * 70.0) * a, cos(_time * 53.0) * a * 0.4))
	_draw_back(w, h)

	var fill := fill_color()
	var thump := beat()
	if thump > 0.0:
		fill = fill.lerp(Color("ff6a52"), thump * 0.35)
	# Lost chunk: pale right after the hit, then ember while it drains.
	if _trail > _shown + 0.001:
		var chunk := Color(UI.BONE, 0.75).lerp(Color(UI.EMBER.darkened(0.2), 0.7), clampf(1.0 - _hold / HOLD, 0.0, 1.0))
		draw_rect(Rect2(w * _shown, 0, w * (_trail - _shown), h), chunk)
	# Heal still filling in: a light ghost ahead of the fill.
	if f > _shown + 0.001:
		draw_rect(Rect2(w * _shown, 0, w * (f - _shown), h), Color(fill.lightened(0.45), 0.55))
	if _shown > 0.0:
		_shade(Rect2(0, 0, w * _shown, h), fill)
		_sheen(w * _shown, h)
		if _flash > 0.0:
			draw_rect(Rect2(0, 0, w * _shown, h), Color(1, 1, 1, _flash * 0.45))
		# Bright leading edge.
		draw_rect(Rect2(w * _shown - 1.0, 0, 1.0, h), Color(fill.lightened(0.5), 0.6))
	for i in range(1, ticks):
		var x := roundf(w * i / ticks)
		draw_rect(Rect2(x, 1, 1, h - 2), Color(0, 0, 0, 0.35))
	_draw_frame(w, h, thump)
	_draw_text(w, h)
	draw_set_transform(Vector2.ZERO)


func _draw_back(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.03, 0.035, 0.78))
	# Inner shadow along the top, so the bar reads as a groove.
	draw_rect(Rect2(0, 0, w, maxf(1.0, h * 0.18)), Color(0, 0, 0, 0.35))


## A flat colour lit from above: light top band, darker bottom.
func _shade(r: Rect2, c: Color) -> void:
	var top := c.lightened(0.18)
	var bottom := c.darkened(0.32)
	var mid := r.position.y + r.size.y * 0.45
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, mid), Vector2(r.position.x, mid)]),
		PackedColorArray([top, top, c, c]))
	draw_polygon(PackedVector2Array([Vector2(r.position.x, mid), Vector2(r.end.x, mid), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([c, c, bottom, bottom]))
	draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(1.0, r.size.y * 0.1))), Color(1, 1, 1, 0.12))


## A slanted band of light sweeping over the fill every few seconds.
func _sheen(end: float, h: float) -> void:
	var period := 5.0
	var t := fmod(_time + get_instance_id() % 7 * 0.6, period) / 1.4
	if t > 1.0:
		return
	var x := lerpf(-h * 2.0, end + h, t)
	var band := h * 1.4
	var pts := PackedVector2Array()
	for q: Vector2 in [Vector2(x, 0), Vector2(x + band, 0), Vector2(x + band - h * 0.6, h), Vector2(x - h * 0.6, h)]:
		pts.append(Vector2(clampf(q.x, 0.0, end), q.y))
	if pts[1].x - pts[0].x > 0.5 or pts[2].x - pts[3].x > 0.5:
		draw_colored_polygon(pts, Color(1, 1, 1, 0.09))


func _draw_frame(w: float, h: float, thump: float) -> void:
	var r := Rect2(0, 0, w, h)
	if thump > 0.0:
		for i in 3:
			draw_rect(r.grow(2.0 + i * 2.0), Color(1.0, 0.2, 0.15, thump * (0.28 - i * 0.08)), false, 2.0)
	if armor < 1:
		draw_rect(r, Color(0, 0, 0, 0.85), false, 1.0)
		if armor == 0:
			draw_rect(r.grow(1.0), Color(UI.LINE, 0.6), false, 1.0)
		return
	var c := ArmorBadge.tint(armor)
	if armor >= 4:
		var glow := 0.5 + 0.5 * sin(_time * 2.4)
		for i in 3:
			draw_rect(r.grow(3.0 + i * 2.0), Color(c, (0.22 - i * 0.06) * (0.6 + 0.4 * glow)), false, 2.0)
	draw_rect(r.grow(2.0), c.darkened(0.25), false, 2.0)
	draw_rect(r.grow(3.0), Color(0, 0, 0, 0.6), false, 1.0)
	draw_rect(r, Color(0, 0, 0, 0.7), false, 1.0)
	draw_rect(Rect2(-2, -2, w + 4, 1), c.lightened(0.35))  # Lit top edge.
	if armor >= 3:
		var s := minf(5.0, h * 0.4)
		for p: Vector2 in [Vector2(-3, -3), Vector2(w + 3 - s, -3), Vector2(-3, h + 3 - s), Vector2(w + 3 - s, h + 3 - s)]:
			draw_rect(Rect2(p, Vector2(s, s)), c.lightened(0.2))
			draw_rect(Rect2(p, Vector2(s, s)), Color(0, 0, 0, 0.7), false, 1.0)


func _draw_text(w: float, h: float) -> void:
	var text := caption
	if show_numbers:
		text = ("%s  " % caption if caption != "" else "") + "%d / %d" % [ceili(value), roundi(max_value)]
	if text == "":
		return
	var font := get_theme_default_font()
	var fs := int(h * 0.62)
	var y := h * 0.5 + font.get_ascent(fs) * 0.5 - font.get_descent(fs) * 0.5
	draw_string_outline(font, Vector2(10, y), text, HORIZONTAL_ALIGNMENT_LEFT, w - 20, fs, 5, Color(0, 0, 0, 0.75))
	draw_string(font, Vector2(10, y), text, HORIZONTAL_ALIGNMENT_LEFT, w - 20, fs, UI.BONE)
