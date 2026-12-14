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
var ready_at := 0.0  ## Run time at which a bell, ballista or the artifact can act again.
var fire_t := -99.0  ## Burning tar, seconds left; negative = seconds since it went out (server).
var _leaves: Array[Node3D] = []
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
		"wall", "floor":
			_boards(v, s, d.color, p == "floor")
		"door", "gate":
			_entrance(v, body, d, dark)
		"slit":
			# Keep the slit at eye level on bare ground and on boards.
			var sill := 1.25
			var head := 1.95
			var side := (s.x - 1.5) * 0.5
			_frame(v, body, Vector3(s.x, sill, s.z), Vector3(0, sill * 0.5, 0), dark)
			_frame(v, body, Vector3(s.x, s.y - head, s.z), Vector3(0, (s.y + head) * 0.5, 0), dark)
			for sign_x: float in [-1.0, 1.0]:
				_frame(v, body, Vector3(side, head - sill, s.z),
					Vector3(sign_x * (s.x - side) * 0.5, (sill + head) * 0.5, 0), dark)
		"tar":
			Grey.box(v, Vector3(3, 0.05, 3), Vector3(0, 0.025, 0), Grey.flat(Color("14110f")))
			for i in 9:
				Grey.cyl(v, 0.22, 0.28, 0.07, Vector3(cos(i * 2.4) * (0.3 + i * 0.12), 0.04, sin(i * 2.4) * (0.3 + i * 0.12)), dark, 7)
		"ballista":
			Grey.cyl(v, 0.12, 0.5, 1.0, Vector3(0, 0.5, 0), dark, 5)
			Grey.box(v, Vector3(0.22, 0.16, 1.4), Vector3(0, 1.1, 0), mat)
			for x: float in [-1.0, 1.0]:
				Grey.box(v, Vector3(0.65, 0.1, 0.1), Vector3(x * 0.32, 1.15, -0.4), mat).rotation.y = -x * 0.45
			Grey.box(v, Vector3(0.06, 0.06, 1.3), Vector3(0, 1.22, -0.1), Grey.flat(Color("aab0b6")))
		"bell":
			for x: float in [-0.52, 0.52]:
				Grey.box(v, Vector3(0.14, 2.1, 0.14), Vector3(x, 1.05, 0), mat)
			Grey.box(v, Vector3(1.2, 0.14, 0.2), Vector3(0, 2.1, 0), dark)
			Grey.cyl(v, 0.16, 0.36, 0.6, Vector3(0, 1.65, 0), Grey.flat(Color("c9a53b")), 10)
			Grey.ball(v, 0.09, Vector3(0, 1.33, 0), dark)
		"shrine":
			Grey.box(v, Vector3(0.9, 0.5, 0.9), Vector3(0, 0.25, 0), mat)
			Grey.box(v, Vector3(0.5, 1.0, 0.3), Vector3(0, 1.0, 0.1), mat)
			Grey.ball(v, 0.2, Vector3(0, 1.1, -0.16), Grey.flat(Color("7fd08a"), 2.4))
			if body:
				_light(v, Color("7fd08a"), 0.9, 6.0, 1.3)
		"frost":
			Grey.cyl(v, 0.16, 0.32, 1.5, Vector3(0, 0.75, 0), mat, 6)
			for i in 3:
				Grey.box(v, Vector3(0.12, 0.8, 0.12), Vector3(0, 1.75, 0), Grey.flat(Color("8fd0ff"), 2.0)).rotation = Vector3(0.6, i * TAU / 3.0, 0)
			if body:
				_light(v, Color("8fd0ff"), 0.8, 6.0, 1.8)
		"portal":
			for x: float in [-0.75, 0.75]:
				Grey.box(v, Vector3(0.3, 2.2, 0.4), Vector3(x, 1.1, 0), mat)
			Grey.box(v, Vector3(1.8, 0.3, 0.4), Vector3(0, 2.25, 0), dark)
			Grey.box(v, Vector3(1.2, 2.0, 0.06), Vector3(0, 1.1, 0), Grey.flat(Color("a479e8"), 1.8))
			if body:
				_light(v, Color("a479e8"), 0.9, 6.0, 1.2)
		"stairs":
			# The top ends level with the surface of a floor joined to it, not with its underside.
			var top := s.y + Parts.BOARD
			var steps := 16
			var depth := s.z / steps
			for i in steps:
				var h := (i + 1) * top / steps
				Grey.box(v, Vector3(s.x, h, depth), Vector3(0, h * 0.5, s.z * 0.5 - (i + 0.5) * depth), dark)
			if body:
				var ramp := ConvexPolygonShape3D.new()
				var x := s.x * 0.5
				var z := s.z * 0.5
				ramp.points = PackedVector3Array([Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(-x, 0, -z),
					Vector3(x, 0, -z), Vector3(-x, top, -z), Vector3(x, top, -z)])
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
	if body and p not in ["door", "gate", "stairs", "slit"]:
		Grey.col_box(body, s, Vector3(0, s.y * 0.5, 0))


