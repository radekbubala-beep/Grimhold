extends Node
## Run twice with -- host and -- client.
##   godot --headless --path . res://tests/raid_coop.tscn -- host|client

var _fails := 0
var _role := ""


func _ready() -> void:
	if get_parent() != get_tree().root or name != "CoopDriver":
		var me: Node = get_script().new()
		me.name = "CoopDriver"
		get_tree().root.add_child.call_deferred(me)
		return
	_role = OS.get_cmdline_user_args()[0]
	if _role == "host":
		await _host()
	else:
		await _client()
	print("[%s] RESULT %d failed" % [_role, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func ok(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
	print("[%s] %s %s" % [_role, "ok  " if cond else "FAIL", what])


func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Waits until cond() holds; false on timeout.
func until(cond: Callable, limit := 10.0) -> bool:
	var t := 0.0
	while t < limit:
		if cond.call():
			return true
		await secs(0.1)
		t += 0.1
	return false


func ready_as(cls: String) -> void:
	var loadout := Callable(Net, "set_my_loadout")
	if loadout.get_argument_count() == 3:
		loadout.call(cls, [], true)
	else:
		loadout.call(cls, true)


func _host() -> void:
	ok(Net.host() == OK, "host nasluchuje")
	await secs(0.3)
	ok(await until(func() -> bool: return Net.players.size() == 2, 15.0), "klient dolacza do lobby")
	ready_as("warrior")
	ok(await until(func() -> bool: return Net.everyone_ready()), "ready")
	Net.start_match()
	ok(await until(func() -> bool: return Game.inst != null and Game.inst.started, 20.0), "match")
	var g := Game.inst
	var other: Player
	for p: Player in g.players.values():
		if p != g.me():
			other = p
	g.structures.place("heart", Vector3(0,0,4), 0)
	g.start_night()
	g.raid.active = false
	await secs(0.35)
	var start := other.position + (other.position - g.me().position).normalized()*5.0
	var enemy := g.raid.spawn_at("ghoul", start)
	await secs(0.9)
	ok(enemy._target == other and enemy.position.distance_to(start) > 1, "host pursues remote player")
	await secs(1.0)


func _client() -> void:
	await secs(1.0)
	ok(Net.join("127.0.0.1") == OK, "join")
	ok(await until(func() -> bool: return Net.players.size() == 2), "lobby")
	ready_as("mage")
	ok(await until(func() -> bool: return Game.inst != null and Game.inst.started, 20.0), "match")
	var g := Game.inst
	ok(await until(func() -> bool: return not g.raid.all.is_empty()), "spawn")
	var enemy: Enemy = g.raid.all.values()[0]
	var start := enemy.position
	await secs(0.8)
	ok(enemy._target == null and enemy.position.distance_to(start) > 1, "client interpolates host pursuit")
	await secs(0.65)
