class_name Structures
extends Node3D
## Building: placement rules, Valheim-like support, chests, damage. Server validates, all peers mirror.

const Placement := preload("res://scripts/world/placement.gd")
const TOUCH := Vector3.ONE * 0.12  ## How far apart two pieces may be and still hold each other.

const WRATH_COST := 3
const TAR_FIRE := 7.0  ## Seconds tar burns...
const TAR_WEAR := 34.0  ## ...the health it loses each time...
const TAR_REST := 4.0  ## ...and how long it cannot catch fire again.

var all := {}  ## sid -> Structure
var boxes := {}  ## sid -> ItemBox (chests; mirrored on clients for crafting)
var _next := 1
var build_lock := {}  ## pid -> seconds until the next placement
var production := {}  ## positive station sid or negative owner pid for hand crafting
const QUEUE_LIMIT := 16


# --- Rules (run on both sides) -------------------------------------------------

func _no(why: String, support := 1.0) -> Dictionary:
	return {"ok": false, "why": why, "support": support}


## Returns {ok, why, support}. `who` may be null (no reach check).
func check(part: String, xf: Transform3D, who: Player = null) -> Dictionary:
	var d: Dictionary = Parts.DB[part]
	var size: Vector3 = d.size
	var g := Game.inst
	if part == "heart":
		if g.phase != Game.Phase.SETUP:
			return _no("Artefakt już został umieszczony")
		# Reserve a whole bay plus the thickest wall and check the ground at its corners.
		var bay := Vector3(Parts.MODULE + 0.4, Parts.STOREY, Parts.MODULE + 0.4)
		if absf(xf.origin.x) > Tuning.MAP_HALF - 4.0 - bay.x * 0.5 or absf(xf.origin.z) > Tuning.MAP_HALF - 4.0 - bay.z * 0.5:
			return _no("Zostaw miejsce na cztery ściany")
		if not query(xf, bay, bay, Tuning.L_RES | Tuning.L_PLAYER, 1).is_empty():
			return _no("Zostaw miejsce na cztery ściany")
		var ground := g.world.get_node("Ground")
		for x: float in [-1, 0, 1]:
			for z: float in [-1, 0, 1]:
				var point := xf * Vector3(x * bay.x * 0.5, 0, z * bay.z * 0.5)
				var gap: float = point.y - ground.height_at(point)
				if gap < -0.035 or gap > 0.055:
					return _no("Pod sercem i ścianami potrzebny jest równy teren")
	elif g.phase == Game.Phase.SETUP:
		return _no("Najpierw umieść artefakt")
	elif g.phase != Game.Phase.DAY and not Devtools.on("build"):
		return _no("Nocą można tylko naprawiać")
	var edge := Tuning.MAP_HALF - 4.0
	if absf(xf.origin.x) > edge or absf(xf.origin.z) > edge or xf.origin.y < -0.5:
		return _no("Poza obszarem budowy")
	if who and who.global_position.distance_to(xf.origin) > 9.0:
		return _no("Za daleko")
	if not query(xf, size, size - TOUCH, Tuning.L_RES | Tuning.L_PLAYER, 1).is_empty():
		return _no("Coś stoi na drodze")
	if taken(part, xf):
		return _no("Tu już coś stoi")
	var near := []
	for s: Structure in all.values():
		if s.position.distance_squared_to(xf.origin) > 25.0:
			continue
		var why := Placement.conflict(part, xf, s)
		if not why.is_empty():
			return _no(why)
		if Placement.adjacent(part, xf, s):
			near.append(s)
	var sup := 1.0 if Placement.grounded(part, xf) else Placement.support(part, xf, near)
	if sup <= 0.01:
		return _no("Brak podparcia pod podstawą", 0.0)
	return {"ok": true, "why": "", "support": sup}


## A piece of the same kind already stands exactly there.
func taken(part: String, xf: Transform3D) -> bool:
	for s: Structure in all.values():
		if s.position.distance_to(xf.origin) < 0.2 and _same_spot(part, s, xf):
			return true
	return false


func _same_spot(part: String, s: Structure, xf: Transform3D) -> bool:
	var mine: String = Parts.DB[part].get("snap", part)
	if part in ["roof", "spire", "floor", "flat_roof"] and s.part in ["roof", "spire", "floor", "flat_roof"]:
		return true
	if mine != s.def().get("snap", s.part):
		return false
	if mine != "wall":
		return true
	return absf(wrapf(s.rotation.y - xf.basis.get_euler().y, -0.3, PI - 0.3)) < 0.3


