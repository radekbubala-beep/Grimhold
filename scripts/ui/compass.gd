class_name Compass
extends Control
## Heading strip with the artifact, team mates and the last monsters of a raid. North is -Z.

const HALF_FOV := deg_to_rad(80.0)
const NAMES := {0: "Pn", 45: "", 90: "Wsch", 135: "", 180: "Pd", 225: "", 270: "Zach", 315: ""}


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var g := Game.inst
	if g == null or g.me() == null:
		return
	var me := g.me()
	var base := size.y - 8.0
	for i in 2:
		var x0 := size.x * 0.5
		var x1 := 0.0 if i == 0 else size.x
		draw_polyline_colors([Vector2(x0, base), Vector2(x1, base)], [Color(UI.BONE, 0.7), Color(UI.BONE, 0.0)], 1.5)
	var font := get_theme_default_font()
	for deg in range(0, 360, 15):
		var x := _x(deg_to_rad(deg), me.yaw)
		if x < 0.0:
			continue
		var a := _fade(x)
		var t: String = NAMES.get(deg, "")
		draw_line(Vector2(x, base), Vector2(x, base - (8.0 if deg % 45 == 0 else 4.0)), Color(UI.BONE, 0.6 * a), 1.5)
		if t != "":
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string_outline(font, Vector2(x - w * 0.5, base - 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.7 * a))
			draw_string(font, Vector2(x - w * 0.5, base - 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(UI.BONE, a))
	if g.phase == Game.Phase.NIGHT and g.raid.left() <= 5:
		for e: Enemy in g.raid.all.values():
			_mark(me, e.global_position, UI.BLOOD, 5.0)
	for p: Player in g.players.values():
		if p != me:
			_mark(me, p.global_position, p.info().color.lightened(0.2), 5.0)
	var h := g.structures.heart()
	if h:
		_mark(me, h.global_position, UI.CURSE, 8.0)


func _x(bearing: float, yaw: float) -> float:
	var rel := wrapf(bearing + yaw, -PI, PI)
	if absf(rel) > HALF_FOV:
		return -1.0
	return size.x * 0.5 * (1.0 + rel / HALF_FOV)


func _fade(x: float) -> float:
	return 1.0 - pow(absf(x / size.x * 2.0 - 1.0), 2.0)


func _mark(me: Player, pos: Vector3, c: Color, r: float) -> void:
	var d := pos - me.global_position
	if Vector2(d.x, d.z).length() < 1.0:
		return
	var x := _x(atan2(d.x, -d.z), me.yaw)
	if x < 0.0:
		return
	var y := size.y - 8.0
	draw_colored_polygon([Vector2(x, y - r), Vector2(x + r, y), Vector2(x, y + r), Vector2(x - r, y)], Color(c, maxf(0.4, _fade(x))))
