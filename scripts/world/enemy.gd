class_name Enemy
extends CharacterBody3D
## Monster. The host thinks and moves it; clients interpolate snapshots sent by Raid.

const BAR_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float fill = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	ALBEDO = UV.x < fill ? vec3(0.62, 0.14, 0.10) : vec3(0.03);
}
"
const F_SLOW := 1
const F_STUN := 2
const F_BURN := 4
const F_MARK := 8

static var _bar_shader: Shader

var eid := 0
var kind := "ghoul"
var hp := 1.0
var max_hp := 1.0
var power := 1.0
var dead := false
var dummy := false  ## Test range: stands still and cannot die.

# Client side / visuals
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var flags := 0
var _vis := Node3D.new()
var _rig := preload("res://scripts/world/monster_rig.gd").new()
var _mat: StandardMaterial3D
var _eye: StandardMaterial3D
var _bar: MeshInstance3D
var _walk := 0.0
var _last := Vector3.ZERO
var _lunge := 0.0
var _wind_show := 0.0
var _step := Vector3.ZERO
var _recoil := Vector3.ZERO
var _reaction := 0.0

# Host side
var _target: Node3D
var _blocker: Structure
var _revision := -1
var _path: Array[Vector3] = []
var _path_t := 0.0
var _pick_t := 0.0
var _stuck_t := 0.0
var _dodge := Vector3.ZERO
var _dodge_t := 0.0
var _scan_t := 0.0
var _swing_goal: Node3D
var _cd := 0.5
var _wind := 0.0
var _knock := Vector3.ZERO
var _slow_t := 0.0
var _slow := 1.0
var _stun_t := 0.0
var _root_t := 0.0
var _burn_t := 0.0
var _burn := 0.0
var _burn_by := 0
var _burn_tick := 0.0
var _mark_t := 0.0
var _chase_time := 0.0
var _return_time := 0.0
var _aggro: Player
var _aggro_t := 0.0
var _taunted := false


func def() -> Dictionary:
	return Bestiary.DB[kind]


func center() -> Vector3:
	return global_position + Vector3(0, float(def().height) * 0.55, 0)


func setup(id: int, k: String, hp_now: float, power_mult: float) -> void:
	eid = id
	kind = k
	hp = hp_now
	max_hp = hp_now
	power = power_mult
	var d := def()
	collision_layer = Tuning.L_ENEMY
	collision_mask = Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES | Tuning.L_PLAYER
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# The capsule floats above the ground so floors and rubble do not stop anybody.
	var h: float = maxf(d.height - 0.35, d.radius * 2.0)
	Grey.col_capsule(self, d.radius, h, Vector3(0, 0.35 + h * 0.5, 0))
	_build_visual()


func _build_visual() -> void:
	var d := def()
	var r: float = d.radius
	var h: float = d.height
	add_child(_vis)
	_mat = Grey.flat_unique(Color.WHITE)
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_eye = Grey.flat_unique(d.eye, 2.5)
	_vis.add_child(_rig)
	_rig.build(kind, _mat, _eye, eid)
	if _bar_shader == null:
		_bar_shader = Shader.new()
		_bar_shader.code = BAR_CODE
	var bm := ShaderMaterial.new()
	bm.shader = _bar_shader
	var quad := QuadMesh.new()
	quad.size = Vector2(maxf(0.9, r * 2.2), 0.09)
	_bar = Grey.mesh(self, quad, Vector3(0, h + 0.4, 0), bm)
	_bar.visible = false


func show_hp(v: float, push := Vector3.ZERO) -> void:
	hp = v
	_bar.visible = v < max_hp
	(_bar.material_override as ShaderMaterial).set_shader_parameter("fill", clampf(v / max_hp, 0.0, 1.0))
	var strength := clampf(push.length() * 0.12, 0.06, 0.42) * minf(1.0, 0.4 / float(def().radius))
	_recoil = (global_basis.inverse() * push.normalized() if not push.is_zero_approx() else Vector3.BACK) * strength
	_reaction = 0.24


func telegraph() -> void:
	_wind_show = float(def().windup)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if not dead and Game.inst.hostile() and not Devtools.on("freeze"):
			_think(delta)
	else:
		var k := 1.0 - exp(-12.0 * delta)
		global_position = global_position.lerp(net_pos, k)
		rotation.y = lerp_angle(rotation.y, net_yaw, k)
	_animate(delta)