static func loss(part: String, y: float, support_y: float) -> float:
	if y - support_y > 0.9:
		return 0.15
	return 0.3 if Parts.DB[part].size.y < 0.5 else 0.25


func touching(xf: Transform3D, size: Vector3, box: Vector3) -> Array:
	var out := []
	for h: Dictionary in query(xf, size, box, Tuning.L_BUILD, 32):
		if h.collider is Structure and h.collider not in out and all.has(h.collider.sid):
			out.append(h.collider)
	return out


## Overlap test with a box of dimensions `box`, centred on a piece of dimensions `size` standing at xf.
func query(xf: Transform3D, size: Vector3, box: Vector3, mask: int, limit: int) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.max(Vector3.ONE * 0.05)
	q.shape = shape
	q.transform = xf.translated_local(Vector3(0, maxf(size.y * 0.5, 0.08), 0))
	q.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_shape(q, limit)


func any_near(p: Vector3, r: float) -> bool:
	for s: Structure in all.values():
		if s.position.distance_to(p) < r:
			return true
	return false


func heart() -> Structure:
	for s: Structure in all.values():
		if s.part == "heart":
			return s
	return null


# --- Requests -------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func req_place(part: String, pos: Vector3, yaw: float) -> void:
	if not multiplayer.is_server():
		return
	var p := Game.inst.sender_player()
	if p == null or p.downed or not Parts.DB.has(part):
		return
	if build_lock.has(p.pid) or not pos.is_finite() or not is_finite(yaw):
		return
	var verdict := check(part, Transform3D(Basis(Vector3.UP, yaw), pos), p)
	if not verdict.ok:
		Game.inst.toast_to(p.pid, verdict.why)
		return
	if not Parts.known(part, p):
		return
	if part != "heart" and not p.inv.has_tool("hammer"):
		Game.inst.toast_to(p.pid, "Potrzebny młotek")
		return
	var cost: Dictionary = Parts.DB[part].cost
	if Devtools.on("build"):
		cost = {}
	if not ItemBox.can_pay([p.inv.box], cost):
		Game.inst.toast_to(p.pid, "Brakuje materiałów")
		return
	if part != "heart":
		build_lock[p.pid] = Parts.build_seconds(part)
	ItemBox.pay([p.inv.box], cost)
	p.inv.push()
	place(part, pos, yaw, verdict.support)
	if part != "heart":
		Game.inst.stats.built += 1


## Server. Skips rules and cost.
func place(part: String, pos: Vector3, yaw: float, support := 1.0) -> int:
	var sid := _next
	_next += 1
	_spawn.rpc(sid, part, pos, yaw, support)
	var s: Structure = all[sid]
	for o: Structure in all.values():
		if o != s and o.position.distance_squared_to(pos) <= 25.0 and Placement.adjacent(part, s.transform, o):
			s.links.append(o.sid)
			o.links.append(sid)
	if part == "chest":
		boxes[sid] = ItemBox.new(Tuning.CHEST_SLOTS)
		push_chest(sid)
	Game.inst.world.invalidate_routes()
	if part == "heart":
		Game.inst.heart_placed()
	return sid


@rpc("authority", "call_local", "reliable")
func _spawn(sid: int, part: String, pos: Vector3, yaw: float, support: float) -> void:
	var s := Structure.new()
	s.name = "S%d" % sid
	s.setup(sid, part)
	s.support = support
	s.position = pos
	s.rotation.y = yaw
	add_child(s)
	all[sid] = s
	if not Game.RunSave.pending.is_empty():
		return
	s.pop()
	if part != "heart":
		Sfx.at("hammer", pos)


@rpc("any_peer", "call_local", "reliable")
func req_demolish(sid: int) -> void:
	if not multiplayer.is_server() or not all.has(sid):
		return
	var p := Game.inst.sender_player()
	var s: Structure = all[sid]
	if p == null or s.part == "heart" or not p.inv.has_tool("hammer") or (Game.inst.phase != Game.Phase.DAY and not Devtools.on("build")) or s.position.distance_to(p.global_position) > 10.0:
		return
	for id: String in s.def().cost:
		p.inv.give(id, ceili(s.def().cost[id] * 0.5), false)
	_spill(sid, p)
	remove(sid)


