class_name World
extends Node3D
## Test map built from the match seed (identical on every peer) + harvesting + enemy navigation grid.

const COUNTS := {"tree": 150, "rock": 60, "bush": 50, "herb": 30, "iron": 18, "crystal": 12}
## Lying on the ground, gathered by hand. Half of them near the start, where the first tools are made.
const LITTER := {"branch": 150, "pebble": 120}
const LITTER_NEAR := 32.0

var nodes: Array[ResNode] = []
## Server only: where weak points move to.
var _rng := RandomNumberGenerator.new()
var nav := AStarGrid2D.new()
var _weights := {}  ## structure sid -> {cells, w}


func generate(match_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	var h := Tuning.MAP_HALF
	nav.region = Rect2i(-h, -h, h * 2, h * 2)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	_ground(h)
	_cliffs(rng, h)
	_ruins(rng)
	var taken: Array[Vector2] = []
	for kind: String in COUNTS:
		var min_r := 45.0 if kind == "crystal" else (24.0 if kind == "iron" else 9.0)
		var placed := 0
		var tries := 0
		while placed < COUNTS[kind] and tries < 4000:
			tries += 1
			var p := Vector2(rng.randf_range(-h + 5, h - 5), rng.randf_range(-h + 5, h - 5))
			if p.length() < min_r or _crowded(p, taken) or nav.is_point_solid(cell(Vector3(p.x, 0, p.y))):
				continue
			taken.append(p)
			placed += 1
			_node(kind, p, rng)
	for kind: String in LITTER:
		var placed := 0
		var tries := 0
		while placed < LITTER[kind] and tries < 4000:
			tries += 1
			var p := Vector2(rng.randf_range(-h + 5, h - 5), rng.randf_range(-h + 5, h - 5))
			if placed * 2 < LITTER[kind]:
				p = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, LITTER_NEAR)
			if p.length() < 4.0 or _crowded(p, taken) or nav.is_point_solid(cell(Vector3(p.x, 0, p.y))):
				continue
			taken.append(p)
			placed += 1
			_node(kind, p, rng)


func _node(kind: String, p: Vector2, rng: RandomNumberGenerator) -> void:
	var n := ResNode.new()
	n.name = "R%d" % nodes.size()
	n.setup(nodes.size(), kind, rng)
	n.position = Vector3(p.x, 0, p.y)
	add_child(n)
	nodes.append(n)
	if n.is_big():
		nav.set_point_solid(cell(n.position), true)


func _crowded(p: Vector2, taken: Array[Vector2]) -> bool:
	for t in taken:
		if t.distance_squared_to(p) < 6.0:
			return true
	return false


