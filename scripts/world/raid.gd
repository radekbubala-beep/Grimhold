class_name Raid
extends Node3D
## Night director: schedules independent reinforcements and irregular assaults.

const SNAP := 1.0 / 12.0
const DIR_NAMES: Array[String] = ["wschodu", "południowego wschodu", "południa", "południowego zachodu",
	"zachodu", "północnego zachodu", "północy", "północnego wschodu"]
const HINTS: Array[String] = [
	"Od strony %s dobiega przeciągłe wycie…",
	"Ptaki zrywają się i uciekają od %s…",
	"Artefakt drży. Coś budzi się od strony %s…",
]

var all := {}  ## eid -> Enemy
var client_left := 0
var active := false
var _queue: Array = []  ## [{t, kind, dir, wave}] sorted by t
var _dirs: Array[float] = []
const DAWN_SECONDS := 3.0
var _length := 0.0
var _patrol_at := 0.0
var _next := 1
var _snap_t := 0.0
var _traps: Array = []
var _zones: Array = []


# --- Planning (host) ----------------------------------------------------------------

## Picks tomorrow's directions early so that the dusk hint can be truthful.
func prepare(n: int) -> void:
	_dirs.clear()
	var first := randf() * TAU
	for i in mini(2 + n / 3, 4):
		_dirs.append(first + i * TAU / mini(2 + n / 3, 4) + randf_range(-0.25, 0.25))


## Vague on purpose: names only one of the directions.
func hint() -> String:
	var i := wrapi(roundi(_dirs[0] / (TAU / 8.0)), 0, 8)
	return HINTS.pick_random() % DIR_NAMES[i]


func begin(n: int, length: float, event: String) -> void:
	_queue.clear()
	_length = length
	_patrol_at = 3.0
	active = true
	var extra := mini(4, (n - 1) / 2) + int(event == "blood")
	var waves := mini(6, n + 3) + maxi(0, extra - 1)
	var boss := n >= 2 and randf() < minf(0.75, (n - 1) * 0.08)
	var finale := length - minf(30.0, length * 0.18)
	for w in waves:
		var progress := float(w) / (waves - 1)
		var last := w == waves - 1
		var start := finale * (1.15 * progress - 0.15 * progress * progress)
		if w > 0 and not last:
			start += randf_range(-0.22, 0.22) * finale / (waves - 1)
		var count := randi_range(3, 5) + int(progress * 3) + extra / 2
		if n <= 5:
			count = 3 + (n-1)/2 + int(progress * 2)
		if last:
			count = 4 + n if n <= 5 else randi_range(9, 12) + extra / 2
			start -= (count - 1) * 0.25
		var flank := randi_range(0, _dirs.size() - 1) if w else 0
		var split := last or randf() < progress * 0.75
		for i in count:
			var kind := "ghoul" if n == 1 else _roll(n)
			if w == 0 and i == 0:
				kind = "ghoul"
			elif boss and last and i == 1:
				kind = "boss"
			elif i == 2 and w >= waves - 2:
				kind = "spitter" if n == 1 else "brute"
			elif n >= 2 and i == 3 and split:
				kind = "stalker"
			var dir := _dirs[(flank + (i if split else 0)) % _dirs.size()]
			_queue.append({"t": start + i * 0.25, "kind": kind, "dir": dir, "wave": i == 0})


func _roll(n: int) -> String:
	if n == 1:
		return "ghoul" # Two scheduled archers, no random ranged stacks.
	n = mini(n, 6) # Keep hunters and melee escorts in late raids.
	var weights := {"ghoul": 60.0, "stalker": 30.0, "spitter": 10.0 + 6.0 * n, "brute": -6.0 + 6.0 * n}
	var sum := 0.0
	for k: String in weights:
		sum += maxf(0.0, weights[k])
	var r := randf() * sum
	for k: String in weights:
		r -= maxf(0.0, weights[k])
		if r <= 0.0:
			return k
	return "ghoul"


## Dawn never counts as a kill. The colossus retreats intact.
@rpc("authority", "call_local", "reliable")
func sunrise() -> void:
	for e: Enemy in all.values():
		if e.dummy:
			continue
		all.erase(e.eid)
		e.dead = true
		e.collision_layer = 0
		e.set_physics_process(false)
		e._bar.hide()
		var t := e.create_tween()
		t.tween_interval(0.4 + (e.eid % 11) * 0.08)
		if e.kind == "boss":
			t.tween_property(e, "position:y", e.position.y - float(e.def().height) * 1.5, 1.5)
		else:
			var light := Color("ffe4a0")
			t.tween_callback(Game.inst.fx.burst.bind(e.center(), light, 5))
			for mesh: MeshInstance3D in e.find_children("*", "MeshInstance3D", true, false):
				t.parallel().tween_property(mesh, "transparency", 1.0, 1.3)
			t.tween_callback(Game.inst.fx.burst.bind(e.center(), light, 9))
		t.tween_callback(e.queue_free)


## Enemies still to come or alive.
func left() -> int:
	return _queue.size() + all.size() if multiplayer.is_server() else client_left


func stop() -> void:
	active = false
	_queue.clear()