@rpc("any_peer", "call_local", "reliable")
func req_repair(sid: int) -> void:
	if not multiplayer.is_server() or not all.has(sid):
		return
	var p := Game.inst.sender_player()
	var s: Structure = all[sid]
	if p == null or p.downed or s.part == "heart" or not p.inv.has_tool("hammer") or s.closest_point(p.global_position).distance_to(p.global_position) > 6.0:
		return
	var max_hp: float = s.def().hp
	if s.hp >= max_hp:
		return
	# One swing of the hammer mends a fifth and costs one unit of the main material.
	var main: String = s.def().cost.keys()[0]
	if not ItemBox.can_pay([p.inv.box], {main: 1}):
		Game.inst.toast_to(p.pid, "Brakuje materiału: " + Items.get_name_of(main))
		return
	ItemBox.pay([p.inv.box], {main: 1})
	p.inv.push()
	_set_hp.rpc(sid, minf(max_hp, s.hp + max_hp * 0.2))


@rpc("any_peer", "call_local", "reliable")
func req_toggle(sid: int) -> void:
	if not multiplayer.is_server() or not all.has(sid):
		return
	var p := Game.inst.sender_player()
	var s: Structure = all[sid]
	if p and s.part in ["door", "gate"] and s.position.distance_to(p.global_position) < 6.0:
		_toggle.rpc(sid, not s.is_open)
		Game.inst.world.invalidate_routes()


@rpc("authority", "call_local", "reliable")
func _toggle(sid: int, v: bool) -> void:
	if all.has(sid):
		all[sid].set_open(v)
		Sfx.at("gate", all[sid].position)


# --- Pieces from the progression tree ----------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func req_activate(sid: int, dir: Vector3) -> void:
	if not multiplayer.is_server() or not all.has(sid):
		return
	var g := Game.inst
	var p := g.sender_player()
	var s: Structure = all[sid]
	if p == null or p.downed or s.wait() > 0 or s.position.distance_to(p.global_position) > 6.0:
		return
	match s.part:
		"ballista":
			_fire_ballista(s, p, (dir * Vector3(1, 0, 1)).normalized())
			_used.rpc(sid, 2.5)
		"bell":
			g.fx.play.rpc("ring", s.position, {"r": 18.0, "c": Color("c9a53b"), "s": "horn"})
			for e: Enemy in g.raid.within(s.position, 18.0):
				e.stun(3.0)
			_used.rpc(sid, 40.0)


@rpc("authority", "call_local", "reliable")
func _used(sid: int, seconds: float) -> void:
	if all.has(sid):
		all[sid].ready_at = Game.inst.elapsed + seconds


## Helps the gunner: aims at the monster closest to where the player looks.
func _fire_ballista(s: Structure, p: Player, flat: Vector3) -> void:
	if flat.length() < 0.5:
		flat = Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var from := s.position + Vector3.UP * 1.5
	var dir := flat
	var best := 0.9
	for e: Enemy in Game.inst.raid.within(s.position, 34.0):
		var to := e.center() - from
		var dot := flat.dot((to * Vector3(1, 0, 1)).normalized())
		if dot > best:
			best = dot
			dir = to.normalized()
	Game.inst.shots.fire("ballista", from, dir, p.pid, 90.0)


## Owner of the player. Portals form a circle in the order they were built.
func walk_portal(from: Structure, p: Player) -> void:
	var ids := all.keys().filter(func(id: int) -> bool: return all[id].part == "portal")
	ids.sort()
	if ids.size() < 2:
		Game.inst.hud.warn("Postaw drugi portal")
		return
	p.teleport(spot_by(all[ids[(ids.find(from.sid) + 1) % ids.size()]]))
	Sfx.play("nova")


## Free place to stand next to a piece.
func spot_by(s: Structure) -> Vector3:
	var box := Vector3(0.7, 1.4, 0.7)
	for r: float in [1.7, 2.4]:
		for i in 8:
			var at := s.position + s.basis * (Vector3(0, 0, r).rotated(Vector3.UP, i * TAU / 8.0))
			at.y = maxf(at.y, 0.0) + 0.25
			if query(Transform3D(Basis(), at), box, box, Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES | Tuning.L_ENEMY, 1).is_empty():
				return at
	return s.position + Vector3.UP * (float(s.def().size.y) + 0.1)


## Server. Fire reached this place: tar around it bursts into flames.
func ignite(p: Vector3, r: float) -> void:
	for s: Structure in all.values():
		if s.part == "tar" and s.fire_t <= -TAR_REST and s.closest_point(p).distance_to(p) < r:
			s.fire_t = TAR_FIRE
			_burns.rpc(s.sid)