func _animate(delta: float) -> void:
	var moved := minf(global_position.distance_to(_last), float(def().speed)*delta*1.5)
	_last = global_position
	_walk += moved * (3.4 if kind == "stalker" else 4.7 / _rig.scale.y)
	var stunned := bool(flags & F_STUN)
	if stunned:
		_wind_show = 0.0
		_lunge = 0.0
	_lunge = maxf(0.0, _lunge - delta)
	var wind := 0.0
	if _wind_show > 0.0:
		_wind_show = maxf(0.0, _wind_show - delta)
		wind = smoothstep(0.0, 0.78, 1.0 - _wind_show / float(def().windup))
		if kind != "spitter":
			wind *= smoothstep(0.0, 0.12, _wind_show)
		if _wind_show == 0.0:
			_lunge = 0.32
	var hit := smoothstep(0.0, 0.27, _lunge)
	if kind != "spitter" and _wind_show > 0.0:
		hit = 1.0 - smoothstep(0.0, 0.12, _wind_show)
	_eye.emission_energy_multiplier = 2.5 + 4.5*wind
	_rig.pose(delta, _walk, clampf(moved / maxf(.001, delta * float(def().speed)), 0, 1), wind, hit, stunned)
	_reaction = maxf(0.0, _reaction - delta)
	var kick := smoothstep(0.0, 0.19, _reaction) * (1.0 - smoothstep(0.19, 0.24, _reaction))
	# Hips stay planted. Chest takes the impulse, head trails, then settles.
	var lag := sin(PI * clampf((0.225 - _reaction) / 0.225, 0.0, 1.0))
	var bend := Vector3(_recoil.z, 0.0, -_recoil.x)
	_vis.rotation = bend * kick * 0.28
	_rig.joints.chest.rotation += bend * (0.67 * kick - 0.19 * lag)
	_rig.joints.head.rotation.x += bend.x * (0.7 * lag - 0.28 * kick)
	_rig.joints.head.rotation.z = bend.z * lag * 0.45
	var squash := kick * _recoil.length() * 0.095
	_vis.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
	var tint := Color.BLACK
	if flags & F_BURN:
		tint = Color(0.9, 0.3, 0.05)
	elif flags & F_MARK:
		tint = Color(0.8, 0.15, 0.5)
	elif flags & F_STUN:
		tint = Color(0.7, 0.6, 0.15)
	elif flags & F_SLOW:
		tint = Color(0.15, 0.4, 0.7)
	var flash := smoothstep(0.145, 0.23, _reaction) * _recoil.length()
	_mat.emission_enabled = flags != 0 or flash > 0.0
	_mat.emission = tint + Color(0.8, 0.49, 0.27) * flash


# --- Host: status effects ---------------------------------------------------------

func take(amount: float, by: int, push := Vector3.ZERO) -> void:
	if dead:
		return
	if _mark_t > 0.0 and by > 0:
		amount *= 1.5
	if by > 0:
		amount *= Devtools.num("damage", 1.0)
	Devtools.note_damage(amount)
	var visual_push := push
	if dummy:
		push = Vector3.ZERO
	hp -= amount
	if dummy and hp <= 0.0:
		hp = max_hp
	_knock += push * (0.4 / float(def().radius)) * (0.25 if def().get("boss", false) else 1.0)
	var p: Player = Game.inst.players.get(by)
	if p and not _taunted and def().goal != "breaker" and p.global_position.distance_to(global_position) < 18.0:
		_aggro = p
		_aggro_t = 4.0
	if hp <= 0.0:
		dead = true
		Game.inst.raid.kill(self, by)
	else:
		Game.inst.raid.hurt.rpc(eid, hp, roundi(amount), visual_push)


func slow(mult: float, t: float) -> void:
	_slow = mult
	_slow_t = maxf(_slow_t, t)


func stun(t: float) -> void:
	_stun_t = maxf(_stun_t, t * (0.3 if def().get("boss", false) else 1.0))
	_wind = 0.0


func root(t: float) -> void:
	_root_t = maxf(_root_t, t)


func burn(dps: float, t: float, by: int) -> void:
	_burn = dps
	_burn_t = t
	_burn_by = by


