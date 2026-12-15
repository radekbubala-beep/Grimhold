class_name Fx
extends Node3D
## Throwaway greybox effects. `play` is the networked entry point.

var _traps := {}


@rpc("authority", "call_local", "reliable")
func play(kind: String, pos: Vector3, a: Dictionary) -> void:
	if a.has("s"):
		Sfx.at(a.s, pos)
	match kind:
		"strike":
			scatter(pos, a.normal, Color("f6c888"), false, true)
		"ring":
			ring(pos, a.r, a.c)
		"beam":
			Sfx.at("chain", pos)
			beam(a.points, a.c)
		"rope":
			beam(PackedVector3Array([pos, a.to]), Color("8e7a5c"), 0.6, 0.0)
		"zone":
			if not a.has("quiet"):
				Sfx.at("heal", pos)
			zone(pos, a.r, a.t, a.c)
		"meteor":
			Sfx.at("fireball", pos, 4.0, 0.6, 80.0)
			meteor(pos, a.r, a.t)
		"trap":
			Sfx.at("trap", pos, -8.0, 1.3)
			var n := Node3D.new()
			n.position = pos
			for i in 6:
				var t := Grey.cyl(n, 0.0, 0.06, 0.35, Vector3(cos(i * TAU / 6.0), 0.15, sin(i * TAU / 6.0)) * Vector3(0.45, 1, 0.45), Grey.flat(Color("9a9c9e")), 4)
				t.rotation.y = i
			add_child(n)
			_traps[a.id] = n
		"untrap":
			if _traps.has(a.id):
				Sfx.at("trap", pos)
				_traps[a.id].queue_free()
				_traps.erase(a.id)
				burst(pos, Color("9a9c9e"))


func _torus(r: float, color: Color) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = 0.86
	m.outer_radius = 1.0
	m.rings = 40
	m.ring_segments = 6
	var mat := Grey.flat_unique(Color(color, 0.8), 2.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := Grey.mesh(self, m, Vector3.ZERO, mat)
	mi.scale = Vector3(r, 1.0, r)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func ring(pos: Vector3, r: float, color: Color) -> void:
	var mi := _torus(0.3, color)
	mi.position = Vector3(pos.x, maxf(pos.y, 0.0) + 0.15, pos.z)
	var t := create_tween().set_parallel()
	t.tween_property(mi, "scale", Vector3(r, 0.4, r), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(mi.material_override, "albedo_color:a", 0.0, 0.45)
	t.chain().tween_callback(mi.queue_free)


func zone(pos: Vector3, r: float, seconds: float, color: Color) -> void:
	var mi := _torus(r, color)
	mi.position = Vector3(pos.x, maxf(pos.y, 0.0) + 0.1, pos.z)
	var t := create_tween()
	t.tween_interval(seconds - 0.4)
	t.tween_property(mi.material_override, "albedo_color:a", 0.0, 0.4)
	t.tween_callback(mi.queue_free)


func meteor(pos: Vector3, r: float, seconds: float) -> void:
	zone(pos, r, seconds + 0.4, Color("ff7a2e"))
	var ball := Grey.ball(self, 0.9, pos + Vector3(6, 26, 4), Grey.flat(Color("ff7a2e"), 4.0))
	var t := create_tween()
	t.tween_property(ball, "position", pos, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void:
		Sfx.at("explosion", pos, 4.0, 0.8, 80.0)
		ring(pos, r, Color("ffb35a"))
		burst(pos, Color("ff7a2e"), 16)
		ball.queue_free())


func beam(points: PackedVector3Array, color: Color, seconds := 0.25, glow := 5.0) -> void:
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		if a.distance_to(b) < 0.1:
			continue
		var mi := Grey.box(self, Vector3(0.09, 0.09, a.distance_to(b)), (a + b) * 0.5, Grey.flat(color, glow))
		var dir := (b - a).normalized()
		mi.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		var t := create_tween()
		t.tween_property(mi, "scale", Vector3(0.1, 0.1, 1.0), seconds)
		t.tween_callback(mi.queue_free)


## Short directional chips with a bright core. No light nodes or full-screen flash.
func scatter(pos: Vector3, normal: Vector3, tint: Color, magic: bool, steel := false) -> void:
	var count := 10 if magic else 5
	var axis := normal if not normal.is_zero_approx() else Vector3.UP
	var tangent := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in count:
		var dir := (tangent.rotated(axis, i * 2.4) + axis * (0.25 + 0.28 * (i % 3))).normalized()
		var mat := Grey.flat(tint.lightened(0.42) if i % 3 == 0 else tint, 1.6 if magic else 0.25)
		var r := 0.026 if magic else 0.013
		var shard := Grey.cyl(self, 0.0, r, 4.5 * r, pos, mat, 4)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.basis = Basis(Quaternion(Vector3.UP, dir))
		var duration := 0.15 + 0.045 * (i % 4)
		var distance := (0.43 if magic else 0.22) + (i % 3) * 0.09
		var tween := shard.create_tween().set_parallel()
		tween.tween_property(shard, "position", pos + dir * distance, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(shard, "scale", Vector3.ONE * 0.01, duration)
		tween.chain().tween_callback(shard.queue_free)
	if steel:
		return
	if magic:
		Sfx.at("chain", pos, -9.0, 1.45, 22.0)
	else:
		Sfx.at("chop", pos, -9.0, 1.33, 22.0)


func burst(pos: Vector3, color: Color, count := 8) -> void:
	for i in count:
		var mi := Grey.box(self, Vector3.ONE * 0.12, pos, Grey.flat(color))
		var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * randf_range(0.5, 1.3)
		var t := create_tween().set_parallel()
		t.tween_property(mi, "position", pos + dir, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.4)
		t.chain().tween_callback(mi.queue_free)


func number(pos: Vector3, amount: int) -> void:
	var l := Label3D.new()
	l.text = str(amount)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.font_size = 40
	l.outline_size = 10
	l.modulate = Color("f0e4c8")
	l.position = pos + Vector3(randf_range(-0.3, 0.3), 0.6, randf_range(-0.3, 0.3))
	add_child(l)
	var t := create_tween().set_parallel()
	t.tween_property(l, "position:y", l.position.y + 0.8, 0.6)
	t.tween_property(l, "modulate:a", 0.0, 0.6).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(l.queue_free)