@rpc("authority", "call_local", "reliable")
func _burns(sid: int) -> void:
	if all.has(sid):
		Sfx.at("fireball", all[sid].position)
		all[sid].show_fire(TAR_FIRE)


func _tick_tar(s: Structure, dt: float) -> void:
	var burning := s.fire_t > 0.0
	s.fire_t -= dt
	if burning and s.fire_t <= 0.0:
		damage(s, TAR_WEAR)
		return
	s.cooldown -= dt
	if s.cooldown > 0.0:
		return
	s.cooldown = 0.3
	for e: Enemy in Game.inst.raid.all.values():
		var l := s.to_local(e.global_position)
		if absf(l.x) > 1.7 or absf(l.z) > 1.7 or absf(l.y) > 1.0:
			continue
		e.slow(0.45, 0.6)
		if s.fire_t > 0.0:
			e.burn(9.0, 1.0, 0)
		elif e._burn_t > 0.0:
			ignite(e.global_position, 0.5)


# --- Damage ---------------------------------------------------------------------

## Server.
func damage(s: Structure, amount: float) -> void:
	if not is_instance_valid(s) or not all.has(s.sid) or Game.inst.phase == Game.Phase.OVER:
		return
	if Devtools.on("solid"):
		return
	var left := s.hp - amount
	if left > 0.0:
		_set_hp.rpc(s.sid, left)
		return
	if s.part == "heart":
		_set_hp.rpc(s.sid, 0.0)
		Game.inst.game_over("Artefakt został zniszczony.")
		return
	remove(s.sid)


## Server.
func heal_heart() -> void:
	var h := heart()
	if h:
		_set_hp.rpc(h.sid, float(h.def().hp))


@rpc("authority", "call_local", "reliable")
func _set_hp(sid: int, v: float) -> void:
	if not all.has(sid):
		return
	var s: Structure = all[sid]
	if v < s.hp:
		s.shake()
		Sfx.at("bash", s.position, 4.0 if s.part == "heart" else 0.0, 0.7 if s.part == "heart" else 1.0)
	elif v > s.hp and s.part != "heart":
		Sfx.at("hammer", s.position)
	s.hp = v


## Server. Removes a piece and everything that loses its support.
func remove(sid: int) -> void:
	_drop_piece(sid)
	var sup := {}
	for s: Structure in all.values():
		sup[s.sid] = 1.0 if Placement.grounded(s.part, s.transform) else 0.0
	var dirty := true
	while dirty:
		dirty = false
		for s: Structure in all.values():
			if sup[s.sid] == 1.0:
				continue
			var near := []
			for o: int in s.links:
				near.append(all[o])
			var v := Placement.support(s.part, s.transform, near, sup)
			if v > sup[s.sid] + 0.001:
				sup[s.sid] = v
				dirty = true
	for id: int in sup.keys():
		if sup[id] <= 0.01:
			_drop_piece(id)
			sup.erase(id)
	_supports.rpc(sup)


func _drop_piece(sid: int) -> void:
	_spill(sid, null)
	for o: int in all[sid].links:
		if all.has(o):
			all[o].links.erase(sid)
	Game.inst.world.invalidate_routes()
	_remove.rpc(sid)


@rpc("authority", "call_local", "reliable")
func _supports(sup: Dictionary) -> void:
	for id: int in sup:
		if all.has(id):
			all[id].support = sup[id]


@rpc("authority", "call_local", "reliable")
func _remove(sid: int) -> void:
	if all.has(sid):
		Sfx.at("collapse", all[sid].position)
		all[sid].collapse()
		all.erase(sid)
	boxes.erase(sid)
	production.erase(sid)


# --- Chests ---------------------------------------------------------------------

func push_chest(sid: int) -> void:
	_chest.rpc(sid, boxes[sid].slots)


@rpc("authority", "call_local", "reliable")
func _chest(sid: int, slots: Array) -> void:
	if not boxes.has(sid):
		boxes[sid] = ItemBox.new()
	boxes[sid].slots = slots


## Chest contents fall out when it is destroyed (or go to whoever dismantled it).
func _spill(sid: int, to: Player) -> void:
	_empty_station(sid, to)
	if not boxes.has(sid):
		return
	var box: ItemBox = boxes[sid]
	for i in box.slots.size():
		var s: Variant = box.slots[i]
		box.slots[i] = null
		if s != null:
			if to:
				to.inv.give(s.id, s.n, false)
			else:
				Game.inst.drops.spawn(s.id, s.n, all[sid].position)


# --- Production -------------------------------------------------------------

