class_name Builder
extends Node3D
## Local hammer mode: placement ghost, joining, repair and dismantling. Empty `part` = repair mode.
## The ghost stands where the crosshair points. Next to other pieces it jumps to the free joint closest to the
## crosshair. Only the player turns it (R or wheel, a quarter turn each); looking around never does.

const AIM := 7.5  ## How far the crosshair reaches.
const JOIN_DIST := Parts.MODULE * 0.6  ## How far from the crosshair a joint may be when aiming at the ground or the air...
const JOIN_DIST_AIMED := 3.0  ## ...and when aiming straight at a piece that has joints.
const STICKY := 0.12  ## Head start of the current joint, so the ghost does not flicker between two.
const QUARTER := PI / 2.0
const FINE := PI / 12.0  ## Wheel step while joining is switched off.
## Opposite corners of a bay can meet one storey up or down.
static var _bay_diagonal := Vector3(Parts.MODULE, Parts.STOREY, Parts.MODULE).length()

var player: Player
var part := "wall"
var status := ""  ## Short line shown by the HUD.
var ok := false
var target: Structure  ## Piece under the crosshair.
var joined := false  ## The ghost is attached to another piece.
var _turn := 0.0  ## Rotation chosen by the player, kept between pieces.
var _yaw := 0.0  ## Rotation of the ghost.
var _ghost: Node3D
var _ghost_part := ""
var _mat := Grey.flat_unique(Color(1, 1, 1, 0.45))
var _cd := 0.0


func _ready() -> void:
	top_level = true
	# top_level keeps the spot where the player spawned; without this the ghost is drawn that far off.
	global_transform = Transform3D.IDENTITY
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## Piece being placed right now ("heart" until the artifact stands, regardless of tool).
func current() -> String:
	var g := Game.inst
	if g.phase == Game.Phase.SETUP:
		# Out of the way while gathering, so that a stray click does not start the first day.
		return "heart" if player.act.prompt_text == "" else ""
	if player.act.tool_name() == "hammer" and (g.phase == Game.Phase.DAY or Devtools.on("build")):
		return part
	return ""


func hammer() -> bool:
	return player.act.tool_name() == "hammer" and Game.inst.phase != Game.Phase.SETUP


func choose(p: String) -> void:
	part = p


func _physics_process(delta: float) -> void:
	_cd -= delta
	status = ""
	target = null
	var g := Game.inst
	var active := player.can_act() and g.started
	var want := current() if active else ""
	_show_ghost(want)
	if not active:
		return
	if hammer():
		if Input.is_action_just_pressed("alt_attack"):
			g.hud.open_build()
			return
		_hammer_target()
	if want == "":
		if hammer():
			status = "Naprawa  ·  LPM uderz w uszkodzony element" if target == null or target.part == "heart" or target.hp >= float(target.def().hp) \
				else "LPM  Napraw (1× %s)" % Items.get_name_of(target.def().cost.keys()[0])
			if Input.is_action_pressed("attack") and _cd <= 0.0:
				_repair()
		return
	_turn_input()
	_place_ghost(want)
	_ghost.visible = _cd <= 0.0
	if _cd > 0.0:
		status = "Następny element za %.1f s" % _cd
		return
	if Input.is_action_just_pressed("attack"):
		_cd = 0.3
		if ok:
			if want != "heart":
				_cd = Parts.build_seconds(want)
				player.view.swing()
				player.swing_fx.rpc()
			g.structures.req_place.rpc_id(1, want, _ghost.global_position, _yaw)
		else:
			g.hud.warn(status)


func _hammer_target() -> void:
	var hit := player.aim_ray(6.0, Tuning.L_BUILD | Tuning.L_WORLD | Tuning.L_RES)
	if hit and hit.collider is Structure:
		target = hit.collider
		if Input.is_action_just_pressed("demolish"):
			Game.inst.structures.req_demolish.rpc_id(1, target.sid)


func _repair() -> void:
	_cd = 0.6
	player.view.swing()
	player.swing_fx.rpc()
	if target and player.spend(5.0):
		Game.inst.structures.req_repair.rpc_id(1, target.sid)


