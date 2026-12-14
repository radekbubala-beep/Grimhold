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
var _blocker_t := 0.0
var _path: Array[Vector3] = []
var _path_t := 0.0
var _pick_t := 0.0
var _stuck_t := 0.0
var _ghost_t := 0.0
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
	_mat = Grey.flat_unique(d.color)
	_eye = Grey.flat_unique(d.eye, 2.5)
	var dark := Grey.flat(Color(d.color).darkened(0.4))
	match kind:
		"stalker":
			var body := Grey.capsule(_vis, r, 1.4, Vector3(0, 0.6, 0), _mat)
			body.rotation.x = PI * 0.5
			Grey.box(_vis, Vector3(0.36, 0.34, 0.5), Vector3(0, 0.85, -0.75), _mat)
			for x: float in [-0.25, 0.25]:
				for z: float in [-0.4, 0.45]:
					Grey.cyl(_vis, 0.07, 0.04, 0.6, Vector3(x, 0.3, z), dark, 5)
				Grey.cyl(_vis, 0.0, 0.08, 0.3, Vector3(x * 0.5, 1.1, -0.65), dark, 4)
			_eyes(0.1, 0.9, -1.0, 0.05)
		"spitter":
			Grey.ball(_vis, 0.5, Vector3(0, 0.6, 0.1), _mat)
			Grey.cyl(_vis, 0.18, 0.3, 0.6, Vector3(0, 1.15, -0.05), dark)
			Grey.ball(_vis, 0.27, Vector3(0, 1.4, -0.12), _mat)
			Grey.ball(_vis, 0.17, Vector3(0, 0.95, -0.35), _eye)
			_eyes(0.1, 1.45, -0.36, 0.05)
		_:
			Grey.capsule(_vis, r, h * 0.82, Vector3(0, h * 0.45, 0), _mat)
			Grey.ball(_vis, r * 0.62, Vector3(0, h * 0.9, -r * 0.35), _mat)
			for x: float in [-1.0, 1.0]:
				var arm := Grey.capsule(_vis, r * 0.28, h * 0.55, Vector3(x * r * 1.15, h * 0.5, -r * 0.5), dark)
				arm.rotation.x = 0.7
				if kind != "ghoul":
					var horn := Grey.cyl(_vis, 0.0, r * 0.2, h * 0.28, Vector3(x * r * 0.5, h * 1.02, -r * 0.3), dark, 5)
					horn.rotation.z = -x * 0.6
			_eyes(r * 0.25, h * 0.92, -r * 0.92, r * 0.13)
			if kind == "boss":
				Grey.ball(_vis, 0.35, Vector3(0, h * 0.55, -r * 0.85), _eye)
	if _bar_shader == null:
		_bar_shader = Shader.new()
		_bar_shader.code = BAR_CODE
	var bm := ShaderMaterial.new()
	bm.shader = _bar_shader
	var quad := QuadMesh.new()
	quad.size = Vector2(maxf(0.9, r * 2.2), 0.09)
	_bar = Grey.mesh(self, quad, Vector3(0, h + 0.4, 0), bm)
	_bar.visible = false


func _eyes(x: float, y: float, z: float, r: float) -> void:
	Grey.ball(_vis, r, Vector3(-x, y, z), _eye)
	Grey.ball(_vis, r, Vector3(x, y, z), _eye)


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
	var moved := global_position.distance_to(_last)
	_last = global_position
	_walk += moved * 3.2 / maxf(0.6, float(def().radius) * 1.6)
	var lean := 0.0
	if flags & F_STUN:
		_wind_show = 0.0
		_lunge = 0.0
		lean = -0.32
	if _wind_show > 0.0:
		_wind_show -= delta
		lean = 0.44 * smoothstep(0.0, 0.55, 1.0 - _wind_show / float(def().windup)) - 0.85 * (1.0 - smoothstep(0.0, 0.1, _wind_show))
		_eye.emission_energy_multiplier = 7.0
		if _wind_show <= 0.0:
			_lunge = 0.2
	else:
		_eye.emission_energy_multiplier = 2.5
	if _lunge > 0.0:
		_lunge -= delta
		lean = -0.6
	_reaction = maxf(0.0, _reaction - delta)
	var kick := smoothstep(0.0, 0.19, _reaction) * (1.0 - smoothstep(0.19, 0.24, _reaction))
	_vis.rotation.x = lerpf(_vis.rotation.x, lean + kick * _recoil.z, 1.0 - exp(-26.0 * delta))
	_vis.rotation.z = sin(_walk) * 0.08 - kick * _recoil.x
	var squash := kick * _recoil.length() * 0.22
	_vis.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
	_vis.position.y = absf(sin(_walk)) * 0.08
	var tint := Color.BLACK
	if flags & F_BURN:
		tint = Color(0.9, 0.3, 0.05)
	elif flags & F_MARK:
		tint = Color(0.8, 0.15, 0.5)
	elif flags & F_STUN:
		tint = Color(0.7, 0.6, 0.15)
	elif flags & F_SLOW:
		tint = Color(0.15, 0.4, 0.7)
	_mat.emission_enabled = flags != 0
	_mat.emission = tint


# --- Host: status effects ---------------------------------------------------------