func chilled() -> bool:
	return _slow_t > 0.0 or _root_t > 0.0 or _stun_t > 0.0


func burning() -> bool:
	return _burn_t > 0.0


## Takes more damage from every player.
func mark(t: float) -> void:
	_mark_t = t


## A push without damage.
func shove(push: Vector3) -> void:
	if not dummy:
		_knock += push * (0.25 if def().get("boss", false) else 1.0)


func taunt(p: Player, t: float) -> void:
	_aggro = p
	_aggro_t = t
	_taunted = true


func status_flags() -> int:
	return (F_SLOW if _slow_t > 0.0 or _root_t > 0.0 else 0) | (F_STUN if _stun_t > 0.0 else 0) | (F_BURN if _burn_t > 0.0 else 0) | (F_MARK if _mark_t > 0.0 else 0)


# --- Host: brain ------------------------------------------------------------------

func _think(dt: float) -> void:
	flags = status_flags()
	_slow_t -= dt
	_stun_t -= dt
	_root_t -= dt
	_mark_t -= dt
	_cd -= dt
	_aggro_t -= dt
	_return_time -= dt
	if _target is Player and Game.inst.structures.heart():
		_chase_time += dt
		if _chase_time >= (10.0 if def().goal == "hunter" else 6.0):
			_return_time = 7.0
	else:
		_chase_time = 0.0
	_scan_t -= dt
	if _aggro_t <= 0.0:
		_taunted = false
	if _burn_t > 0.0:
		_burn_t -= dt
		_burn_tick -= dt
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			take(_burn * 0.5, _burn_by)
			if dead:
				return
	if _stun_t > 0.0 or dummy:
		_travel(Vector3.ZERO, dt)
		return
	if _wind > 0.0:
		# Commit to the original line. A sidestep can still dodge the blow.
		var step_time := clampf(_wind, 0.0, 0.18) - clampf(_wind - dt, 0.0, 0.18)
		_wind -= dt
		_travel(_step * (step_time / dt), dt)
		if _wind <= 0.0 and is_instance_valid(_swing_goal):
			_strike(_swing_goal)
		return
	_pick_t -= dt
	_path_t -= dt
	_dodge_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(_target) or (_target is Player and not _can_chase(_target)):
		_pick_t = randf_range(0.25, 0.4)
		var chosen := _pick_target()
		if not is_instance_valid(_target) or chosen != _target:
			_target = chosen
			_path_t = 0.0
			_dodge_t = 0.0
	if _target == null:
		return
	var world := Game.inst.world
	if _revision != world.route_revision:
		_path_t = 0.0
	if _path_t <= 0.0:
		_revision = world.route_revision
		_path_t = randf_range(0.25, 0.38) if _target is Player else randf_range(1.2, 1.7)
		var route := world.raid_route(global_position, _target.global_position, def())
		_path = route.points
		_blocker = route.wall
	var goal: Node3D = _blocker if is_instance_valid(_blocker) else _target
	var aim := _aim_point(goal)
	var ranged := kind == "spitter"
	var gap := (aim - global_position) * Vector3(1, 0, 1)
	var close := gap.length() <= float(def().range)
	if ranged:
		_face(aim, dt)
		if gap.length() < 1.2 or (goal is Player and gap.length() < 5.0 and not _shot_direction(goal, Vector3.ZERO).is_zero_approx()):
			var away := -gap.normalized() if not gap.is_zero_approx() else global_basis.z
			for angle: float in [0.0, 0.95, -0.95]:
				var retreat := away.rotated(Vector3.UP, angle)
				if not test_move(global_transform, retreat * 0.75):
					_move(retreat, dt)
					return
	var ready := close and (_shot_direction(goal, Vector3.ZERO) != Vector3.ZERO if ranged else _can_hit(goal))
	if ready and (_cd <= 0.0 or ranged or not goal is Player or gap.length() < 1.1):
		if not ranged:
			_face(aim, dt)
		_travel(Vector3.ZERO, dt)
		if _cd <= 0.0:
			_step = Vector3.ZERO
			if goal is Player and not ranged and not def().get("boss", false):
				_step = gap.normalized() * clampf((gap.length() - 0.85) / 0.18, 0.0, 4.5)
			_swing_goal = goal
			_wind = def().windup
			_cd = def().cd + def().windup
			Game.inst.raid.telegraph.rpc(eid)
		return
	if ranged and close and _dodge_t <= 0.0 and _scan_t <= 0.0:
		_scan_t = 0.35
		var side := gap.normalized().cross(Vector3.UP)
		for distance: float in [1.5, -1.5, 3.0, -3.0, 5.0, -5.0]:
			var offset := side * distance * (1 if eid%2 else -1)
			if (gap-offset).length() <= float(def().range) and not test_move(global_transform, offset) and not _shot_direction(goal, offset).is_zero_approx():
				_dodge = offset.normalized()
				_dodge_t = offset.length() / float(def().speed)
				break
	_walk_to(aim, dt)