func kill_all() -> void:
	_queue.clear()
	for e: Enemy in all.values():
		e.take(99999.0, 0)


func nearest(p: Vector3, r: float, skip: Array = []) -> Enemy:
	var best: Enemy = null
	for e: Enemy in all.values():
		var d := e.center().distance_to(p)
		if d < r and not e.dead and e not in skip:
			best = e
			r = d
	return best


func within(p: Vector3, r: float) -> Array:
	return all.values().filter(func(e: Enemy) -> bool:
		return not e.dead and e.global_position.distance_to(p) < r + float(e.def().radius))


# --- Host tick ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var g := Game.inst
	if active and g.phase == Game.Phase.NIGHT and g.clock > 0.0 and not Devtools.on("clock"):
		var now := _length - g.clock
		while not _queue.is_empty() and float(_queue[0].t) <= now:
			var e: Dictionary = _queue.pop_front()
			# Drop excess arrivals at capacity instead of delaying the next assault.
			if all.size() >= Tuning.MAX_ALIVE_ENEMIES:
				continue
			if e.wave:
				g.toast_all("Nadciąga fala!", true)
			spawn(e.kind, e.dir)
		if now >= _patrol_at or all.is_empty():
			var intensity := now / _length
			var level := 1.0 - 1.0 / (1.0 + 0.12 * (g.night - 1))
			var target := 6 + roundi(6 * intensity + 10 * level)
			if g.night <= 6:
				target = 2 + g.night + roundi((1 + g.night) * intensity)
			var count := 2 if all.is_empty() or (all.size() < 3 and randf() < level) else 1
			var dir: float = _dirs.pick_random()
			for i in mini(count, target - all.size()):
				spawn(_roll(g.night), dir)
			var interval := lerpf(7.0, 3.2, intensity) * (1.0 - 0.4 * level)
			if g.night <= 6:
				interval = lerpf(9.0, 6.0, intensity) - 0.6 * (g.night - 1)
			_patrol_at = now + interval * randf_range(0.8, 1.2)
	_tick_traps(delta)
	_tick_zones(delta)
	_snap_t -= delta
	if _snap_t <= 0.0 and not all.is_empty():
		_snap_t = SNAP
		var ids := PackedInt32Array()
		var pos := PackedVector3Array()
		var yaw := PackedFloat32Array()
		var fl := PackedByteArray()
		for e: Enemy in all.values():
			ids.append(e.eid)
			pos.append(e.global_position)
			yaw.append(e.rotation.y)
			fl.append(e.flags)
		_snapshot.rpc(ids, pos, yaw, fl)


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, fl: PackedByteArray) -> void:
	for i in ids.size():
		if all.has(ids[i]):
			var e: Enemy = all[ids[i]]
			e.net_pos = pos[i]
			e.net_yaw = yaw[i]
			e.flags = fl[i]


func spawn(kind: String, dir := -1.0) -> void:
	var g := Game.inst
	var heart := g.structures.heart()
	var c: Vector3 = heart.position if heart else Vector3.ZERO
	if dir < 0.0:
		dir = randf() * TAU
	var a := dir + randf_range(-0.25, 0.25)
	var edge := Tuning.MAP_HALF - 5.0
	var p := c + Vector3(cos(a), 0, sin(a)) * randf_range(44.0, 52.0)
	var cell := g.world.open_cell(Vector3(clampf(p.x, -edge, edge), 0, clampf(p.z, -edge, edge)))
	spawn_at(kind, Vector3(cell.x + 0.5, 0, cell.y + 0.5))
	if kind == "boss":
		g.toast_all("%s wychodzi z mroku!" % Bestiary.DB.boss.name, true)


func spawn_at(kind: String, pos: Vector3) -> Enemy:
	var n := maxi(1, Game.inst.night)
	var eid := _next
	_next += 1
	_spawn.rpc(eid, kind, pos, float(Bestiary.hp_for(kind, n)), Bestiary.dmg_mult(n))
	return all[eid]


@rpc("authority", "call_local", "reliable")
func _spawn(eid: int, kind: String, pos: Vector3, hp: float, power: float) -> void:
	var e := Enemy.new()
	e.name = "E%d" % eid
	e.setup(eid, kind, hp, power)
	e.position = pos
	e.net_pos = pos
	add_child(e)
	all[eid] = e
	if kind == "boss":
		Sfx.play("boss")


@rpc("authority", "call_local", "reliable")
func hurt(eid: int, hp: float, amount: int, push := Vector3.ZERO) -> void:
	if all.has(eid):
		all[eid].show_hp(hp, push)
		Sfx.at("hit", all[eid].center())
		Game.inst.fx.number(all[eid].center(), amount)


@rpc("authority", "call_local", "unreliable")
func telegraph(eid: int) -> void:
	if all.has(eid):
		all[eid].telegraph()
		Sfx.at(all[eid].kind, all[eid].center())


