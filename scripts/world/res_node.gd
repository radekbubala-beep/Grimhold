class_name ResNode
extends StaticBody3D
## Harvestable tree / rock / bush. State changes only through World RPCs.
## Trees and rocks are slow to fell but pay out a big pile at the end. After the first blow a glowing weak point
## (an X on bark, a glowing seam on stone) shows near the striker: hitting it does WEAK_DMG damage and moves it.

const ForestTree := preload("res://scripts/world/forest_tree.gd")
const Forage := preload("res://scripts/world/forage.gd")
const Stone := preload("res://scripts/world/stone.gd")
const KINDS := {
	"tree": {"name": "Drzewo", "tool": "axe", "hits": 49, "item": "wood", "n": 16, "basic": true},
	"rock": {"name": "Skała", "tool": "pick", "hits": 52, "item": "stone", "n": 13, "basic": true},
	"bush": {"name": "Krzew włókna", "tool": "", "hits": 1, "item": "fiber", "n": 2, "basic": true},
	"herb": {"name": "Zioła", "tool": "", "hits": 1, "item": "herb", "n": 1, "basic": true},
	"iron": {"name": "Ruda żelaza", "tool": "pick", "hits": 67, "item": "iron", "n": 8, "basic": false},
	"crystal": {"name": "Kryształ klątwy", "tool": "pick", "hits": 28, "item": "crystal", "n": 8, "basic": false},
	"branch": {"name": "Gałązka", "tool": "", "hits": 1, "item": "wood", "n": 1, "basic": true},
	"pebble": {"name": "Kamień", "tool": "", "hits": 1, "item": "stone", "n": 1, "basic": true},
}

var rid := 0
var kind := "tree"
var species := -1
var hp := 1
var alive := true
var regrow_night := -1
## Weak point in local space: x = angle round the trunk, y = height. INF until the first blow.
var weak := Vector2.INF
## Damage of a blow on the weak point; the Poligon can change it.
static var weak_dmg := 3
const WEAK_R := 0.45
var _vis := Node3D.new()
var _stone_shape: ConcavePolygonShape3D
var _size := 1.0
var _trunk := 5.0
var _mark: Node3D
var _pulse: Tween


func setup(id: int, k: String, rng: RandomNumberGenerator) -> void:
	rid = id
	kind = k
	hp = hits()
	collision_mask = 0
	add_child(_vis)
	rotation.y = rng.randf() * TAU
	var s := rng.randf_range(0.85, 1.2)
	_size = s
	match k:
		"tree":
			collision_layer = Tuning.L_RES
			var h := rng.randf_range(4.5, 7.0)
			_trunk = h
			# Reuse the same three world RNG draws so later resources keep their positions.
			species = id % ForestTree.NAMES.size()
			ForestTree.new().plant(_vis, species, s, h)
			Grey.col_cyl(self, 0.4, h, Vector3(0, h * 0.5, 0))
		"rock", "iron", "crystal":
			collision_layer = Tuning.L_RES
			var model = Stone.model(k, id)
			model.place(_vis, Vector3.ONE * s)
			_stone_shape = model.shape
			var col := CollisionShape3D.new()
			col.shape = _stone_shape
			col.scale = Vector3.ONE * s
			add_child(col)
		"branch":
			collision_layer = Tuning.L_ITEM
			Forage.new().place(_vis, k, id, s)
			Grey.col_cyl(self, 0.55, 0.4, Vector3(0, 0.2, 0))
		"pebble":
			collision_layer = Tuning.L_ITEM
			Stone.model(k, id).place(_vis, Vector3.ONE * s)
			Grey.col_cyl(self, 0.45, 0.4, Vector3(0, 0.2, 0))
		"bush", "herb":
			collision_layer = Tuning.L_ITEM
			Forage.new().place(_vis, k, id, s)
			Grey.col_cyl(self, 0.5, 0.9, Vector3(0, 0.45, 0))
	for mesh in _vis.get_children():
		if mesh is GeometryInstance3D:
			mesh.visibility_range_end = 230.0 if is_big() else 92.0
			if kind == "tree":
				mesh.visibility_range_end = 174.0
			mesh.visibility_range_end_margin = 24.0
			mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if kind == "tree":
		_vis.add_child(ForestTree.horizon(_vis.get_child(0)))


func _build_mark() -> void:
	_mark = Node3D.new()
	_vis.add_child(_mark)
	_mark.hide()
	var wood := kind == "tree"
	var rim := Grey.flat(Color("66321e") if wood else Color("31313c"))
	var core := Grey.flat(Color("ffbe70") if wood else Color("9ee8ff"), 1.15)
	# Tapered notches with a dark lip keep the centre readable in daylight.
	for i in 4:
		var angle := PI * (0.25 + 0.5 * i) if wood else PI * 0.5 * i + 0.13
		var axis := Vector3.UP.rotated(Vector3.BACK, angle)
		for layer in 2:
			var r := 0.035 if layer == 0 else 0.019
			var center := axis * 0.086 + Vector3.BACK * (0.022 + 0.021 * layer)
			var shard := Grey.cyl(_mark, 0.003, r, 0.19, center, rim if layer == 0 else core, 4)
			shard.rotation.z = angle
			shard.scale.z = 0.48


## Point on the surface for a weak point at the given angle / height, local to this node.
func weak_spot(w: Vector2) -> Vector3:
	var d := Vector3(cos(w.x), 0.0, sin(w.x))
	if kind == "tree":
		return d * ForestTree.mark_radius(w, _trunk) + Vector3.UP * w.y
	return _stone_hit(w).origin