func _show_ghost(p: String) -> void:
	if p == _ghost_part:
		return
	_ghost_part = p
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if p == "":
		return
	_ghost = Node3D.new()
	add_child(_ghost)
	Structure.build_visual(_ghost, p)
	for mi: MeshInstance3D in _ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _turn_input() -> void:
	var step := FINE if Input.is_action_pressed("build_free") else QUARTER
	if Input.is_action_just_pressed("build_rotate"):
		_turn += QUARTER
	elif Input.is_action_just_pressed("tool_next"):
		_turn += step
	elif Input.is_action_just_pressed("tool_prev"):
		_turn -= step
	_turn = wrapf(_turn, -PI, PI)


func _place_ghost(p: String) -> void:
	var g := Game.inst
	var hit := player.aim_ray(AIM, Tuning.L_WORLD | Tuning.L_BUILD)
	var at := _joint(p, hit) if not Input.is_action_pressed("build_free") else []
	joined = not at.is_empty()
	var pos: Vector3 = at[0] if joined else _free_spot(p, hit)
	_yaw = at[1] if joined else _turn
	if p == "spikes" and not joined and not Input.is_action_pressed("build_free"):
		var front := _before_wall(pos, hit)
		if not front.is_empty():
			pos = front[0]
			_yaw = front[1]
	if absf(pos.y) < 0.05:
		pos.y = 0.0
	var xf := Transform3D(Basis(Vector3.UP, _yaw), pos)
	_ghost.global_transform = xf
	var v := g.structures.check(p, xf, player)
	ok = v.ok
	var cost: Dictionary = Parts.DB[p].cost
	if ok and not Devtools.on("build") and not ItemBox.can_pay([player.inv.box], cost):
		ok = false
		v.why = "Brakuje materiałów"
	if not ok:
		status = v.why
	elif p == "heart":
		status = "Tu stanie twierdza · podstawa z miejscem na cztery ściany"
	else:
		status = ("Połączono   ·   " if joined else "") + "Podparcie %d%%" % roundi(v.support * 100.0)
	var c := Color("d24a3c")
	if ok:
		c = Color("7fae5c").lerp(Color("e0a13c"), clampf((1.0 - float(v.support)) * 1.3, 0.0, 1.0))
	_mat.albedo_color = Color(c, 0.45)


## Where an unattached piece stands: exactly under the crosshair.
func _free_spot(p: String, hit: Dictionary) -> Vector3:
	if not hit:
		# Nothing within reach: the spot below the end of the aim ray.
		var end := player.eye() + player.aim_dir() * AIM
		var q := PhysicsRayQueryParameters3D.create(end, end + Vector3.DOWN * 40.0, Tuning.L_WORLD | Tuning.L_BUILD)
		var below := get_world_3d().direct_space_state.intersect_ray(q)
		return below.position if below else Vector3(end.x, 0, end.z)
	var size: Vector3 = Parts.DB[p].size
	var n: Vector3 = hit.normal
	if n.y > 0.5 or Parts.DB[p].cat == 0:
		return hit.position
	if n.y < -0.5:
		return hit.position + Vector3.DOWN * size.y
	# Furniture aimed at a side face stands in front of it, not halfway inside.
	var side := (Basis(Vector3.UP, _turn).inverse() * n).abs()
	return hit.position + n * (side.x * size.x + side.z * size.z) * 0.5


## Spikes aimed at a wall, or at the ground right by it: [position, yaw] in front of
## that wall and along it, or [].
func _before_wall(pos: Vector3, hit: Dictionary) -> Array:
	var structures := Game.inst.structures
	var size: Vector3 = Parts.DB["spikes"].size
	var wall: Structure = null
	var aimed := hit.get("collider") as Structure
	if aimed and aimed.def().get("snap", "") == "wall" and absf(hit.normal.y) < 0.5:
		wall = aimed
	elif not aimed or aimed.def().get("snap", "") == "floor":
		var xf := Transform3D(Basis(Vector3.UP, _turn), pos)
		var best := INF
		for s: Structure in structures.touching(xf, size, size):
			var d := s.closest_point(pos).distance_to(pos)
			if s.def().get("snap", "") == "wall" and d < best:
				best = d
				wall = s
	if wall == null:
		return []
	var l := wall.to_local(pos)
	var eye := wall.to_local(player.eye())
	l.z = (1.0 if eye.z >= 0.0 else -1.0) * (wall.def().size.z * 0.5 + size.z * 0.5 + 0.02)
	var out := wall.to_global(l)
	# Down to whatever the wall stands on.
	var from := out + Vector3.UP * 0.3
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, Tuning.L_WORLD | Tuning.L_BUILD)
	var below := get_world_3d().direct_space_state.intersect_ray(q)
	if below:
		out.y = below.position.y
	return [out, wall.rotation.y]


