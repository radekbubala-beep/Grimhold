class_name Structure
extends StaticBody3D
## One built piece. Lives on every peer; hp and state are pushed by Structures.

var sid := 0
var part := "wall"
var hp := 100.0
var support := 1.0
var is_open := false
var links: Array[int] = []  ## sids touching this piece (server)
var cooldown := 0.0
var _door: Node3D
var _door_col: CollisionShape3D
var _glow: MeshInstance3D
var _vis := Node3D.new()


func def() -> Dictionary:
	return Parts.DB[part]


func setup(id: int, p: String) -> void:
	sid = id
	part = p
	hp = def().hp
	collision_layer = Tuning.L_BUILD
	collision_mask = 0
	add_child(_vis)
	build_visual(_vis, p, self)
	match p:
		"torch", "forge":
			Sfx.attach_loop(self, "torch", 0.0, 12.0)
		"heart":
			Sfx.attach_loop(self, "heart", 0.0, 16.0)


## Visual shared by the real piece and (without body) by the placement ghost.
static func build_visual(v: Node3D, p: String, body: Structure = null) -> void:
	var d: Dictionary = Parts.DB[p]
	var s: Vector3 = d.size
	var mat := Grey.grid(d.color, true, 0.5)
	var dark := Grey.flat(Color(d.color).darkened(0.35))
	match p:
		"gate":
			for x: float in [-0.9, 0.9]:
				Grey.box(v, Vector3(0.2, 2, 0.25), Vector3(x, 1, 0), dark)
			Grey.box(v, Vector3(1.6, 0.1, 0.25), Vector3(0, 1.95, 0), dark)
			var hinge := Node3D.new()
			hinge.position = Vector3(-0.8, 0, 0)
			v.add_child(hinge)
			Grey.box(hinge, Vector3(1.6, 1.9, 0.12), Vector3(0.8, 0.95, 0), mat)
			Grey.ball(hinge, 0.07, Vector3(1.4, 0.9, 0.1), Grey.flat(Color("c9a53b")))
			if body:
				for x: float in [-0.9, 0.9]:
					Grey.col_box(body, Vector3(0.2, 2, 0.25), Vector3(x, 1, 0))
				# The lintel does not collide: on a floor it would hang lower than a head.
				body._door = hinge
				body._door_col = Grey.col_box(body, Vector3(1.6, 2.0, 0.2), Vector3(0, 1.0, 0))
		"stairs":
			# The top ends level with the surface of a floor joined to it, not with its underside.
			var top: float = s.y + Parts.DB["floor"].size.y
			for i in 8:
				var h := (i + 1) * top / 8.0
				Grey.box(v, Vector3(2, h, 0.25), Vector3(0, h * 0.5, 0.875 - i * 0.25), mat)
			if body:
				var ramp := ConvexPolygonShape3D.new()
				ramp.points = PackedVector3Array([Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(-1, 0, -1),
					Vector3(1, 0, -1), Vector3(-1, top, -1), Vector3(1, top, -1)])
				Grey.col(body, ramp, Vector3.ZERO)
		"spikes":
			for i in 5:
				var sp := Grey.cyl(v, 0.0, 0.09, 1.1, Vector3(-0.8 + i * 0.4, 0.42, 0), mat, 5)
				sp.rotation.x = 0.7 if i % 2 == 0 else -0.7
			Grey.box(v, Vector3(2, 0.12, 0.12), Vector3(0, 0.3, 0), dark)
		"torch":
			Grey.cyl(v, 0.06, 0.06, 1.3, Vector3(0, 0.65, 0), dark)
			Grey.ball(v, 0.13, Vector3(0, 1.4, 0), Grey.flat(Color("ffb35a"), 3.0))
			if body:
				_light(v, Color("ff9d4a"), 1.5, 11.0, 1.6)
		"chest":
			Grey.box(v, Vector3(1.2, 0.55, 0.7), Vector3(0, 0.275, 0), mat)
			Grey.box(v, Vector3(1.24, 0.22, 0.74), Vector3(0, 0.66, 0), dark)
			Grey.box(v, Vector3(0.16, 0.2, 0.06), Vector3(0, 0.5, 0.38), Grey.flat(Color("c9a53b")))
		"workbench":
			Grey.box(v, Vector3(1.6, 0.14, 0.8), Vector3(0, 0.88, 0), mat)
			for c: Vector2 in [Vector2(-0.7, -0.3), Vector2(0.7, -0.3), Vector2(-0.7, 0.3), Vector2(0.7, 0.3)]:
				Grey.box(v, Vector3(0.12, 0.82, 0.12), Vector3(c.x, 0.41, c.y), dark)
			Grey.box(v, Vector3(0.5, 0.06, 0.12), Vector3(0.2, 0.98, 0), Grey.flat(Color("9a9c9e")))
		"forge":
			Grey.box(v, Vector3(1.4, 0.8, 1.0), Vector3(0, 0.4, 0), mat)
			Grey.box(v, Vector3(0.8, 0.1, 0.6), Vector3(0, 0.82, 0), Grey.flat(Color("ff7a2e"), 2.0))
			Grey.box(v, Vector3(0.35, 1.1, 0.35), Vector3(0.5, 1.2, -0.3), dark)
			if body:
				_light(v, Color("ff7a2e"), 1.0, 5.0, 1.3)
		"alchemy":
			Grey.box(v, Vector3(1.2, 0.85, 0.8), Vector3(0, 0.425, 0), mat)
			Grey.ball(v, 0.18, Vector3(-0.3, 1.0, 0), Grey.flat(Color("c8463c"), 0.6))
			Grey.ball(v, 0.14, Vector3(0.25, 0.97, 0.1), Grey.flat(Color("7dff9a"), 0.6))
		"turret":
			Grey.cyl(v, 0.3, 0.45, 1.5, Vector3(0, 0.75, 0), mat, 6)
			var gem := Grey.box(v, Vector3(0.32, 0.5, 0.32), Vector3(0, 1.9, 0), Grey.flat(Color("b48cff"), 2.2))
			gem.rotation = Vector3(0.6, 0.4, 0.6)
			if body:
				_light(v, Color("a479e8"), 0.8, 5.0, 1.9)
		"heart":
			Grey.cyl(v, 0.65, 0.85, 0.5, Vector3(0, 0.25, 0), Grey.grid(Color("3c3a40"), true, 0.5), 6)
			var core := Grey.box(v, Vector3(0.55, 0.9, 0.55), Vector3(0, 1.35, 0), Grey.flat_unique(Color("9a5cf0"), 2.4))
			core.rotation = Vector3(0.62, 0.0, 0.62)
			if body:
				body._glow = core
				_light(v, Color("8f5cf0"), 2.4, 13.0, 1.6)
		_:
			Grey.box(v, s, Vector3(0, s.y * 0.5, 0), mat)
	if body and p not in ["gate", "stairs"]:
		Grey.col_box(body, s, Vector3(0, s.y * 0.5, 0))


