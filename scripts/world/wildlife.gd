extends Node3D
## A small, fixed herd independent of the raid. The seed fixes homes and IDs.
## Only the host makes decisions, moves collision bodies and awards loot.
const Rig := preload("res://scripts/world/wildlife_rig.gd")
const Ground := preload("res://scripts/world/ground.gd")
const SNAP := 0.1
const EDGE := Tuning.MAP_HALF - 2.0
const OBSTACLES := Tuning.L_RES | Tuning.L_BUILD | Tuning.L_WORLD
enum { FEED, WATCH, WALK, ALERT, FLEE }

class Animal:
	extends CharacterBody3D
	var id: int
	var boar: bool
	var home: Vector3
	var hp: float
	var due := -1
	var life := 0
	var state := FEED
	var timer := 0.0
	var think := 0.0
	var heading := 0.0
	var speed := 0.0
	var net_pos: Vector3
	var net_yaw: float
	var rig := Rig.new()
	var pose_time := 0.0
	var fall: Tween
	var head := CollisionShape3D.new()

	func center() -> Vector3:
		return position + Vector3.UP * (0.65 if boar else 0.96)

	func setup(index: int, is_boar: bool, p: Vector3, yaw: float) -> void:
		id = index
		boar = is_boar
		home = p
		collision_mask = OBSTACLES | Tuning.L_WILDLIFE
		motion_mode = MOTION_MODE_FLOATING
		Grey.col_box(self, Vector3(1.19, 0.68, 0.58) if boar else Vector3(1.24, 0.61, 0.47), center())
		var sphere := SphereShape3D.new()
		sphere.radius = 0.225 if boar else 0.19
		head.shape = sphere
		add_child(head)
		add_child(rig)
		rig.build(boar, 1.79 * index)
		reset_at(p, yaw)

	func reset_at(p: Vector3, yaw: float) -> void:
		if fall:
			fall.kill()
		rig.transform = Transform3D.IDENTITY
		pose_time = 0.0
		position = p
		rotation.y = yaw
		net_pos = p
		net_yaw = yaw
		heading = yaw
		hp = 32.0 if boar else 24.0
		state = FEED
		speed = 0.0
		think = id * 0.016
		timer = 2.0 + fmod(id * 1.76, 4.0)
		due = -1
		collision_layer = Tuning.L_WILDLIFE
		show()
		pose(0.0)

	func pose(delta: float) -> void:
		rig.animate(delta, speed, state == FEED, state == ALERT or state == FLEE)
		var muzzle := Vector3(0.75, 0.58, 0) if boar else Vector3(0.805, 1.51, 0)
		head.position = rig.get_bone_pose(Rig.Shape.HEAD) * muzzle

	func collapse() -> void:
		collision_layer = 0
		hp = 0.0
		fall = create_tween().set_parallel()
		fall.tween_property(rig, "rotation:x", 1.43, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(rig, "position:y", 0.17, 0.42)
		fall.tween_property(rig, "position:z", -0.5 if boar else -0.82, 0.42)
		fall.chain().tween_property(rig, "position:y", -0.65, 0.54).set_delay(0.45)
		fall.chain().tween_callback(hide)


var herd: Array[Animal] = []
var _rng := RandomNumberGenerator.new()
var _ground: Ground
var _snap := 0.0


func populate(world: World, match_seed: int) -> void:
	_ground = world.get_node("Ground")
	_rng.seed = match_seed ^ 0x572AD
	# Boars root just inside the wood, deer graze in pairs on its open side.
	for i in [0, 1, 3, 4, 6, 7]:
		if i >= world.groves.size():
			continue
		var grove := world.groves[i]
		var boar: bool = i % 3 == 0
		var center := Vector3(grove.x, 0, grove.y)
		var offset := center.normalized() * grove.z * (0.69 if boar else 1.35)
		var anchor := center + offset
		# A grove near a cliff has more room on its valley-facing side.
		if maxf(absf(anchor.x), absf(anchor.z)) > EDGE - 7.0:
			anchor = center - offset
		for j in 2:
			var p := _spot(world, anchor, false)
			if not p.is_finite():
				continue
			var a := Animal.new()
			a.name = "Animal%d" % herd.size()
			a.setup(herd.size(), boar, p, _rng.randf() * TAU)
			add_child(a)
			herd.append(a)
			anchor = p


func _spot(world: World, around: Vector3, returning: bool) -> Vector3:
	for attempt in 60:
		var r := _rng.randf_range(1.6, 4.2 + 0.12 * attempt)
		var p := around + Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * r
		if p.length() < World.START_CLEAR + 2.0:
			continue
		if not world._fits("bush", Vector2(p.x, p.z)):
			continue
		if herd.any(func(a: Animal) -> bool: return a.hp > 0 and a.position.distance_squared_to(p) < 4.0):
			continue
		if returning:
			if Game.inst.structures.any_near(p, 3.5) or _nearest(p, 10.0):
				continue
		p.y = _ground.height_at(p)
		return p
	return Vector3.INF


func _nearest(pos: Vector3, radius: float) -> Player:
	var near: Player
	var best := radius * radius
	for p: Player in Game.inst.players.values():
		if p.downed or p.offline:
			continue
		var d := p.position.distance_squared_to(pos)
		if d < best:
			best = d
			near = p
	return near


func _physics_process(delta: float) -> void:
	var game := Game.inst
	if not game.started or game.phase == Game.Phase.OVER:
		return
	var host := multiplayer.is_server()
	var eye := game.me().position
	var blend := 1.0 - exp(-15.0 * delta)
	for a in herd:
		if a.hp <= 0.0:
			continue
		if host:
			a.think -= delta
			a.timer -= delta
			if a.think <= 0.0:
				_decide(a)
			if a.speed > 0.0 or a.state in [ALERT, WALK, FLEE]:
				_move(a, delta)
		else:
			a.position = a.position.lerp(a.net_pos, blend)
			a.rotation.y = lerp_angle(a.rotation.y, a.net_yaw, blend)
		a.pose_time += delta
		# Thin animation updates gradually, never change the mesh or materials.
		var interval := smoothstep(13.0, 62.0, eye.distance_to(a.position)) * 0.1
		if a.state in [FLEE, ALERT]:
			interval = minf(interval, 1.0 / 30.0)
		if a.pose_time >= interval:
			a.pose(a.pose_time)
			a.pose_time = 0.0
	if not host or not Net.online:
		return
	_snap -= delta
	if _snap <= 0.0:
		_snap += SNAP
		var packet := PackedFloat32Array()
		for a in herd:
			packet.append(a.life)
			packet.append(a.position.x)
			packet.append(a.position.z)
			packet.append(a.rotation.y)
			packet.append(a.state)
			packet.append(a.speed)
			packet.append(a.hp)
		_snapshot.rpc(packet)


func _decide(a: Animal) -> void:
	a.think = 0.16
	var p := _nearest(a.position, 46.0)
	if not p and a.state != FLEE:
		a.state = WATCH if a.id % 3 == 1 else FEED
		a.think = 0.65
		return
	var away := (a.position - p.position).slide(Vector3.UP) if p else Vector3.ZERO
	var wary := p and away.length() < (5.0 if a.boar else 10.0)
	if a.state == FLEE:
		if a.timer > 0.0:
			return
		if wary:
			_escape(a, away)
			return
		a.state = WATCH
		a.timer = _rng.randf_range(1.0, 2.4)
	elif a.state == ALERT:
		if a.timer <= 0.0:
			_escape(a, away)
	elif wary:
		# A boar stands its ground long enough to close the gap on foot.
		a.state = ALERT
		a.heading = atan2(away.z, -away.x)
		a.timer = 1.55 if a.boar else 0.45
	elif a.timer <= 0.0:
		match a.state:
			FEED:
				a.state = WATCH
				a.timer = _rng.randf_range(1.3, 3.6)
			WATCH:
				var aim := a.home - a.position
				a.heading = atan2(-aim.z, aim.x) if aim.length() > 5.0 else a.rotation.y + _rng.randf_range(-1.6, 1.6)
				a.state = WALK
				a.timer = _rng.randf_range(2.2, 5.4)
			WALK:
				a.state = FEED
				a.timer = _rng.randf_range(3.0, 7.0)


func _escape(a: Animal, away: Vector3) -> void:
	a.state = FLEE
	a.timer = _rng.randf_range(1.9, 3.0)
	a.heading = atan2(-away.z, away.x) + _rng.randf_range(-0.45, 0.45)


func _move(a: Animal, delta: float) -> void:
	var running := a.state == FLEE
	var target := (4.25 if a.boar else 8.0) if running else (0.86 if a.state == WALK else 0.0)
	a.rotation.y = rotate_toward(a.rotation.y, a.heading, delta * (6.2 if running else 3.1))
	target *= maxf(0.0, cos(a.heading - a.rotation.y))
	a.speed = move_toward(a.speed, target, delta * 13.0)
	if a.speed <= 0.0:
		return
	var motion := a.basis.x * a.speed * delta
	var next := a.position + motion
	if maxf(absf(next.x), absf(next.z)) > EDGE or next.length() < World.START_CLEAR:
		a.heading = atan2(-next.z, next.x) + (0.0 if next.length() < World.START_CLEAR else PI)
		a.speed = 0.0
		return
	var hit := a.move_and_collide(motion)
	if hit:
		var tangent := hit.get_normal().cross(Vector3.UP).normalized()
		if tangent.dot(motion) < 0:
			tangent = -tangent
		var turn := tangent + hit.get_normal() * 0.55
		a.heading = atan2(-turn.z, turn.x)
		a.speed = 0.0
	a.position.y = _ground.height_at(a.position)


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(packet: PackedFloat32Array) -> void:
	for a in herd:
		var i := 7 * a.id
		# Reliable life transitions own death and respawn even if a snapshot overtakes them.
		if a.hp <= 0.0 or int(packet[i]) != a.life or packet[i + 6] <= 0.0:
			continue
		a.net_pos = Vector3(packet[i + 1], 0, packet[i + 2])
		a.net_pos.y = _ground.height_at(a.net_pos)
		a.net_yaw = packet[i + 3]
		a.state = int(packet[i + 4])
		a.speed = packet[i + 5]
		a.hp = packet[i + 6]


func _clear(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, OBSTACLES)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func melee(player: Player, dir: Vector3, swing: Dictionary, damage: float) -> bool:
	var nearest: Animal
	var limit: float = swing.reach
	for a in herd:
		if a.hp <= 0.0:
			continue
		var to := a.position - player.position
		var d := to.length()
		if d > limit or (d > 0.15 and dir.dot(to.slide(Vector3.UP).normalized()) < float(swing.cone)):
			continue
		if _clear(player.eye(), a.center()):
			nearest = a
			limit = d
	if not nearest:
		return false
	Game.inst.fx.play.rpc("strike", nearest.center() - dir * 0.22, {"normal":-dir})
	hit(nearest, player, damage)
	return true


func blast(pos: Vector3, radius: float, player: Player, damage: float) -> void:
	for a in herd:
		if a.hp > 0 and a.center().distance_to(pos) <= radius and _clear(pos, a.center()):
			hit(a, player, damage)


func hit(a: Animal, player: Player, damage: float) -> void:
	if not multiplayer.is_server() or not player or a.hp <= 0.0 or Game.inst.phase == Game.Phase.OVER:
		return
	a.hp -= damage
	if a.hp > 0:
		_escape(a, a.position - player.position)
		return
	a.due = Game.inst.night + Tuning.REGROW_DAYS
	_fell.rpc(a.id, a.position)
	Game.inst.drops.spawn("rawhide", 2 if a.boar else 3, a.position)
	for other in herd:
		if other.hp > 0 and other.position.distance_squared_to(a.position) < 64.0:
			_escape(other, other.position - a.position)


@rpc("authority", "call_local", "reliable")
func _fell(id: int, pos: Vector3) -> void:
	var a := herd[id]
	a.position = pos
	a.collapse()


func dawn(night: int) -> void:
	for a in herd:
		if a.due < 0 or a.due > night:
			continue
		var p := _spot(Game.inst.world, a.home, true)
		if p.is_finite():
			_return.rpc(a.id, p, _rng.randf() * TAU)


@rpc("authority", "call_local", "reliable")
func _return(id: int, p: Vector3, yaw: float) -> void:
	var a := herd[id]
	a.life += 1
	a.reset_at(p, yaw)