## Keep the rise and run fixed while the crosshair controls the lateral offset.
func _stair_joint(s: Structure, point: Vector3, quarters: float) -> Array:
	var half := Parts.MODULE * 0.5
	var width: float = Parts.DB.stairs.size.x * 0.5
	var yaw := s.rotation.y - snappedf(s.rotation.y, QUARTER) + quarters
	var local := s.to_local(point)
	if s.def().get("snap") == "floor":
		var drop := 0.0
		if s.position.y >= Parts.STOREY - 0.05 and maxf(absf(local.x), absf(local.z)) > half - 0.2:
			# The top tread lands on the edge being pointed at.
			yaw = s.rotation.y + snappedf(atan2(local.x, local.z), QUARTER)
			drop = Parts.STOREY
		var axis := Basis(Vector3.UP, yaw)
		var slide := (point - s.global_position).dot(axis.x)
		slide = 0.0 if absf(slide) < 0.05 else clampf(slide, width - half, half - width)
		# Leave room for a parallel wall on either side of the run.
		var center := s.global_position + axis * Vector3(0, -drop, Parts.MODULE if drop > 0.0 else 0.0)
		var bay := Vector3(Parts.MODULE, Parts.STOREY, Parts.MODULE)
		for wall: Structure in Game.inst.structures.touching(Transform3D(axis, center), bay, bay):
			if wall.def().get("snap") != "wall" or absf(wall.basis.z.dot(axis.x)) < 0.999:
				continue
			if wall.position.y >= center.y + Parts.STOREY - 0.01 or wall.position.y + wall.def().size.y <= center.y + 0.01:
				continue
			var distance := (wall.position - center).dot(axis.x)
			var limit: float = absf(distance) - width - wall.def().size.z * 0.5 - 0.035
			if limit >= 0.0 and slide * signf(distance) > limit:
				slide = signf(distance) * limit
		return [center + axis.x * slide, yaw]
	if s.def().get("snap") == "wall":
		var face := 1.0 if s.to_local(player.eye()).z >= 0.0 else -1.0
		var along := s.rotation.y + QUARTER
		if posmod(roundi(quarters / QUARTER), 2) == 1:
			along += PI
		var clearance: float = width + s.def().size.z * 0.5 + 0.035
		return [s.to_global(Vector3(0, 0, face * clearance)), along]
	return []


