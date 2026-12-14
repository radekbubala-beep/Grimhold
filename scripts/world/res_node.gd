class_name ResNode
extends StaticBody3D
## Harvestable tree / rock / bush. State changes only through World RPCs.
## Trees and rocks are slow to fell but pay out a big pile at the end. After the first blow a glowing weak point
## (an X on bark, a glowing seam on stone) shows near the striker: hitting it does WEAK_DMG damage and moves it.

const KINDS := {
	"tree": {"name": "Drzewo", "tool": "axe", "hits": 18, "item": "wood", "n": 16, "basic": true},
	"rock": {"name": "Skała", "tool": "pick", "hits": 21, "item": "stone", "n": 13, "basic": true},
	"bush": {"name": "Krzew włókna", "tool": "", "hits": 1, "item": "fiber", "n": 2, "basic": true},
	"herb": {"name": "Zioła", "tool": "", "hits": 1, "item": "herb", "n": 1, "basic": true},
	"iron": {"name": "Ruda żelaza", "tool": "pick", "hits": 28, "item": "iron", "n": 8, "basic": false},
	"crystal": {"name": "Kryształ klątwy", "tool": "pick", "hits": 28, "item": "crystal", "n": 8, "basic": false},
	"branch": {"name": "Gałązka", "tool": "", "hits": 1, "item": "wood", "n": 1, "basic": true},
	"pebble": {"name": "Kamień", "tool": "", "hits": 1, "item": "stone", "n": 1, "basic": true},
}

var rid := 0
var kind := "tree"
var hp := 1
var alive := true
var regrow_night := -1
## Weak point in local space: x = angle round the trunk, y = height. INF until the first blow.
var weak := Vector2.INF
## Damage of a blow on the weak point; the Poligon can change it.
static var weak_dmg := 3
const WEAK_R := 0.45
var _vis := Node3D.new()
var _size := 1.0
var _trunk := 5.0
var _mark := Node3D.new()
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
			Grey.cyl(_vis, 0.2, 0.34, h, Vector3(0, h * 0.5, 0), Grey.flat(Color("5b4a3a")))
			for i in 3:
				Grey.cyl(_vis, 0.0, 1.9 - i * 0.45, 1.9, Vector3(0, h * 0.5 + 0.6 + i * 1.1, 0), Grey.flat(Color("46543f").darkened(i * 0.06)), 7)
			Grey.col_cyl(self, 0.4, h, Vector3(0, h * 0.5, 0))
		"rock", "iron", "crystal":
			collision_layer = Tuning.L_RES
			Grey.ball(_vis, 0.95 * s, Vector3(0, 0.35, 0), Grey.flat(Color("74777a")))
			Grey.ball(_vis, 0.6 * s, Vector3(0.6, 0.2, 0.25), Grey.flat(Color("676a6d")))
			if k != "rock":
				var mat := Grey.flat(Color("b0714a"), 0.15) if k == "iron" else Grey.flat(Color("a479e8"), 1.4)
				for i in 5:
					var shard := Grey.box(_vis, Vector3(0.22, 0.7 if k == "crystal" else 0.3, 0.22),
						Vector3(cos(i * 1.3) * 0.55, 0.8 + (i % 2) * 0.25, sin(i * 1.3) * 0.55), mat)
					shard.rotation = Vector3(i * 0.3, i, 0.4)
			Grey.col_cyl(self, 1.0 * s, 1.4, Vector3(0, 0.7, 0))
		"branch":
			collision_layer = Tuning.L_ITEM
			var bark := Grey.flat(Color("9a744a"))
			Grey.cyl(_vis, 0.035, 0.06, 1.1 * s, Vector3(0, 0.07, 0), bark, 6).rotation.x = PI / 2.0
			Grey.cyl(_vis, 0.02, 0.035, 0.45, Vector3(0.15, 0.1, -0.12), bark, 5).rotation = Vector3(PI / 2.0, -0.8, 0)
			Grey.cyl(_vis, 0.015, 0.03, 0.35, Vector3(-0.12, 0.08, 0.1), bark, 5).rotation = Vector3(PI / 2.0, 0.9, 0)
			Grey.col_cyl(self, 0.55, 0.4, Vector3(0, 0.2, 0))
		"pebble":
			collision_layer = Tuning.L_ITEM
			Grey.ball(_vis, 0.2 * s, Vector3(0, 0.1, 0), Grey.flat(Color("a3a6a8")))
			Grey.ball(_vis, 0.12 * s, Vector3(0.2, 0.06, 0.08), Grey.flat(Color("8e9194")))
			Grey.col_cyl(self, 0.45, 0.4, Vector3(0, 0.2, 0))
		_:
			# Walk-through, picked by hand.
			collision_layer = Tuning.L_ITEM
			var c := Color("8f9a58") if k == "bush" else Color("5da27a")
			for i in 6:
				var blade := Grey.cyl(_vis, 0.0, 0.12, 0.8 if k == "bush" else 0.45, Vector3(cos(i) * 0.22, 0.35, sin(i) * 0.22), Grey.flat(c), 4)
				blade.rotation = Vector3(sin(i) * 0.5, 0, -cos(i) * 0.5)
			if k == "herb":
				Grey.ball(_vis, 0.1, Vector3(0, 0.6, 0), Grey.flat(Color("bfe8cf"), 0.5))
			Grey.col_cyl(self, 0.5, 0.9, Vector3(0, 0.45, 0))
	if is_big():
		_build_mark()