func take(amount: float, by: int, push := Vector3.ZERO) -> void:
	if dead:
		return
	if _mark_t > 0.0 and by > 0:
		amount *= 1.5
	if by > 0:
		amount *= Devtools.num("damage", 1.0)
	Devtools.note_damage(amount)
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
		Game.inst.raid.hurt.rpc(eid, hp, roundi(amount), push)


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
	_blocker_t -= dt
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
		if _wind <= 0.0:
			_strike()
		return
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(_target):
		_pick_t = randf_range(0.35, 0.5)
		_target = _pick_target()
	if _blocker_t <= 0.0 or not is_instance_valid(_blocker) or not Game.inst.structures.all.has(_blocker.sid):
		_blocker = null
	var goal: Node3D = _blocker if _blocker else _target
	if goal == null:
		return
	var aim := _aim_point(goal)
	if _reaches(aim):
		_face(aim, dt)
		_travel(Vector3.ZERO, dt)
		if _cd <= 0.0:
			_step = Vector3.ZERO
			if goal is Player and not def().get("ranged", false) and not def().get("boss", false):
				var gap := (aim - global_position) * Vector3(1, 0, 1)
				_step = gap.normalized() * clampf((gap.length() - 0.85) / 0.18, 0.0, 4.5)
			_wind = def().windup
			_cd = def().cd + def().windup
			Game.inst.raid.telegraph.rpc(eid)
		return
	_walk_to(aim, dt)


func _pick_target() -> Node3D:
	var heart := Game.inst.structures.heart()
	if _aggro_t > 0.0 and _can_chase(_aggro):
		return _aggro
	var best: Player = null
	var best_d := 1e9
	for p: Player in Game.inst.players.values():
		var d := p.global_position.distance_to(global_position)
		if d < best_d and _can_chase(p):
			best = p
			best_d = d
	match str(def().goal):
		"hunter":
			if best:
				return best
		"breaker":
			var wall: Structure = null
			var wall_d := 30.0
			for s: Structure in Game.inst.structures.all.values():
				var d := s.position.distance_to(global_position)
				if d < wall_d and s.part != "heart" and s.position.y < 1.5 and (s.blocks() or s.def().has("station")):
					wall = s
					wall_d = d
			if wall:
				return wall
		_:
			if best_d < 9.0:
				return best
	return heart


func _can_chase(p: Player) -> bool:
	if not is_instance_valid(p) or p.downed or p.offline:
		return false
	# Melee monsters ignore players standing on top of walls instead of hopping below them.
	return def().get("ranged", false) or p.global_position.y - global_position.y < 1.8


func _aim_point(goal: Node3D) -> Vector3:
	return (goal as Structure).closest_point(global_position) if goal is Structure else goal.global_position


func _reaches(aim: Vector3) -> bool:
	var flat := Vector2(aim.x - global_position.x, aim.z - global_position.z).length()
	if flat > float(def().range):
		return false
	if not def().get("ranged", false):
		return absf(aim.y - global_position.y) < 2.2
	# Shooters walk on until no tree or rock stands in the way (walls they simply shoot at).
	var q := PhysicsRayQueryParameters3D.create(center(), aim + Vector3(0, 1.0, 0), Tuning.L_WORLD | Tuning.L_RES)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _face(aim: Vector3, dt: float) -> void:
	var to := aim - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * dt))


func _walk_to(aim: Vector3, dt: float) -> void:
	_path_t -= dt
	if _path_t <= 0.0:
		_path_t = randf_range(0.9, 1.3)
		_path = Game.inst.world.path(global_position, aim)
	while not _path.is_empty() and Vector2(_path[0].x - global_position.x, _path[0].z - global_position.z).length() < 0.6:
		_path.remove_at(0)
	var next: Vector3 = _path[0] if not _path.is_empty() else aim
	_face(next, dt)
	var dir := (next - global_position) * Vector3(1, 0, 1)
	dir = dir.normalized()
	var push := Vector3.ZERO
	for o: Enemy in Game.inst.raid.all.values():
		if o != self:
			var away := (global_position - o.global_position) * Vector3(1, 0, 1)
			var gap: float = float(def().radius) + float(o.def().radius) + 0.25
			if away.length_squared() < gap * gap:
				push += away.normalized() * (gap - away.length())
	var before := global_position
	_travel(dir * float(def().speed) + push * 2.5, dt)
	_unstick(before, dt)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is Structure and c.get_normal().dot(dir) < -0.25:
			_blocker = c.get_collider()
			_blocker_t = 1.5


## Held up by a rock, a tree or a ruin: pass through it, so that a night can always end.
func _unstick(before: Vector3, dt: float) -> void:
	_ghost_t -= dt
	var moved := (global_position - before) * Vector3(1, 0, 1)
	if moved.length() < float(def().speed) * 0.2 * dt and _blocker == null and _root_t <= 0.0:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
	if _stuck_t > 1.0:
		_stuck_t = 0.0
		_ghost_t = 1.5
	var solid := Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES | Tuning.L_PLAYER
	collision_mask = solid & ~(Tuning.L_WORLD | Tuning.L_RES) if _ghost_t > 0.0 else solid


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


func _strike() -> void:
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
	var goal: Node3D = _blocker if is_instance_valid(_blocker) and _blocker_t > -1.0 else _target
	if not is_instance_valid(goal):
		return
	if def().get("ranged", false):
		var from := center() + global_basis * Vector3(0, 0.2, -0.6)
		var tall: float = (goal as Structure).def().size.y if goal is Structure else 2.0
		var at := goal.global_position + Vector3(0, tall * 0.5, 0)
		# Aim above the target by as much as the arc drops on the way.
		var spit: Dictionary = Shots.KINDS.spit
		at.y += 0.5 * float(spit.grav) * pow(from.distance_to(at) / float(spit.speed), 2.0)
		g.shots.fire("spit", from, (at - from).normalized(), -1, dmg)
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