## Free joint closest to the crosshair as [position, yaw], or [] when there is none nearby.
## Two pieces join when one of their snap points meets and they share the same right-angled grid.
func _joint(p: String, hit: Dictionary) -> Array:
	var mine := Parts.snaps(p)
	if mine.is_empty():
		return []
	var structures := Game.inst.structures
	var eye := player.eye()
	var end: Vector3 = hit.position if hit else eye + player.aim_dir() * AIM
	var height := Vector3(0, Parts.DB[p].size.y, 0)
	var quarters := floorf(_turn / QUARTER + 0.5) * QUARTER
	var aimed := hit.get("collider") as Structure
	if p == "stairs" and hit:
		return _stair_joint(aimed, end, quarters) if aimed else []
	if aimed and aimed.part == "heart" and Parts.DB[p].get("snap") == "wall":
		var local := aimed.to_local(end)
		var side := snappedf(atan2(local.x, local.z), QUARTER)
		var pos := aimed.to_global(Vector3(0, 0, Parts.MODULE * 0.5).rotated(Vector3.UP, side))
		var yaw := aimed.rotation.y + side
		if not structures.taken(p, Transform3D(Basis(Vector3.UP, yaw), pos)):
			return [pos, yaw]
		return []
	if aimed and p == "gable" and aimed.part == "roof":
		# The tall end of the triangle (+X) points up the pitch (-Z).
		var side := 1.0 if aimed.to_local(end).x >= 0 else -1.0
		return [aimed.to_global(Vector3.RIGHT * side * Parts.MODULE * 0.5), aimed.rotation.y + QUARTER]
	if aimed and p == "half_wall" and aimed.part == "spire":
		var local := aimed.to_local(end)
		var angle := snappedf(atan2(local.x, local.z), QUARTER)
		var below := Vector3(0, -Parts.RISE, Parts.MODULE * 0.5).rotated(Vector3.UP, angle)
		return [aimed.to_global(below), aimed.rotation.y + angle]
	if p == "ladder" and aimed:
		var local_hit := aimed.to_local(end)
		var offset := Parts.LADDER_OFFSET
		if aimed.def().get("snap") == "wall" and aimed.def().size.y == Parts.STOREY:
			var side := 1.0 if aimed.to_local(eye).z >= 0.0 else -1.0
			return [aimed.to_global(Vector3(0, 0, side * offset)), aimed.rotation.y + (PI if side < 0 else 0.0)]
		if aimed.def().get("snap") == "floor":
			var angle := snappedf(atan2(local_hit.x, local_hit.z), QUARTER)
			var drop := Parts.STOREY if aimed.position.y >= Parts.STOREY - 0.05 else 0.0
			var foot := Vector3(0, -drop, Parts.MODULE * 0.5 + offset).rotated(Vector3.UP, angle)
			return [aimed.to_global(foot), aimed.rotation.y + angle]
	var direct := aimed != null and not Parts.snaps(aimed.part).is_empty() and (p == "spikes") == (aimed.part == "spikes")
	var best := JOIN_DIST_AIMED if direct else JOIN_DIST
	var out := []
	for s: Structure in structures.all.values():
		# A nearby off-grid structure must not steal a joint from the piece under the cursor.
		if direct and s != aimed:
			continue
		# Spikes only join other spikes; next to a wall they stand in front of it.
		if (p == "spikes") != (s.part == "spikes"):
			continue
		var theirs := Parts.snaps(s.part)
		if theirs.is_empty() or Geometry3D.get_closest_point_to_segment(s.position, eye, end).distance_to(s.position) > best + _bay_diagonal:
			continue
		# The neighbour sets the grid, the player picks one of its four directions.
		var grid := s.rotation.y - floorf(s.rotation.y / QUARTER + 0.49) * QUARTER
		var yaw := grid + quarters
		var turned := Basis(Vector3.UP, yaw)
		if s == aimed and s.part == "ladder" and Parts.DB[p].get("snap") == "floor":
			var landing := s.to_global(Vector3(0, Parts.STOREY, -Parts.LADDER_OFFSET - Parts.MODULE * 0.5))
			if not structures.taken(p, Transform3D(turned, landing)):
				return [landing, yaw]
		for a: Vector3 in theirs:
			for b: Vector3 in mine:
				var pos := s.position + s.basis * a - turned * b
				if pos.y < -0.1:
					continue
				var score := _aim_error(eye, end, not hit.is_empty(), pos, pos + height)
				if joined and pos.distance_to(_ghost.global_position) < 0.1:
					score -= STICKY
				if s.part == "heart" and Parts.DB[p].get("snap") == "floor" and pos.distance_to(s.position) < 0.1:
					continue
				if score < best and not structures.taken(p, Transform3D(turned, pos)):
					best = score
					out = [pos, yaw]
	return out


## How far the crosshair misses a piece standing between `foot` and `top`, in metres.
func _aim_error(eye: Vector3, end: Vector3, solid: bool, foot: Vector3, top: Vector3) -> float:
	var near := Geometry3D.get_closest_points_between_segments(eye, end, foot, top)
	var miss := near[0].distance_to(near[1])
	if not solid:
		# Aiming at the sky: whatever the line of sight crosses first.
		return miss + 0.1 * eye.distance_to(near[0])
	# The surface under the crosshair matters most, the line of sight settles close calls.
	return 0.6 * end.distance_to(Geometry3D.get_closest_point_to_segment(end, foot, top)) + 0.4 * miss