static func _boards(v: Node3D, size: Vector3, color: Color, horizontal := false) -> void:
	var count := roundi(size.x / 0.3)
	var edge := -size.x * 0.5
	for i in count:
		var next := size.x * (float(i + 1) / count - 0.5)
		if i + 1 < count:
			next += sin(i * 4.1) * 0.035
		var board := Vector3(next - edge, size.y, size.z)
		var offset := Vector3((edge + next) * 0.5, size.y * 0.5, 0)
		if not horizontal:
			board.z -= 0.012 * (i % 3)
		Grey.box(v, board, offset, Grey.flat(color.darkened(0.04 * ((i * 3) % 5))))
		edge = next


static func _frame(v: Node3D, body: Structure, size: Vector3, pos: Vector3, mat: Material) -> void:
	Grey.box(v, size, pos, mat)
	if body:
		Grey.col_box(body, size, pos)


static func _entrance(v: Node3D, body: Structure, d: Dictionary, dark: Material) -> void:
	var size: Vector3 = d.size
	var opening: Vector2 = d.opening
	var head := Parts.BOARD + opening.y
	var side := (size.x - opening.x) * 0.5
	_frame(v, body, Vector3(size.x, size.y - head, size.z), Vector3(0, (size.y + head) * 0.5, 0), dark)
	if side > 0.0:
		for sign_x: float in [-1.0, 1.0]:
			_frame(v, body, Vector3(side, head, size.z), Vector3(sign_x * (size.x - side) * 0.5, head * 0.5, 0), dark)
	var count := 2 if side == 0.0 else 1
	var width := opening.x / count
	for i in count:
		var direction := 1.0 if i == 0 else -1.0
		var hinge := Node3D.new()
		hinge.position.x = -direction * opening.x * 0.5
		v.add_child(hinge)
		var leaf := Node3D.new()
		leaf.position.x = direction * width * 0.5
		hinge.add_child(leaf)
		_boards(leaf, Vector3(width, head, 0.14), d.color)
		for y: float in [0.55, head - 0.5]:
			Grey.box(leaf, Vector3(width - 0.04, 0.14, 0.2), Vector3(0, y, 0), dark)
		for z: float in [-0.1, 0.1]:
			Grey.ball(leaf, 0.07, Vector3(direction * (width * 0.5 - 0.2), 1.15, z), Grey.flat(Color("c9a53b")))
		if body:
			body._leaves.append(hinge)
	if body:
		body._door_col = Grey.col_box(body, Vector3(opening.x, head, 0.14), Vector3(0, head * 0.5, 0))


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


## Seconds until this piece can be used again.
func wait() -> int:
	return ceili(maxf(0.0, ready_at - Game.inst.elapsed))


func prompt(p: Player) -> String:
	match part:
		"ballista":
			return "Balista: przeładowanie %d s" % wait() if wait() > 0 else "[E]  Wystrzel z balisty"
		"bell":
			return "Dzwon jeszcze drży: %d s" % wait() if wait() > 0 else "[E]  Uderz w dzwon"
		"portal":
			return "[E]  Przejdź przez portal"
		"heart":
			if p.knows("wrath") and Game.inst.hostile():
				return "Artefakt odpoczywa: %d s" % wait() if wait() > 0 else "[E]  Gniew artefaktu (kryształy: %d)" % Structures.WRATH_COST
		"door":
			return "[E]  Zamknij drzwi" if is_open else "[E]  Otwórz drzwi"
		"gate":
			return "[E]  Zamknij bramę" if is_open else "[E]  Otwórz bramę"
		"chest":
			return "[E]  Otwórz skrzynię"
	if def().has("station"):
		return "[E]  " + str(def().name)
	return ""


func interact(p: Player) -> void:
	match part:
		"ballista", "bell", "heart":
			Game.inst.structures.req_activate.rpc_id(1, sid, p.aim_dir())
		"portal":
			Game.inst.structures.walk_portal(self, p)
		"door", "gate":
			Game.inst.structures.req_toggle.rpc_id(1, sid)
		"chest":
			Game.inst.hud.open_inventory(sid)
		_:
			if def().has("station"):
				Game.inst.hud.open_inventory(-1)


## Flames over tar, on every peer.
func show_fire(seconds: float) -> void:
	var flames := Node3D.new()
	add_child(flames)
	for i in 10:
		Grey.cyl(flames, 0.0, 0.22, 0.7 + (i % 3) * 0.25, Vector3(cos(i * 2.4) * (0.2 + i * 0.12), 0.35, sin(i * 2.4) * (0.2 + i * 0.12)),
			Grey.flat(Color("ff7a2e"), 3.0), 5)
	_light(flames, Color("ff7a2e"), 2.0, 8.0, 1.0)
	var t := flames.create_tween()
	t.tween_interval(seconds - 0.4)
	t.tween_property(flames, "scale", Vector3(1, 0.05, 1), 0.4)
	t.tween_callback(flames.queue_free)


func set_open(v: bool) -> void:
	is_open = v
	var tween := create_tween().set_parallel()
	for i in _leaves.size():
		var angle := -1.7 if i == 0 else 1.7
		tween.tween_property(_leaves[i], "rotation:y", angle if v else 0.0, 0.25)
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