func kill(e: Enemy, by: int) -> void:
	var g := Game.inst
	g.stats.kills += 1
	if g.players.has(by):
		g.players[by].on_kill(e)
	var pos := e.global_position
	if e.kind == "boss":
		g.drops.spawn("crystal", 6, pos)
		g.drops.spawn("iron", 6, pos + Vector3(0.8, 0, 0))
		g.drops.spawn("rawhide", 3, pos - Vector3(0.8, 0, 0))
	elif randf() < 0.2:
		var loot: String = ["fiber", "herb", "fiber", "iron", "crystal"].pick_random()
		g.drops.spawn(loot, 1, pos)
	_die.rpc(e.eid)


@rpc("authority", "call_local", "reliable")
func _die(eid: int) -> void:
	if not all.has(eid):
		return
	var e: Enemy = all[eid]
	all.erase(eid)
	Game.inst.gain_mastery(Progress.KILL_POINTS.get(e.kind, 2))
	Sfx.at(e.kind + "_fall", e.center(), 0.0, 1.0, 120.0 if e.kind == "boss" else 45.0)
	Game.inst.fx.burst(e.center(), e.def().color)
	e.dead = true
	e.collision_layer = 0
	e.set_physics_process(false)
	e._bar.hide()
	var t := e.create_tween()
	var duration := 0.56 if e.kind in ["boss", "brute"] else 0.34
	t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(e._vis, "rotation:z" if e.kind == "stalker" else "rotation:x", 1.35, duration)
	t.tween_property(e._vis, "position:y", -float(e.def().height)*0.46, 0.24)
	t.tween_callback(e.queue_free)


# --- Traps and healing circles (host logic, visuals through Fx) ------------------------

func add_trap(p: Vector3, by: int, dmg: float) -> void:
	var id := randi()
	_traps.append({"pos": p, "by": by, "dmg": dmg, "id": id, "t": 60.0})
	Game.inst.fx.play.rpc("trap", p, {"id": id})


func _tick_traps(dt: float) -> void:
	for t: Dictionary in _traps.duplicate():
		t.t -= dt
		var hits := within(t.pos, 0.9)
		if not hits.is_empty():
			var p: Player = Game.inst.players.get(t.by)
			var caught := hits.slice(0, 1)
			if p and p.perk("nets"):
				caught = within(t.pos, 3.0)
				Game.inst.fx.play.rpc("ring", t.pos, {"r": 3.0, "c": Color("9a9c9e")})
			for e: Enemy in caught:
				e.root(4.0)
				e.take(t.dmg, t.by)
		if not hits.is_empty() or t.t <= 0.0:
			Game.inst.fx.play.rpc("untrap", t.pos, {"id": t.id})
			_traps.erase(t)


func add_heal_zone(p: Vector3, r: float, seconds: float, per_tick: float, by: Player = null) -> void:
	_zones.append({"pos": p, "r": r, "t": seconds, "tick": 0.0, "heal": per_tick,
		"refill": by != null and by.perk("wellspring"), "sanctuary": by != null and by.perk("sanctuary")})
	Game.inst.fx.play.rpc("zone", p, {"r": r, "t": seconds, "c": Color("7fd08a")})


## Burning ground.
func add_fire_zone(p: Vector3, r: float, seconds: float, dps: float, by: int) -> void:
	_zones.append({"pos": p, "r": r, "t": seconds, "tick": 0.0, "burn": dps, "by": by})
	Game.inst.fx.play.rpc("zone", p, {"r": r, "t": seconds, "c": Color("ff7a2e"), "quiet": true})


## Snowstorm: hurts and slows. With "stormeye" it walks with the mage.
func add_blizzard(p: Vector3, seconds: float, dmg: float, by: Player) -> void:
	_zones.append({"pos": by.global_position if by.perk("stormeye") else p, "r": 5.0, "t": seconds, "tick": 0.0,
		"frost": dmg, "by": by.pid, "follow": by if by.perk("stormeye") else null})


func _tick_zones(dt: float) -> void:
	for z: Dictionary in _zones.duplicate():
		z.t -= dt
		z.tick -= dt
		if z.tick <= 0.0:
			z.tick = 0.5
			if z.has("frost"):
				if is_instance_valid(z.follow):
					z.pos = z.follow.global_position
				Game.inst.fx.play.rpc("ring", z.pos, {"r": z.r, "c": Color("8fd0ff")})
				for e: Enemy in within(z.pos, z.r):
					e.slow(0.4, 1.0)
					e.take(z.frost, z.by)
			elif z.has("burn"):
				for e: Enemy in within(z.pos, z.r):
					e.burn(z.burn, 1.0, z.by)
			else:
				_tick_heal(z)
		if z.t <= 0.0:
			_zones.erase(z)


func _tick_heal(z: Dictionary) -> void:
	for p: Player in Game.inst.players.values():
		if p.global_position.distance_to(z.pos) >= z.r or p.offline:
			continue
		if p.downed:
			if z.sanctuary:
				p.restore(p.max_hp * 0.3)
			continue
		p.heal(z.heal)
		if z.refill:
			p.refill(2.0, 8.0)
	if z.sanctuary:
		for e: Enemy in within(z.pos, z.r):
			e.shove(((e.global_position - z.pos) * Vector3(1, 0, 1)).normalized() * 7.0)