func _pick_target() -> Node3D:
	var heart := Game.inst.structures.heart()
	# Siege ranks keep their objective even under direct fire or taunt.
	if heart and (_siege() or _return_time > 0.0):
		return heart
	if _aggro_t > 0.0 and _can_chase(_aggro):
		return _aggro
	var best: Player
	var score := INF
	for p: Player in Game.inst.players.values():
		if not _can_chase(p):
			continue
		var d := p.global_position.distance_to(global_position)
		if p == _target:
			d -= 2.5
		if d < score:
			best = p
			score = d
	var radius := 14.0 if kind in ["ghoul", "spitter"] else 9.0
	if best and (not heart or def().goal == "hunter" or score < radius):
		return best
	return heart


func _siege() -> bool:
	return kind in ["brute", "boss"] or (kind == "ghoul" and eid % 2 == 0)


func _can_chase(p: Player) -> bool:
	if not is_instance_valid(p) or p.downed or p.offline:
		return false
	var heart := Game.inst.structures.heart()
	if heart:
		if _siege() or _return_time > 0.0:
			return false
		var hunter: bool = def().goal == "hunter"
		if p.global_position.distance_to(heart.position) > (24.0 if hunter else 16.0):
			return false
		if p.global_position.distance_to(global_position) > (18.0 if hunter else 14.0):
			return false
	# Melee monsters ignore players standing on top of walls instead of hopping below them.
	return def().get("ranged", false) or p.global_position.y - global_position.y < 1.8


func _aim_point(goal: Node3D) -> Vector3:
	return (goal as Structure).closest_point(global_position) if goal is Structure else goal.global_position


func _can_hit(goal: Node3D) -> bool:
	var aim := _aim_point(goal)
	if absf(aim.y - global_position.y) >= 2.2:
		return false
	var q := PhysicsRayQueryParameters3D.create(center(), aim + Vector3.UP * 0.8, Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == goal


# Use the same muzzle, gravity and collision layers at planning and release.
func _shot_direction(goal: Node3D, offset: Vector3) -> Vector3:
	var origin := center() + offset
	var from := origin + global_basis * Vector3(0.26, 0.36, -0.66)
	var at := goal.global_position + Vector3.UP
	if goal is Structure:
		# Only the foundation of the crystal has a collider.
		at.y = goal.global_position.y + (0.08 if goal.part == "heart" else float(goal.def().size.y)*0.5)
	var arrow: Dictionary = Shots.KINDS.bone_arrow
	var flight := from.distance_to(at) / float(arrow.speed)
	var drop := Vector3.UP * 0.5 * float(arrow.grav) * flight * flight
	var q := PhysicsRayQueryParameters3D.create(origin, from, collision_mask)
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(q).is_empty():
		return Vector3.ZERO
	var direction := (at + drop - from).normalized()
	for i in range(1, 9):
		var t := i / 8.0
		q.from = q.to
		q.to = from.lerp(at, t) + drop * t * (1.0-t)
		var hit := space.intersect_ray(q)
		if hit:
			return direction if hit.collider == goal else Vector3.ZERO
	return Vector3.ZERO


func _face(aim: Vector3, dt: float) -> void:
	var to := aim - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * dt))


