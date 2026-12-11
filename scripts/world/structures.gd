class_name Structures
extends Node3D
## Building: placement rules, Valheim-like support, chests, damage. Server validates, all peers mirror.

const TOUCH := Vector3.ONE * 0.12  ## How far apart two pieces may be and still hold each other.

var all := {}  ## sid -> Structure
var boxes := {}  ## sid -> ItemBox (chests; mirrored on clients for crafting)
var _next := 1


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
	var near := touching(xf, size, size + TOUCH)
	if taken(part, xf):
		return _no("Tu już coś stoi")
	for s: Structure in touching(xf, size, size * 0.7):
		if s.part == "heart" or (d.cat != 0 and s.def().cat != 0):
			return _no("Coś stoi na drodze")
		if d.get("snap", "") != s.def().get("snap", "") and (_spikes_in(part, s.part) or _spikes_in(s.part, part)):
			return _no("Kolce nie mieszczą się w ścianie")
	var sup := 1.0 if xf.origin.y < 0.25 else 0.0
	for s: Structure in near:
		sup = maxf(sup, s.support - loss(part, xf.origin.y, s.position.y))
	if Devtools.on("build"):
		sup = 1.0
	if sup <= 0.01:
		return _no("Brak podparcia", 0.0)
	return {"ok": true, "why": "", "support": sup}


static func _spikes_in(a: String, b: String) -> bool:
	return a == "spikes" and Parts.DB[b].get("snap", "") in ["wall", "stairs"]


## A piece of the same kind already stands exactly there.
func taken(part: String, xf: Transform3D) -> bool:
	for s: Structure in all.values():
		if s.position.distance_to(xf.origin) < 0.2 and _same_spot(part, s, xf):
			return true
	return false


func _same_spot(part: String, s: Structure, xf: Transform3D) -> bool:
	var mine: String = Parts.DB[part].get("snap", part)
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
	var verdict := check(part, Transform3D(Basis(Vector3.UP, yaw), pos), p)
	if not verdict.ok:
		Game.inst.toast_to(p.pid, verdict.why)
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
	var size: Vector3 = s.def().size
	for o: Structure in touching(s.transform, size, size + TOUCH):
		if o != s:
			s.links.append(o.sid)
			o.links.append(sid)
	if part == "chest":
		boxes[sid] = ItemBox.new(Tuning.CHEST_SLOTS)
		push_chest(sid)
	_update_nav(s)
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
	# One swing of the hammer mends a quarter and costs one unit of the main material.
	var main: String = s.def().cost.keys()[0]
	if not ItemBox.can_pay([p.inv.box], {main: 1}):
		Game.inst.toast_to(p.pid, "Brakuje materiału: " + Items.get_name_of(main))
		return
	ItemBox.pay([p.inv.box], {main: 1})
	p.inv.push()
	_set_hp.rpc(sid, minf(max_hp, s.hp + max_hp * 0.25))


@rpc("any_peer", "call_local", "reliable")
func req_toggle(sid: int) -> void:
	if not multiplayer.is_server() or not all.has(sid):
		return
	var p := Game.inst.sender_player()
	var s: Structure = all[sid]
	if p and s.part == "gate" and s.position.distance_to(p.global_position) < 6.0:
		_toggle.rpc(sid, not s.is_open)
		_update_nav(s)


@rpc("authority", "call_local", "reliable")
func _toggle(sid: int, v: bool) -> void:
	if all.has(sid):
		all[sid].set_open(v)
		Sfx.at("gate", all[sid].position)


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
		sup[s.sid] = 1.0 if s.position.y < 0.25 else 0.0
	var dirty := true
	while dirty:
		dirty = false
		for s: Structure in all.values():
			for o: int in s.links:
				var v: float = sup[o] - loss(s.part, s.position.y, all[o].position.y)
				if v > sup[s.sid] + 0.001:
					sup[s.sid] = v
					dirty = true
	for id: int in sup.keys():
		if sup[id] <= 0.01 and not Devtools.on("build"):
			_drop_piece(id)
			sup.erase(id)
	_supports.rpc(sup)


func _drop_piece(sid: int) -> void:
	_spill(sid, null)
	for o: int in all[sid].links:
		if all.has(o):
			all[o].links.erase(sid)
	Game.inst.world.clear_structure_cells(sid)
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


func _update_nav(s: Structure) -> void:
	if s.blocks():
		Game.inst.world.set_structure_cells(s.sid, s.ground_cells(), 3.0 + float(s.def().hp) / 22.0)
	else:
		Game.inst.world.clear_structure_cells(s.sid)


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


# --- Server ticks ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not Game.inst.hostile():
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
