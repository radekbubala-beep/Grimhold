extends Node
## godot --headless --path . res://tests/monsters.tscn
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _ready() -> void:
	var raid := Raid.new()
	for i in 100:
		raid.prepare(1)
		raid.begin(1, 60.0 + i, "blood" if i%2 else "")
		check(raid._queue.front().kind == "ghoul", "Opening ghoul")
		var archers := 0
		for entry: Dictionary in raid._queue:
			check(entry.kind in ["ghoul", "spitter"], "Unexpected first night species")
			if entry.kind == "spitter":
				archers += 1
		check(archers >= 2, "Missing archers")
	raid.prepare(2)
	raid.begin(2, 120, "")
	check(raid._queue.any(func(entry: Dictionary) -> bool: return entry.kind == "brute"), "Second night breakers")
	for tempo: Dictionary in Tuning.TEMPOS:
		for n in range(1, 21):
			raid.prepare(n)
			raid.begin(n, tempo.night, "blood" if n % 2 else "")
			var count := 0
			var prev := -1.0
			var dirs := {}
			for entry: Dictionary in raid._queue:
				if entry.wave:
					if count > 0:
						check(count in [3, 4, 5, 8, 9, 10, 11], "Wave size")
						check(entry.t - prev > 1.0, "Rest between waves")
					count = 0
					dirs.clear()
				else:
					check(entry.t > prev and entry.t - prev < 0.3, "Grouped arrivals")
				count += 1
				dirs[entry.dir] = true
				prev = entry.t
			check(count >= 8 and count <= 12 and dirs.size() > 1, "Final assault")
			check(not raid.finished(), "Queued enemies keep night active")
	raid._queue.clear()
	check(raid.finished(), "Clear field ends completed raid")
	raid.free()
	for k: String in Bestiary.DB:
		for id: String in [k, k+"_fall"]:
			check(Sfx.CLIPS.has(id) and Sfx._stream("sfx/"+id).get_length() > .25, id)
		var enemy := Enemy.new()
		enemy.process_mode = PROCESS_MODE_DISABLED
		enemy.setup(1,k,10,1)
		add_child(enemy)
		enemy.telegraph()
		for i in 100:
			enemy.position.z -= .04
			enemy._animate(1.0/60)
			for joint: Node3D in enemy._rig.joints.values():
				check(joint.global_transform.is_finite(), "Invalid transform "+k)
			if k == "spitter" and i == 30:
				check(enemy._rig.joints.arrow.visible, "Arrow nocked")
		if k == "spitter":
			check(not enemy._rig.joints.arrow.visible, "Arrow released")
		enemy.telegraph()
		enemy.flags = Enemy.F_STUN
		enemy._animate(.016)
		check(enemy._wind_show == 0.0 and enemy._lunge == 0.0, "Stun cancels attack")
		enemy.free()
	check(Shots.KINDS.bone_arrow.hostile and Sfx._stream("sfx/bone_release").get_length() > .25, "Hostile arrow")
	var shots := Shots.new()
	add_child(shots)
	shots.fire("bone_arrow", Vector3.UP, Vector3.FORWARD, -1, 10.0)
	check(shots.get_child_count() == 1 and shots.get_child(0).by == -1, "Arrow spawned on host")
	shots.free()
	print("160 raids, 5 species, failures = ", failures)
	get_tree().quit(1 if failures else 0)
