class_name World
extends Node3D
## Starting valley built from the match seed (identical on every peer) + harvesting + enemy navigation grid.

const CORE := {"tree": 150, "rock": 60, "bush": 50, "herb": 30, "iron": 18, "crystal": 12}
## Lying on the ground, gathered by hand. About a third near the start, where the first tools are made.
const START_ITEMS := {"branch": 68, "pebble": 54}
const LITTER_NEAR := 32.0
## Nothing grows in the clearing round the start; the artifact stands there.
const START_CLEAR := 9.0
## Woods: trees grow in stands (three of them close to the start), a few stand alone in the meadows.
const GROVES := 130
const GROVES_NEAR := 3
const LONE_TREES := 0.12
## Rock outcrops: in the foothills under the cliffs, by resource clearings, two near the start.
const OUTCROPS := 165
## Iron shows in outcrops at least this far out; cursed crystal grows by distant clearings.
const IRON_MIN := 80.0
const CRYSTAL_MIN := 160.0
## How much room a thing needs: two of them stand at least the sum of their radii apart.
const ROOM := {"tree": 1.3, "rock": 1.3, "iron": 1.3, "crystal": 1.3, "bush": 0.8, "herb": 0.5, "branch": 0.4, "pebble": 0.4}
## Fallen wood lies under the crown, loose stones as scree at the foot of a rock.
const UNDER_TREE := Vector2(1.8, 3.2)
const SCREE := Vector2(1.8, 3.6)

# Each additional square ring has 2*i+1 times the area of the original valley.
const COUNTS := {"tree": 1950, "rock": 660, "bush": 500, "herb": 270, "iron": 90, "crystal": 36}
const LITTER := {"branch": 338, "pebble": 264}
var legacy_core := false
var clearings: Array[Vector2] = []
var _inner := 0
var _outer := Tuning.REGION_STEP
var _first := 0
var _counts := {}
var _items := {}
var nodes: Array[ResNode] = []
## Where the woods (x, z, radius), outcrops and resource clearings are.
var groves: Array[Vector3] = []
var outcrops: Array[Vector2] = []
var resource_sites: Array[Vector2] = []
## Server only: where weak points move to.
var _rng := RandomNumberGenerator.new()
var nav := AStarGrid2D.new()
var route_revision := 0
var _routes := {}
var _taken := {}  ## Vector2i bucket of 4 m -> [Vector3(x, z, room)]


func generate(match_seed: int, structures: Structures = null) -> void:
	var h := Tuning.MAP_HALF
	nav.region = Rect2i(-h, -h, h * 2, h * 2)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var border := RandomNumberGenerator.new()
	border.seed = match_seed ^ 0x7ca3
	_cliffs(border, h, true)
	for ring in Tuning.REGIONS:
		_append_ring(match_seed, ring)
	var ground := preload("res://scripts/world/ground.gd").new()
	ground.name = "Ground"
	ground.build(match_seed, resource_sites, nodes)
	add_child(ground)
	if structures:
		ground.watch_foundations(structures)