## Cast from outside so the mark follows the nearest exposed facet, including ore.
func _stone_hit(w: Vector2) -> Transform3D:
	var d := Vector3(cos(w.x), 0, sin(w.x))
	var o := Vector3.UP * w.y / _size + d * 2.0
	var faces := _stone_shape.get_faces()
	var point := o - d * 2.0
	var normal := d
	for i in range(0, faces.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(o, -d, faces[i], faces[i + 1], faces[i + 2])
		if hit != null and d.dot(hit) > d.dot(point):
			point = hit
			normal = (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
	return Transform3D(Basis.looking_at(-normal), point * _size)


## Server: a fresh weak point on the side facing the striker, never quite where it was.
func roll_weak(from: Vector3, rng: RandomNumberGenerator) -> Vector2:
	var l := to_local(from)
	var base := atan2(l.z, l.x)
	var a := base + rng.randf_range(-1.0, 1.0)
	if weak.is_finite() and absf(angle_difference(a, weak.x)) < 0.45:
		a = base + (0.7 if angle_difference(weak.x, base) < 0.0 else -0.7)
	var y := rng.randf_range(0.8, minf(1.8, _trunk * 0.4)) if kind == "tree" else rng.randf_range(0.3, 0.75)
	return Vector2(a, y)


## True when a blow landing at this world point strikes the weak point.
## Measured round the surface and up it, not straight through, so the collision shape may sit inside the mesh.
func on_weak(at: Vector3) -> bool:
	if not alive or not weak.is_finite() or not at.is_finite():
		return false
	var l := to_local(at)
	# Keep the original angular tolerance for chopping, independent of the thicker bark.
	var spot := weak_spot(weak) if kind == "tree" else _mark.position
	var radius := lerpf(0.34, 0.2, weak.y / _trunk) + 0.01 if kind == "tree" else Vector2(spot.x, spot.z).length()
	var arc := absf(angle_difference(atan2(l.z, l.x), weak.x)) * radius
	return arc < WEAK_R and absf(l.y - spot.y) < WEAK_R


func set_weak(w: Vector2) -> void:
	weak = w
	if not _mark and w.is_finite() and alive and is_big():
		_build_mark()
	if not _mark:
		return
	if _pulse:
		_pulse.kill()
	if not w.is_finite() or not alive:
		_mark.hide()
		return
	if kind == "tree":
		_mark.position = weak_spot(w)
		_mark.rotation = Vector3(0, PI / 2.0 - w.x, 0)
	else:
		_mark.transform = _stone_hit(w)
	_mark.show()
	_mark.scale = Vector3.ONE * 0.4
	if is_inside_tree():
		_pulse = create_tween()
		_pulse.tween_property(_mark, "scale", Vector3.ONE * 1.15, 0.12)
		_pulse.tween_property(_mark, "scale", Vector3.ONE, 0.1)
		_pulse.tween_interval(0.5)
		_pulse.tween_property(_mark, "scale", Vector3.ONE * 1.1, 0.35)
		_pulse.tween_property(_mark, "scale", Vector3.ONE, 0.35)
		_pulse.set_loops()


## Swings needed at the chosen game tempo.
func hits() -> int:
	return roundi(KINDS[kind].hits * float(Tuning.TEMPOS[Net.tempo].gather)) if is_big() else 1


func is_big() -> bool:
	return KINDS[kind].tool != ""


func prompt(p: Player) -> String:
	if not alive:
		return ""
	if not is_big():
		return "[E]  Zbierz: " + KINDS[kind].name
	var axe: bool = KINDS[kind].tool == "axe"
	if not p.inv.has_tool(KINDS[kind].tool):
		var label: String = KINDS[kind].name
		if axe:
			label = ForestTree.NAMES[species]
			if ForestTree.BONUS[species] != "":
				label += "  ·  " + Items.get_name_of(ForestTree.BONUS[species])
		return "%s  ·  wytwórz %s [Tab]" % [label, "siekierę" if axe else "kilof"]
	return ""  ## With the right tool in the bag there is nothing to say: the glowing mark speaks for itself.


func interact(_p: Player) -> void:
	if alive and not is_big():
		Game.inst.world.req_hit.rpc_id(1, rid, "")


func shake() -> void:
	var t := create_tween()
	t.tween_property(_vis, "rotation:z", 0.05, 0.05)
	t.tween_property(_vis, "rotation:z", -0.04, 0.07)
	t.tween_property(_vis, "rotation:z", 0.0, 0.08)


func deplete(from: Vector3) -> void:
	alive = false
	set_weak(Vector2.INF)
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	var t := create_tween()
	if kind == "tree":
		# Falls away from the player who cut it.
		var away := (global_position - from) * Vector3(1, 0, 1)
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		var axis := Vector3.UP.cross(away).normalized()
		var start := _vis.global_basis
		t.tween_method(func(a: float) -> void: _vis.global_basis = start.rotated(axis, a), 0.0, PI * 0.48, 1.1) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_interval(0.4)
	t.tween_property(_vis, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(_vis.hide)


func regrow() -> void:
	alive = true
	hp = hits()
	set_weak(Vector2.INF)
	_vis.show()
	_vis.basis = Basis.IDENTITY
	_vis.scale = Vector3.ONE * 0.1
	create_tween().tween_property(_vis, "scale", Vector3.ONE, 0.8)
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", false)
