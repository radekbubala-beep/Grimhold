extends "res://tests/raid_ai.gd"
## Run with --headless --fixed-fps 60. No renderer, immortal target.

class PressureArena extends Arena:
	func toast_all(_text: String, _big := false) -> void:
		pass


func _ready() -> void:
	g.free()
	g = PressureArena.new()
	add_child(g)
	var h := Tuning.MAP_HALF
	g.world.nav.region = Rect2i(-h, -h, h * 2, h * 2)
	g.world.nav.update()
	g.structures._spawn(100, "heart", Vector3.ZERO, 0, 1)
	g.structures.heart().hp = 1e9
	for n in [1, 12]:
		seed(423 + n)
		g.night = n
		g.raid.prepare(n)
		g.raid.begin(n, 300.0, "")
		var first := g.raid._next
		var samples := PackedInt64Array()
		var peak := 0
		var last := Time.get_ticks_usec()
		for frame in 18000:
			g.clock = 300.0 - frame / 60.0
			if n == 1 and frame % 900 == 0:
				for enemy: Enemy in g.raid.all.values():
					remove_enemy(enemy)
			g.raid._physics_process(1.0 / 60.0)
			peak = maxi(peak, g.raid.all.size())
			if g.raid.all.is_empty() or peak > Tuning.MAX_ALIVE_ENEMIES:
				push_error("Invalid pressure at frame %d" % frame)
				get_tree().quit(1)
				return
			await get_tree().physics_frame
			var now := Time.get_ticks_usec()
			samples.append(now - last)
			last = now
		samples.sort()
		print("Night ", n, " spawned ", g.raid._next - first, " peak ", peak, " p95 us ", samples[17100], " max us ", samples[-1])
		g.raid.stop()
		for enemy: Enemy in g.raid.all.values():
			remove_enemy(enemy)
	await frames(300)
	get_tree().quit()