func _build_mark() -> void:
	_vis.add_child(_mark)
	_mark.hide()
	var glow := Grey.flat(Color("ffcf4a"), 2.5)
	if kind == "tree":
		# A cut-in X on the bark, like a woodsman's mark.
		for side: float in [1.0, -1.0]:
			Grey.box(_mark, Vector3(0.07, 0.42, 0.04), Vector3(0, 0, 0.02), glow).rotation.z = side * PI / 4.0
	else:
		var seam := Grey.cyl(_mark, 0.2, 0.2, 0.05, Vector3(0, 0, 0.02), glow, 10)
		seam.rotation.x = PI / 2.0
		Grey.cyl(_mark, 0.09, 0.09, 0.07, Vector3(0, 0, 0.03), Grey.flat(Color("fff2c0"), 4.0), 8).rotation.x = PI / 2.0


## Point on the surface for a weak point at the given angle / height, local to this node.
func weak_spot(w: Vector2) -> Vector3:
	var d := Vector3(cos(w.x), 0.0, sin(w.x))
	if kind == "tree":
		return d * (lerpf(0.34, 0.2, w.y / _trunk) + 0.01) + Vector3.UP * w.y
	# Outermost of the two boulders along the ray from the rock's axis.
	var o := Vector3(0, w.y, 0)
	var r := 0.2
	for b: Array in [[Vector3(0, 0.35, 0), 0.95 * _size], [Vector3(0.6, 0.2, 0.25), 0.6 * _size]]:
		var oc: Vector3 = o - b[0]
		var half := oc.dot(d)
		var rad: float = b[1]
		var disc := half * half - (oc.length_squared() - rad * rad)
		if disc >= 0.0:
			r = maxf(r, -half + sqrt(disc))
	return o + d * r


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
	var spot := weak_spot(weak)
	var arc := absf(angle_difference(atan2(l.z, l.x), weak.x)) * Vector2(spot.x, spot.z).length()
	return arc < WEAK_R and absf(l.y - spot.y) < WEAK_R


func set_weak(w: Vector2) -> void:
	weak = w
	if _pulse:
		_pulse.kill()
	if not w.is_finite() or not alive:
		_mark.hide()
		return
	_mark.position = weak_spot(w)
	_mark.rotation = Vector3(0, PI / 2.0 - w.x, 0)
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
		return "%s  ·  wytwórz %s [Tab]" % [KINDS[kind].name, "siekierę" if axe else "kilof"]
	var left := "  ·  %d%%" % roundi(100.0 * hp / hits()) if hp < hits() else ""
	var tip := "  ·  celuj w świecący znak" if weak.is_finite() else ""
	return "%s  ·  %s%s%s" % [KINDS[kind].name, "siekiera [2]" if axe else "kilof [3]", left, tip]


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
