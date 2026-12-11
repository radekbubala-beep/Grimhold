class_name Drops
extends Node3D
## Items lying on the ground. Loot is picked up by walking over it; items dropped by hand need [E].

const PICK_RADIUS := 1.7

var all := {}  ## id -> Drop
var _next := 1
var _t := 0.0


class Drop:
	extends StaticBody3D
	var did := 0
	var item := ""
	var n := 1
	var manual := false
	var vis: MeshInstance3D

	func prompt(_p: Player) -> String:
		return "[E]  Podnieś: %s ×%d" % [Items.get_name_of(item), n]

	func interact(_p: Player) -> void:
		Game.inst.drops.req_pick.rpc_id(1, did)

	func _process(_delta: float) -> void:
		vis.rotation.y = Time.get_ticks_msec() * 0.0015
		vis.position.y = 0.45 + sin(Time.get_ticks_msec() * 0.003 + did) * 0.07


## Host.
func spawn(item: String, n: int, pos: Vector3, manual := false) -> void:
	var id := _next
	_next += 1
	_spawn.rpc(id, item, n, pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), manual)


@rpc("authority", "call_local", "reliable")
func _spawn(id: int, item: String, n: int, pos: Vector3, manual: bool) -> void:
	var d := Drop.new()
	d.did = id
	d.item = item
	d.n = n
	d.manual = manual
	d.collision_layer = Tuning.L_ITEM
	d.collision_mask = 0
	d.position = pos
	d.vis = Grey.box(d, Vector3.ONE * 0.32, Vector3(0, 0.45, 0), Grey.flat(Items.DB[item].color, 0.6))
	Grey.col_box(d, Vector3.ONE * 0.7, Vector3(0, 0.4, 0))
	add_child(d)
	all[id] = d


@rpc("any_peer", "call_local", "reliable")
func req_pick(id: int) -> void:
	if multiplayer.is_server() and all.has(id):
		var p := Game.inst.sender_player()
		if p and not p.downed and p.global_position.distance_to(all[id].position) < 5.0:
			_pick(id, p)


func _pick(id: int, p: Player) -> void:
	var d: Drop = all[id]
	if not p.inv.box.fits(d.item, d.n):
		return
	_remove.rpc(id)
	p.inv.give(d.item, d.n)


@rpc("authority", "call_local", "reliable")
func _remove(id: int) -> void:
	if all.has(id):
		all[id].queue_free()
		all.erase(id)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	for id: int in all.keys():
		var d: Drop = all[id]
		if d.manual:
			continue
		for p: Player in Game.inst.players.values():
			if not p.downed and not p.offline and p.global_position.distance_to(d.position) < PICK_RADIUS:
				_pick(id, p)
				break