func _walk_to(aim: Vector3, dt: float) -> void:
	var flat := Vector3(1, 0, 1)
	while not _path.is_empty() and ((_path[0] - global_position)*flat).length() < 0.38:
		_path.pop_front()
	var next := _path[0] if not _path.is_empty() else aim
	var gap := (aim-global_position)*flat
	if _target is Player and not is_instance_valid(_blocker) and gap.length() < 15.0:
		# Track current position between path updates. Fan out, then close for the swing.
		var lane := (eid%5 - 2) * 0.65 * smoothstep(1.7, 5.0, gap.length()) if kind == "ghoul" else 0.0
		var chase := gap + gap.normalized().cross(Vector3.UP)*lane
		if not test_move(global_transform, chase.limit_length(maxf(0, chase.length()-1.0))):
			next = global_position + chase
	var dir := ((next-global_position)*flat).normalized()
	if _dodge_t > 0.0:
		dir = _dodge
	if kind != "spitter":
		_face(global_position + dir, dt)
	_move(dir, dt)


func _move(dir: Vector3, dt: float) -> void:
	var push := Vector3.ZERO
	for o: Enemy in Game.inst.raid.all.values():
		if o == self or o.dead:
			continue
		var away := (global_position - o.global_position) * Vector3(1, 0, 1)
		var gap := float(def().radius) + float(o.def().radius) + 0.45
		if away.length_squared() < gap * gap:
			var normal := away.normalized() if not away.is_zero_approx() else Vector3.RIGHT.rotated(Vector3.UP, eid*2.4)
			push += normal * (gap - away.length())
	var before := global_position
	var speed := float(def().speed)
	_travel((dir * speed + push * 2.5).limit_length(speed), dt)
	var moved := (global_position-before)*Vector3(1,0,1)
	if moved.dot(dir) < speed * 0.18 * dt and _root_t <= 0.0:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
	if _stuck_t > 0.38:
		_stuck_t = 0.0
		_path_t = 0.0
		_dodge = dir.cross(Vector3.UP) * (1 if eid%2 else -1)
		if test_move(global_transform, _dodge*0.6):
			_dodge = -_dodge
		_dodge_t = 0.45


func _travel(wish: Vector3, dt: float) -> void:
	var mult := 0.0 if _root_t > 0.0 else (_slow if _slow_t > 0.0 else 1.0)
	velocity = wish * mult + _knock
	_knock = _knock.move_toward(Vector3.ZERO, 18.0 * dt)
	if velocity.length_squared() > 0.0001:
		move_and_slide()
	# Follow the ground: capsule floats, feet are snapped by a ray.
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.1, 0), global_position + Vector3(0, -2.0, 0), Tuning.L_WORLD | Tuning.L_BUILD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var ground: float = hit.position.y if hit else 0.0
	global_position.y = move_toward(global_position.y, ground, 7.0 * dt)


func _strike(goal: Node3D = _target) -> void:
	var g := Game.inst
	var dmg: float = float(def().dmg) * power
	var build_dmg: float = dmg * float(def().get("build_mult", 1.0))
	if def().has("aoe"):
		g.fx.play.rpc("ring", global_position, {"r": def().aoe, "c": def().eye, "s": "slam"})
		for p: Player in g.players.values():
			if p.global_position.distance_to(global_position) < float(def().aoe):
				p.hurt(dmg, global_position)
		for s: Structure in g.structures.all.values():
			if s.closest_point(global_position).distance_to(global_position) < float(def().aoe):
				g.structures.damage(s, build_dmg)
		return
	if not is_instance_valid(goal) or (goal is Player and (goal.downed or goal.offline)):
		return
	if goal is Structure and goal.is_open and _revision != g.world.route_revision:
		return
	if def().get("ranged", false):
		var gap := (_aim_point(goal) - global_position) * Vector3(1, 0, 1)
		var direction := _shot_direction(goal, Vector3.ZERO)
		if not direction.is_zero_approx() and gap.length() <= float(def().range):
			g.shots.fire("bone_arrow", center() + global_basis * Vector3(0.26, 0.36, -0.66), direction, -1, dmg)
		return
	if not _can_hit(goal):
		return
	var aim := _aim_point(goal)
	if Vector2(aim.x - global_position.x, aim.z - global_position.z).length() > float(def().range) + 0.6:
		return
	if goal is Player:
		var to := (aim - global_position) * Vector3(1, 0, 1)
		if absf(aim.y - global_position.y) >= 2.2 or (not _step.is_zero_approx() and _step.normalized().dot(to.normalized()) < 0.35):
			return
		(goal as Player).hurt(dmg, global_position, self)
	elif goal is Structure:
		g.structures.damage(goal, build_dmg)