func enqueue(key: int, id: String, cost: Dictionary) -> void:
	var q: Dictionary = production.get_or_add(key, {"jobs": [], "left": 0.0, "ready": {}})
	if q.jobs.is_empty():
		q.left = Recipes.seconds(id)
	q.jobs.append({"id": id, "cost": cost})
	publish(key)


func publish(key: int) -> void:
	var q: Dictionary = production[key]
	if q.jobs.is_empty() and q.ready.is_empty():
		production.erase(key)
	if key > 0:
		work_sound(key)
		_queue_state.rpc(key, production.get(key, {}))
	elif -key != multiplayer.get_unique_id() and not Game.inst.players[-key].offline:
		_queue_state.rpc_id(-key, key, production.get(key, {}))


@rpc("authority", "call_remote", "reliable")
func _queue_state(key: int, q: Dictionary) -> void:
	if q.is_empty():
		production.erase(key)
	else:
		production[key] = q
	work_sound(key)


func work_sound(key: int) -> void:
	if not all.has(key):
		return
	var station: Structure = all[key]
	if station.part not in ["kiln", "loom"]:
		return
	var jobs: Array = production.get(key, {}).get("jobs", [])
	var sound := ""
	if not jobs.is_empty():
		match jobs[0].id:
			"charcoal": sound = "kiln_coals"
			"iron_bar": sound = "kiln_iron"
			"cloth", "reinforced_cloth": sound = "loom_cloth"
			"leather", "hardened_leather": sound = "loom_hide"
	Sfx.work_loop(station, sound)


func advance_production(delta: float) -> void:
	for key: int in production.keys():
		var q: Dictionary = production[key]
		if q.jobs.is_empty():
			continue
		q.left -= delta
		if not multiplayer.is_server() or q.left > 0.00001:
			continue
		while q.left <= 0.00001 and not q.jobs.is_empty():
			var job: Dictionary = q.jobs.pop_front()
			var n: int = Recipes.find(job.id).n
			if key < 0:
				Game.inst.players[-key].inv.receive_product(job.id, n)
			else:
				q.ready[job.id] = q.ready.get(job.id, 0) + n
			if not q.jobs.is_empty():
				q.left += Recipes.seconds(q.jobs[0].id)
		publish(key)


func _empty_station(sid: int, to: Player) -> void:
	if not production.has(sid):
		return
	var q: Dictionary = production[sid]
	var loose: Dictionary = q.ready.duplicate()
	for job: Dictionary in q.jobs:
		for id: String in job.cost:
			loose[id] = loose.get(id, 0) + job.cost[id]
	production.erase(sid)
	for id: String in loose:
		if to:
			to.inv.give(id, loose[id], false)
		else:
			Game.inst.drops.spawn(id, loose[id], all[sid].position)


# --- Server ticks ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not Game.inst or Game.inst.phase == Game.Phase.OVER:
		return
	if not production.is_empty():
		advance_production(delta)
	if not multiplayer.is_server():
		return
	for pid: int in build_lock.keys():
		build_lock[pid] -= delta
		if build_lock[pid] <= 0.00001:
			build_lock.erase(pid)
	for s: Structure in all.values():
		match s.part:
			"tar":
				_tick_tar(s, delta)
			"shrine":
				s.cooldown -= delta
				if s.cooldown <= 0.0:
					s.cooldown = 1.0
					for p: Player in Game.inst.players.values():
						if not p.offline and p.global_position.distance_to(s.position) < 4.0:
							p.heal(3.0)
			"frost":
				s.cooldown -= delta
				if s.cooldown <= 0.0:
					s.cooldown = 0.4
					for e: Enemy in Game.inst.raid.within(s.position, 6.0):
						e.slow(0.5, 0.7)
	if not Game.inst.hostile():
		return
	for s: Structure in all.values():
		if s.part != "turret" and s.part != "spikes":
			continue
		s.cooldown -= delta
		if s.cooldown > 0.0:
			continue
		if s.part == "turret":
			var top := s.position + Vector3(0, 2.1, 0)
			var e := Game.inst.raid.nearest(top, 15.0)
			s.cooldown = 1.3 if e else 0.3
			if e:
				Game.inst.shots.fire("turret", top, (e.center() - top).normalized(), 0, 14.0)
		else:
			s.cooldown = 0.5
			for e: Enemy in Game.inst.raid.all.values():
				var d := e.global_position.distance_to(s.closest_point(e.global_position))
				if d < float(e.def().radius) + 0.35:
					e.take(7.0, 0)