## Generate only the next band. Previously assigned resource IDs are immutable.
func _append_ring(match_seed: int, ring: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = match_seed
	var woods := groves
	var rocks := outcrops
	var sites := resource_sites
	groves = []
	outcrops = []
	resource_sites = []
	_inner = ring * Tuning.REGION_STEP
	_outer = _inner + Tuning.REGION_STEP
	_first = nodes.size()
	var units := 2 * ring + 1
	_counts = CORE
	_items = START_ITEMS
	if ring:
		rng.seed = hash(Vector2i(match_seed, ring))
		_counts = {"tree": 120 * units, "rock": 40 * units, "bush": 30 * units,
			"herb": 16 * units, "iron": 6 * units, "crystal": 3 * units if ring >= 2 else 0}
		_items = {"branch": 18 * units, "pebble": 14 * units}
		for i in 4 * units:
			var p := _ring_point(rng, 17)
			resource_sites.append(p)
			if i % 4 == 0:
				clearings.append(p)
	else:
		# Consume original cliff draws to preserve version-one save IDs.
		_cliffs(rng, Tuning.REGION_STEP, false)
		_resource_sites(rng)
	_woods(rng, _outer, 8 * units if ring else 10)
	_rocks(rng, _outer, 10 * units if ring else 15)
	if ring or legacy_core:
		_ores(rng, _outer)
	_undergrowth(rng, _outer)
	_litter(rng)
	woods.append_array(groves)
	rocks.append_array(outcrops)
	sites.append_array(resource_sites)
	groves = woods
	outcrops = rocks
	resource_sites = sites
	_inner = 0


## Trees first (tests take nodes[0] for a tree): stands with denser middles, then the lone ones.
func _woods(rng: RandomNumberGenerator, h: int, target: int) -> void:
	var tries := 0
	while groves.size() < target and tries < target * 60:
		tries += 1
		var near := not _inner and groves.size() < GROVES_NEAR
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(15.0, 24.0) if near else _anywhere(rng, h, 14.0)
		var r := rng.randf_range(6.0, 8.5) if near else rng.randf_range(7.0, 11.0)
		if c.length() - r < START_CLEAR or absf(c.x) > h - 12 or absf(c.y) > h - 12:
			continue
		if groves.any(func(g: Vector3) -> bool: return Vector2(g.x, g.y).distance_to(c) < g.z + r + 4.0):
			continue
		groves.append(Vector3(c.x, c.y, r))
	var lone := roundi(_counts.tree * LONE_TREES)
	var placed := _scatter("tree", _counts.tree - lone, rng, func() -> Vector2:
		var g := _pick_grove(rng)
		return Vector2(g.x, g.y) + Vector2.from_angle(rng.randf() * TAU) * g.z * pow(rng.randf(), 0.7))
	_scatter("tree", _counts.tree - placed, rng, func() -> Vector2: return _anywhere(rng, h, START_CLEAR))


## A stand picked by its area, so big woods hold more trees.
func _pick_grove(rng: RandomNumberGenerator) -> Vector3:
	var total := 0.0
	for g in groves:
		total += g.z * g.z
	var roll := rng.randf() * total
	for g in groves:
		roll -= g.z * g.z
		if roll <= 0.0:
			return g
	return groves.back()


## Outcrops share the rocks out evenly, three to five boulders each.
func _rocks(rng: RandomNumberGenerator, h: int, target: int) -> void:
	var tries := 0
	while outcrops.size() < target and tries < target * 40:
		tries += 1
		var c: Vector2
		var i := outcrops.size()
		if _inner and i % 2:
			c = _ring_point(rng, 10)
		elif not _inner and i < 2:
			c = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(13.0, 26.0)
		elif i % 2 == 0 and not resource_sites.is_empty():
			c = resource_sites[rng.randi() % resource_sites.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(7.0, 11.0)
		else:
			# Foothills: a band along one of the four cliffs.
			var along := rng.randf_range(-h + 10, h - 10)
			var depth := h - rng.randf_range(8.0, 20.0)
			c = [Vector2(along, -depth), Vector2(along, depth), Vector2(-depth, along), Vector2(depth, along)][rng.randi() % 4]
		if c.length() < START_CLEAR + 4.0 or groves.any(func(g: Vector3) -> bool: return Vector2(g.x, g.y).distance_to(c) < g.z + 2.0):
			continue
		if outcrops.any(func(o: Vector2) -> bool: return o.distance_to(c) < 12.0):
			continue
		outcrops.append(c)
	var k := [0]
	var placed := _scatter("rock", _counts.rock, rng, func() -> Vector2:
		k[0] += 1
		return outcrops[k[0] % outcrops.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 4.5))
	_scatter("rock", _counts.rock - placed, rng, func() -> Vector2: return _anywhere(rng, h, START_CLEAR))


## Iron veins run through the far outcrops; cursed crystal grows round distant clearings.
func _ores(rng: RandomNumberGenerator, h: int) -> void:
	var iron_min := IRON_MIN if _inner else 24.0
	var crystal_min := CRYSTAL_MIN if _inner else 38.0
	var far := outcrops.filter(func(o: Vector2) -> bool: return o.length() >= iron_min)
	var placed := 0
	if _inner:
		# Concentrate ore into a subset of the outcrops.
		far = far.slice(0, maxi(4, int(_counts.iron / 2.0)))
	if not far.is_empty():
		placed = _scatter("iron", _counts.iron, rng, func() -> Vector2:
			return far[rng.randi() % far.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 5.5))
	_scatter("iron", _counts.iron - placed, rng, func() -> Vector2:
		var p := _anywhere(rng, h, iron_min)
		return p if p.length() >= iron_min else Vector2.INF)
	if not _counts.crystal:
		return
	var sites := resource_sites.filter(func(r: Vector2) -> bool: return r.length() >= crystal_min)
	if _inner:
		sites = sites.filter(func(p: Vector2) -> bool: return not clearings.has(p))
		sites = sites.slice(0, maxi(3, int(_counts.crystal / 3.0)))
	while sites.size() < 3:
		var p := _anywhere(rng, h, crystal_min + 6.0)
		if p.length() >= crystal_min + 6.0:
			sites.append(p)
	var spot := func() -> Vector2:
		var p: Vector2 = sites[rng.randi() % sites.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 7.0)
		return p if p.length() >= crystal_min else Vector2.INF
	_scatter("crystal", _counts.crystal, rng, spot)


## Fibre bushes on the edges of the woods, herbs in small patches under trees and near clearings.
func _undergrowth(rng: RandomNumberGenerator, h: int) -> void:
	var edge := roundi(_counts.bush * 0.85)
	var placed := _scatter("bush", edge, rng, func() -> Vector2:
		var g := _pick_grove(rng)
		return Vector2(g.x, g.y) + Vector2.from_angle(rng.randf() * TAU) * g.z * rng.randf_range(0.9, 1.35))
	_scatter("bush", _counts.bush - placed, rng, func() -> Vector2: return _anywhere(rng, h, 6.0))
	var trees := _where("tree")
	var patches: Array[Vector2] = []
	for i in maxi(12, int(_counts.herb / 3.0)):
		if i % 3 == 2 and not resource_sites.is_empty():
			patches.append(resource_sites[rng.randi() % resource_sites.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 5.0))
		else:
			patches.append(trees[rng.randi() % trees.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.8, 2.6))
	placed = _scatter("herb", _counts.herb, rng, func() -> Vector2:
		return patches[rng.randi() % patches.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 1.6))
	_scatter("herb", _counts.herb - placed, rng, func() -> Vector2: return _anywhere(rng, h, 6.0))


## Small patches on one side of a trunk or boulder. Keep starter materials within reach.
func _litter(rng: RandomNumberGenerator) -> void:
	var centers: Array[Vector2] = []
	for kind: String in _items:
		var sources := _where("tree" if kind == "branch" else "rock")
		var ring := UNDER_TREE if kind == "branch" else SCREE
		var near := sources.filter(func(p: Vector2) -> bool: return p.length() < LITTER_NEAR - ring.y)
		var far := sources.filter(func(p: Vector2) -> bool: return p.length() > LITTER_NEAR + ring.y)
		var left: int = _items[kind]
		var starter := 0 if _inner else roundi(left / 3.0)
		var attempts := 0
		while left > 0 and attempts < 4000:
			attempts += 1
			var pool := near if starter > 0 else far
			if pool.is_empty() or attempts > 2000:
				pool = sources
			var anchor: Vector2 = pool[rng.randi() % pool.size()]
			var angle := rng.randf() * TAU
			var center := anchor + Vector2.from_angle(angle) * rng.randf_range(ring.x, ring.y)
			if not _fits(kind, center):
				continue
			if attempts < 1000 and centers.any(func(q: Vector2) -> bool: return center.distance_to(q) < 5.0):
				continue
			centers.append(center)
			_node(kind, center, rng)
			var extra := mini(left - 1, rng.randi_range(1, 2))
			var placed := _scatter(kind, extra, rng, func() -> Vector2:
				return anchor + Vector2.from_angle(angle + rng.randf_range(-0.55, 0.55)) * rng.randf_range(ring.x, ring.y))
			left -= 1 + placed
			starter -= 1 + placed


func _where(kind: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for n in nodes.slice(_first):
		if n.kind == kind:
			out.append(Vector2(n.position.x, n.position.z))
	return out


func _ring_point(rng: RandomNumberGenerator, margin: int) -> Vector2:
	while true:
		var limit := _outer - margin
		var p := Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
		if maxf(absf(p.x), absf(p.y)) >= _inner + margin:
			return p
	return Vector2.INF


func _anywhere(rng: RandomNumberGenerator, h: int, min_r: float) -> Vector2:
	if _inner:
		return _ring_point(rng, 8)
	var p := Vector2(rng.randf_range(-h + 5, h - 5), rng.randf_range(-h + 5, h - 5))
	return p if p.length() >= min_r else Vector2.INF


## Places up to `count` of `kind` at points `spot` proposes (INF = no proposal); returns how many fitted.
func _scatter(kind: String, count: int, rng: RandomNumberGenerator, spot: Callable) -> int:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 80:
		tries += 1
		var p: Vector2 = spot.call()
		if _fits(kind, p):
			_node(kind, p, rng)
			placed += 1
	return placed


func _fits(kind: String, p: Vector2) -> bool:
	var h := _outer - 5
	if _inner and maxf(absf(p.x), absf(p.y)) < _inner + 1:
		return false
	for c in clearings:
		if p.distance_squared_to(c) < 121.0:
			return false
	if not p.is_finite() or absf(p.x) > h or absf(p.y) > h:
		return false
	if p.length() < (4.0 if LITTER.has(kind) else START_CLEAR) or nav.is_point_solid(cell(Vector3(p.x, 0, p.y))):
		return false
	var r: float = ROOM[kind]
	var b := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for t: Vector3 in _taken.get(b + Vector2i(dx, dz), []):
				if Vector2(t.x, t.y).distance_to(p) < t.z + r:
					return false
	return true


func _node(kind: String, p: Vector2, rng: RandomNumberGenerator) -> void:
	var b := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	if not _taken.has(b):
		_taken[b] = []
	_taken[b].append(Vector3(p.x, p.y, ROOM[kind]))
	var n := ResNode.new()
	n.name = "R%d" % nodes.size()
	n.setup(nodes.size(), kind, rng)
	n.position = Vector3(p.x, 0, p.y)
	add_child(n)
	nodes.append(n)
	if n.is_big():
		nav.set_point_solid(cell(n.position), true)
		invalidate_routes()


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


func _cliffs(rng: RandomNumberGenerator, h: int, visible_border: bool) -> void:
	for side in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		# Invisible barrier + fractured cliffs that read as the edge of the valley.
		if visible_border:
			_static(Vector3(h * 2 + 8, 30, 1), rot * Vector3(0, 15, -h - 0.5), Color(0, 0, 0, 0)).rotation.y = side * PI / 2.0
		var index := 0
		var x := -h - 4.0
		while x < h + 4.0:
			var w := rng.randf_range(6.0, 13.0)
			var tall := rng.randf_range(5.0, 15.0)
			if not visible_border:
				rng.randf()
				x += w * 0.85
				continue
			# Continuous ridgeline behind the individual fractured faces.
			tall += 6.0 + 3.0 * sin(x * 0.058 + side)
			var mi: MeshInstance3D = ResNode.Stone.model("cliff", index + side).place(self, Vector3(w, tall, 5))
			mi.position = rot * Vector3(x + w * 0.5, 0, -h - 5.1)
			index += 1
			mi.rotation.y = side * PI / 2.0 + rng.randf_range(-0.2, 0.2)
			x += w * 0.85


func _resource_sites(rng: RandomNumberGenerator) -> void:
	for i in 7:
		var a := i * TAU / 7.0 + rng.randf_range(-0.25, 0.25)
		var distance := rng.randf_range(22.0, 60.0)
		resource_sites.append(Vector2(cos(a), sin(a)) * distance)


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


# Half-metre cells preserve doorways. Search backwards so a sealed courtyard
# is explored before the much larger exterior. Each body size shares one grid.
func raid_route(start: Vector3, goal: Vector3, body: Dictionary) -> Dictionary:
	var dimensions := Vector2(body.radius, body.height)
	var a := Vector2i(roundi(start.x * 2), roundi(start.z * 2))
	var b := Vector2i(roundi(goal.x * 2), roundi(goal.z * 2))
	if not _routes.has(dimensions) or not _routes[dimensions].grid.region.has_point(a) or not _routes[dimensions].grid.region.has_point(b):
		var window := Rect2i(b - Vector2i(160, 160), Vector2i(321, 321)).expand(a).grow(12)
		_routes[dimensions] = _raid_grid(body.radius, body.height, window)
	var data: Dictionary = _routes[dimensions]
	var grid: AStarGrid2D = data.grid
	var points: Array[Vector3] = []
	var cells := grid.get_id_path(_nearest_free(grid, goal), _nearest_free(grid, start, true), true)
	cells.reverse()
	for c in cells:
		if data.walls.has(c):
			return {"points": points, "wall": data.walls[c]}
		points.append(Vector3(c.x, 0, c.y) * 0.5)
	return {"points": points, "wall": null}


func _nearest_free(grid: AStarGrid2D, p: Vector3, outside_wall := false) -> Vector2i:
	var base := Vector2i(roundi(p.x * 2), roundi(p.z * 2))
	var pos := Vector2(p.x, p.z)*2
	var best := base
	var distance := INF
	for r in 9:
		for x in range(-r, r+1):
			for z in range(-r, r+1):
				var c := base + Vector2i(x, z)
				if not grid.is_in_boundsv(c) or grid.is_point_solid(c):
					continue
				# A capsule touching a corner can round into its clearance margin.
				if outside_wall and grid.get_point_weight_scale(c) > 1.0:
					continue
				if Vector2(c).distance_squared_to(pos) < distance:
					best = c
					distance = Vector2(c).distance_squared_to(pos)
		if distance < INF:
			break
	return best


func _raid_grid(radius: float, height: float, window: Rect2i) -> Dictionary:
	var grid := AStarGrid2D.new()
	var h := Tuning.MAP_HALF * 2
	grid.region = window.intersection(Rect2i(-h, -h, h*2, h*2))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var walls := {}
	var bounds := grid.region.grow(8)
	for n: ResNode in nodes:
		if n.alive and n.is_big() and bounds.has_point(Vector2i(n.position.x * 2, n.position.z * 2)):
			var clearance := radius + (0.4 if n.kind == "tree" else n._size * 0.65) + 0.12
			for c in _near_cells(n.position, clearance):
				if grid.is_in_boundsv(c) and Vector2(c).distance_to(Vector2(n.position.x, n.position.z)*2) < clearance*2:
					grid.set_point_solid(c)
	for s: Structure in Game.inst.structures.all.values():
		var size: Vector3 = s.def().size
		if s.part == "heart" or s.position.y >= height or size.y + s.position.y <= 0.35 or s.get_shape_owners().is_empty():
			continue
		var half := Vector2(size.x, size.z)*0.5
		for c in _near_cells(s.position, half.length() + radius):
			if not grid.is_in_boundsv(c):
				continue
			var local := s.to_local(Vector3(c.x, 0, c.y)*0.5)
			if s.is_open and absf(local.x) + radius < s.def().opening.x*0.5 and height < s.position.y + Parts.BOARD + s.def().opening.y:
				continue
			if (Vector2(local.x, local.z).abs() - half).max(Vector2.ZERO).length() < radius + 0.04:
				walls[c] = s
				grid.set_point_weight_scale(c, 1000.0 + float(s.def().hp)/22.0)
	return {"grid": grid, "walls": walls}


func _near_cells(p: Vector3, reach: float) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(floori((p.x-reach)*2), ceili((p.x+reach)*2)+1):
		for z in range(floori((p.z-reach)*2), ceili((p.z+reach)*2)+1):
			cells.append(Vector2i(x, z))
	return cells


func invalidate_routes() -> void:
	route_revision += 1
	_routes.clear()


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
	if tool_id != "" and Game.inst.phase == Game.Phase.SETUP and not Net.sandbox:
		Game.inst.toast_to(p.pid, "Umieść artefakt, aby rozpocząć wycinkę i wydobycie")
		return
	var crit := n.on_weak(at)
	var damage := ResNode.weak_dmg if crit else 1
	if p.inv.improved(tool_id):
		damage = p.inv.iron_damage(tool_id, damage)
	n.hp -= damage
	if n.hp > 0:
		# The weak point shows after the first blow and moves each time it is struck.
		var w := n.weak
		if crit or not w.is_finite():
			w = n.roll_weak(p.global_position, _rng)
		_hit_fx.rpc(rid, n.hp, w, crit, at)
		return
	n.regrow_night = -1
	_deplete.rpc(rid, p.global_position, at)
	p.inv.give(d.item, d.n, true, false)
	if n.kind == "tree":
		var extra: String = ResNode.ForestTree.BONUS[n.species]
		if extra != "":
			p.inv.give(extra, 4 if extra == "hardwood" else 2, true, false)


@rpc("authority", "call_local", "reliable")
func _hit_fx(rid: int, hp: int, w: Vector2, crit: bool, at := Vector3.INF) -> void:
	var n := nodes[rid]
	n.hp = hp
	n.set_weak(w)
	# The range can display marks without striking any resource.
	if not at.is_finite():
		return
	n.shake()
	var point := _chips(n, at, crit)
	Sfx.at("timber_hit" if n.kind == "tree" else "mine", point, 2.0 if crit else 0.0, 1.09 if crit else 0.97)


func _chips(n: ResNode, at: Vector3, crit: bool) -> Vector3:
	var center := n.global_position + Vector3.UP
	var point := at if at.is_finite() and center.distance_to(at) < 4.0 else center
	var normal := (point - n.global_position).slide(Vector3.UP).normalized()
	preload("res://scripts/world/harvest_debris.gd").spawn(Game.inst.fx, point, normal, n.kind == "tree", crit)
	return point


@rpc("authority", "call_local", "reliable")
func _deplete(rid: int, from: Vector3, at: Vector3) -> void:
	var n := nodes[rid]
	if n.is_big():
		_chips(n, at, true)
	n.deplete(from)
	var cue: String = {"pebble": "pickup_stone", "branch": "pickup_wood", "herb": "pickup_herb", "bush": "pickup_fiber"}.get(n.kind, "rock_break")
	Sfx.at("tree_fall" if n.kind == "tree" else cue, n.global_position)
	if n.is_big():
		nav.set_point_solid(cell(n.position), false)
		invalidate_routes()


@rpc("authority", "call_local", "reliable")
func _regrow(rid: int) -> void:
	var n := nodes[rid]
	n.regrow()
	if n.is_big():
		nav.set_point_solid(cell(n.position), true)
		invalidate_routes()