static func _light(v: Node3D, c: Color, energy: float, reach: float, y: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.position.y = y
	v.add_child(l)


func _process(delta: float) -> void:
	if _glow:
		_glow.rotate_y(delta * 0.7)
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003)
		(_glow.material_override as StandardMaterial3D).emission_energy_multiplier = 1.4 + beat * 1.8


func prompt(_p: Player) -> String:
	match part:
		"gate":
			return "[E]  Zamknij bramę" if is_open else "[E]  Otwórz bramę"
		"chest":
			return "[E]  Otwórz skrzynię"
	if def().has("station"):
		return "[E]  " + str(def().name)
	return ""


func interact(_p: Player) -> void:
	match part:
		"gate":
			Game.inst.structures.req_toggle.rpc_id(1, sid)
		"chest":
			Game.inst.hud.open_inventory(sid)
		_:
			if def().has("station"):
				Game.inst.hud.open_inventory(-1)


func set_open(v: bool) -> void:
	is_open = v
	create_tween().tween_property(_door, "rotation:y", -1.7 if v else 0.0, 0.25)
	_door_col.set_deferred("disabled", v)


func blocks() -> bool:
	return def().get("blocks", false) and not is_open


func shake() -> void:
	var t := create_tween()
	t.tween_property(_vis, "position:x", 0.05, 0.04)
	t.tween_property(_vis, "position:x", -0.04, 0.05)
	t.tween_property(_vis, "position:x", 0.0, 0.05)


## Placement animation when hammered in.
func pop() -> void:
	_vis.scale = Vector3(1.0, 0.7, 1.0)
	create_tween().tween_property(_vis, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func collapse() -> void:
	collision_layer = 0
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	var t := create_tween()
	t.tween_property(_vis, "scale", Vector3(1.05, 0.05, 1.05), 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(queue_free)


## Point of this piece nearest to p (world space). Used for melee range checks.
func closest_point(p: Vector3) -> Vector3:
	var s: Vector3 = def().size
	var l := to_local(p)
	l = l.clamp(Vector3(-s.x * 0.5, 0, -s.z * 0.5), Vector3(s.x * 0.5, s.y, s.z * 0.5))
	return to_global(l)


func ground_cells() -> Array:
	var out := []
	if position.y > 1.2:
		return out
	var s: Vector3 = def().size
	var nx := maxi(1, ceili(s.x / 0.5))
	var nz := maxi(1, ceili(s.z / 0.5))
	for i in nx + 1:
		for j in nz + 1:
			# Stay slightly inside so a wall on a grid line does not leak into the neighbouring row.
			var g := to_global(Vector3((float(i) / nx - 0.5) * (s.x - 0.1), 0, (float(j) / nz - 0.5) * (s.z - 0.1)))
			var c := Vector2i(floori(g.x), floori(g.z))
			if c not in out:
				out.append(c)
	return out
