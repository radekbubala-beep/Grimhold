extends RefCounted

const WOOD := [Color("925031"), Color("d79b59"), Color("efc088"), Color("613823")]
const STONE := [Color("565664"), Color("8b8b94"), Color("b1aca3"), Color("646977")]


static func spawn(parent: Node3D, at: Vector3, normal: Vector3, wood: bool, critical: bool) -> void:
	var origin := parent.to_local(at + normal * 0.025)
	var palette := WOOD if wood else STONE
	var rng := RandomNumberGenerator.new()
	for i in (15 if critical else 9):
		var dust := i % 3 == 0
		var r := rng.randf_range(0.012, 0.031)
		var dir := normal.rotated(Vector3.UP, rng.randf_range(-1.36, 1.36))
		var v := dir * rng.randf_range(0.65, 2.3) + Vector3.UP * rng.randf_range(0.25, 2.2)
		var mi: MeshInstance3D
		var life := rng.randf_range(0.32, 0.57)
		if dust:
			var mat := Grey.flat_unique(Color(palette[2], 0.26))
			mi = Grey.ball(parent, r, origin, mat)
			var puff := mi.create_tween().set_parallel()
			puff.tween_property(mi, "position", origin + v * 0.17, life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			puff.tween_property(mi, "scale", Vector3.ONE * 3.2, life)
			puff.tween_property(mat, "albedo_color:a", 0.0, life)
			puff.chain().tween_callback(mi.queue_free)
		else:
			var length := r * (5.0 if wood else 1.75)
			mi = Grey.cyl(parent, r * 0.29, r, length, origin, Grey.flat(palette[i % 4]), 4 if wood else 5)
			mi.scale.x = 0.26 if wood else 0.86
			mi.rotation = v
			var spin := rng.randf_range(-17.0, 17.0)
			var flight := mi.create_tween()
			flight.tween_method(func(t: float) -> void:
				mi.position = origin + v * t + Vector3.DOWN * 4.9 * t * t
				mi.rotation.x = v.x + t * spin
				mi.rotation.z = v.z + t * 9.0
				mi.visible = mi.position.y > 0.0
			, 0.0, life, life)
			flight.parallel().tween_property(mi, "scale", Vector3.ONE * 0.01, 0.14).set_delay(life - 0.14)
			flight.tween_callback(mi.queue_free)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