func _static(size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Tuning.L_WORLD
	b.collision_mask = 0
	b.position = pos
	Grey.col_box(b, size, Vector3.ZERO)
	if color.a > 0.0:
		Grey.box(b, size, Vector3.ZERO, Grey.grid(color))
	add_child(b)
	return b


func _ground(h: int) -> void:
	_static(Vector3(h * 2 + 60, 2, h * 2 + 60), Vector3(0, -1, 0), Color("62685c"))


func _cliffs(rng: RandomNumberGenerator, h: int) -> void:
	for side in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		# Invisible barrier + greybox rocks that read as the edge of the valley.
		_static(Vector3(h * 2 + 8, 30, 1), rot * Vector3(0, 15, -h - 0.5), Color(0, 0, 0, 0)).rotation.y = side * PI / 2.0
		var x := -h - 4.0
		while x < h + 4.0:
			var w := rng.randf_range(6.0, 13.0)
			var tall := rng.randf_range(5.0, 15.0)
			var mi := Grey.box(self, Vector3(w, tall, 8), rot * Vector3(x + w * 0.5, tall * 0.5 - 0.5, -h - 4.5), Grey.grid(Color("4e5256")))
			mi.rotation.y = side * PI / 2.0 + rng.randf_range(-0.2, 0.2)
			x += w * 0.85


func _ruins(rng: RandomNumberGenerator) -> void:
	for i in 7:
		var a := i * TAU / 7.0 + rng.randf_range(-0.25, 0.25)
		var c := Vector3(cos(a), 0, sin(a)) * rng.randf_range(22.0, 60.0)
		for j in rng.randi_range(3, 5):
			var size := Vector3(rng.randf_range(0.8, 3.0), rng.randf_range(1.0, 4.0), rng.randf_range(0.8, 1.4))
			var p := c + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
			_static(size, p + Vector3(0, size.y * 0.5, 0), Color("54575c"))
			for x in range(floori(p.x - size.x * 0.5), floori(p.x + size.x * 0.5) + 1):
				for z in range(floori(p.z - size.z * 0.5), floori(p.z + size.z * 0.5) + 1):
					if nav.is_in_bounds(x, z):
						nav.set_point_solid(Vector2i(x, z), true)


# --- Navigation ---------------------------------------------------------------

func cell(p: Vector3) -> Vector2i:
	var h := Tuning.MAP_HALF
	return Vector2i(clampi(floori(p.x), -h, h - 1), clampi(floori(p.z), -h, h - 1))


## Closest walkable cell, so a goal inside a tree still works.
func open_cell(p: Vector3) -> Vector2i:
	var c := cell(p)
	if not nav.is_point_solid(c):
		return c
	for r in range(1, 5):
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if nav.is_in_boundsv(q) and not nav.is_point_solid(q):
					return q
	return c


func path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c in nav.get_id_path(open_cell(from), open_cell(to), true):
		out.append(Vector3(c.x + 0.5, 0, c.y + 0.5))
	if out.size() > 1:
		out.remove_at(0)
	return out


## Structures are passable-but-expensive: monsters walk through gaps, and breach when the detour is too long.
func set_structure_cells(sid: int, cells: Array, weight: float) -> void:
	_weights[sid] = {"cells": cells, "w": weight}
	for c: Vector2i in cells:
		_refresh_cell(c)


func clear_structure_cells(sid: int) -> void:
	if not _weights.has(sid):
		return
	var cells: Array = _weights[sid].cells
	_weights.erase(sid)
	for c: Vector2i in cells:
		_refresh_cell(c)


func _refresh_cell(c: Vector2i) -> void:
	if not nav.is_in_boundsv(c):
		return
	var w := 1.0
	for s: int in _weights:
		if c in _weights[s].cells:
			w = maxf(w, _weights[s].w)
	nav.set_point_weight_scale(c, w)


# --- Harvesting ---------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func req_hit(rid: int, tool_id: String) -> void:
	req_hit_at(rid, tool_id, Vector3.INF)


## A tool blow that landed at a world point: on the weak point it does ResNode.weak_dmg damage.
@rpc("any_peer", "call_local", "reliable")
func req_hit_at(rid: int, tool_id: String, at: Vector3) -> void:
	if not multiplayer.is_server() or rid < 0 or rid >= nodes.size():
		return
	var p := Game.inst.sender_player()
	var n := nodes[rid]
	if p == null or p.downed or not n.alive or p.global_position.distance_to(n.global_position) > Tuning.REACH + 3.0:
		return
	var d: Dictionary = ResNode.KINDS[n.kind]
	if d.tool != tool_id or (tool_id != "" and not p.inv.has_tool(tool_id)):
		return
	var crit := n.on_weak(at)
	n.hp -= ResNode.weak_dmg if crit else 1
	if n.hp > 0:
		# The weak point shows after the first blow and moves each time it is struck.
		var w := n.weak
		if crit or not w.is_finite():
			w = n.roll_weak(p.global_position, _rng)
		_hit_fx.rpc(rid, n.hp, w, crit)
		return
	n.regrow_night = Game.inst.night + Tuning.REGROW_DAYS if d.basic else -1
	_deplete.rpc(rid, p.global_position)
	p.inv.give(d.item, d.n)


@rpc("authority", "call_local", "reliable")
func _hit_fx(rid: int, hp: int, w: Vector2, crit: bool) -> void:
	var n := nodes[rid]
	n.hp = hp
	if crit:
		Game.inst.fx.burst(n.to_global(n.weak_spot(n.weak)), Color("ffcf4a"), 14)
	n.set_weak(w)
	n.shake()
	Sfx.at("chop" if n.kind == "tree" else "mine", n.global_position + Vector3.UP, 3.0 if crit else 0.0, 1.35 if crit else 1.0)


@rpc("authority", "call_local", "reliable")
func _deplete(rid: int, from: Vector3) -> void:
	var n := nodes[rid]
	n.deplete(from)
	Sfx.at("tree_fall" if n.kind == "tree" else ("collapse" if n.is_big() else "rustle"), n.global_position, 0.0, 1.0 if n.kind != "rock" else 1.2)
	if n.is_big():
		nav.set_point_solid(cell(n.position), false)


@rpc("authority", "call_local", "reliable")
func _regrow(rid: int) -> void:
	var n := nodes[rid]
	n.regrow()
	if n.is_big():
		nav.set_point_solid(cell(n.position), true)


## Server, at dawn. Skips nodes whose spot has been built over.
func regrow_due(night: int) -> void:
	for n in nodes:
		if not n.alive and n.regrow_night >= 0 and n.regrow_night <= night:
			if Game.inst.structures.any_near(n.position, 2.5):
				n.regrow_night = night + 1
			else:
				_regrow.rpc(n.rid)
