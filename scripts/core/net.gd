extends Node
## Autoload. Session + lobby. The host is authoritative; solo is simply a host without a network peer.

signal roster_changed
signal session_failed(message: String)
signal all_loaded

const PORT := 24910
const MAX_PLAYERS := 4
const PROTOCOL := 11
const Avatar := preload("res://scripts/player/avatar.gd")
const LOBBY := "res://scenes/lobby.tscn"
const MENU := "res://scenes/main_menu.tscn"
const GAME := "res://scenes/game.tscn"

var players := {}  ## pid -> {name, cls, abil, perks, tree, ready}
var tempo := 0
var in_match := false
var match_seed := 0
var online := false
var sandbox := false  ## Test range: solo run with developer tools. Never touches the real profile.
var sandbox_profile := "all"  ## "all" or "test", see Settings.PROFILES.
var _menu_profile := "mine"  ## Comes back after the test range.
var sandbox_cls := "warrior"
var message := ""  ## Shown once by the main menu.
var _loaded := {}


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _drop("Nie udało się połączyć z hostem."))
	multiplayer.server_disconnected.connect(func() -> void: _drop("Host zakończył sesję."))


func my_id() -> int:
	return multiplayer.get_unique_id()


func me() -> Dictionary:
	return players.get(my_id(), _fresh_info())


func is_host() -> bool:
	return multiplayer.is_server()


func _fresh_info() -> Dictionary:
	return {"avatar": Avatar.current, "name": Settings.player_name, "cls": "warrior",
		"abil": Classes.default_abilities("warrior", []), "perks": [], "tree": [], "ready": false}


func start_solo() -> void:
	leave()
	players = {1: _fresh_info()}
	get_tree().change_scene_to_file(LOBBY)


## Debug builds only: straight into a run with developer tools (see Devtools). -1 = random map.
func start_sandbox(map_seed := -1) -> void:
	if not OS.is_debug_build():
		return
	leave()
	sandbox = true
	_menu_profile = Settings.profile_mode
	Settings.use_profile(sandbox_profile)
	var info := _fresh_info()
	info.cls = sandbox_cls
	info.perks = Settings.perks(sandbox_cls).duplicate()
	info.abil = Classes.default_abilities(sandbox_cls, info.perks)
	info.tree = Settings.profile.tree.duplicate()
	_begin(map_seed if map_seed >= 0 else randi(), {1: info}, 0)


func host() -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	players = {1: _fresh_info()}
	get_tree().change_scene_to_file(LOBBY)
	return OK


func join(ip: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	return OK


func leave() -> void:
	if sandbox:
		if Game.inst:
			Game.inst.settle()
		Settings.use_profile(_menu_profile)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	in_match = false
	online = false
	sandbox = false


func leave_to_menu() -> void:
	leave()
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU)


func _drop(text: String) -> void:
	var was_waiting := players.is_empty()
	leave()
	if was_waiting:
		session_failed.emit(text)
		return
	message = text
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU)


func _on_connected() -> void:
	_register.rpc_id(1, PROTOCOL, Settings.player_name, Avatar.current)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server() or not players.has(id):
		return
	if in_match:
		# The avatar stays in the world (GDD ch. 8), it only stops acting.
		_loaded[id] = true
		if Game.inst:
			Game.inst.mark_offline.rpc(id)
		_check_loaded()
	else:
		players.erase(id)
		_sync.rpc(players, tempo)


@rpc("any_peer", "reliable")
func _register(protocol: int, nick: String, avatar: Array = []) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL or in_match or players.size() >= MAX_PLAYERS:
		_refused.rpc_id(id, "Host ma inną wersję gry." if protocol != PROTOCOL else "Podejście już trwa albo drużyna jest pełna.")
		return
	var info := _fresh_info()
	info.avatar = Avatar.checked(avatar)
	nick = nick.strip_edges().left(20)
	info.name = nick if nick != "" else "Gracz %d" % (players.size() + 1)
	players[id] = info
	_sync.rpc(players, tempo)
	_enter_lobby.rpc_id(id)


@rpc("authority", "reliable")
func _refused(text: String) -> void:
	_drop(text)


@rpc("authority", "reliable")
func _enter_lobby() -> void:
	get_tree().change_scene_to_file(LOBBY)


@rpc("authority", "call_local", "reliable")
func _sync(roster: Dictionary, new_tempo: int) -> void:
	players = roster
	tempo = new_tempo
	roster_changed.emit()


func set_my_loadout(cls: String, abil: Array, ready_flag: bool) -> void:
	_set_loadout.rpc_id(1, cls, abil, ready_flag, Settings.perks(cls), Settings.profile.tree)


@rpc("any_peer", "call_local", "reliable")
func _set_loadout(cls: String, abil: Array, ready_flag: bool, perks: Array, tree: Array) -> void:
	if not multiplayer.is_server() or in_match:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or not Classes.DB.has(cls):
		return
	players[id].cls = cls
	players[id].perks = Mastery.valid(cls, perks)
	players[id].abil = Classes.valid_abilities(cls, abil, players[id].perks)
	players[id].tree = tree.duplicate()
	players[id].ready = ready_flag
	_sync.rpc(players, tempo)


func set_tempo(i: int) -> void:
	if multiplayer.is_server():
		_sync.rpc(players, clampi(i, 0, Tuning.TEMPOS.size() - 1))


func everyone_ready() -> bool:
	for id: int in players:
		if id != 1 and not players[id].ready:
			return false
	return true


func start_match() -> void:
	if not multiplayer.is_server() or not everyone_ready():
		return
	_begin.rpc(randi(), players, tempo)


@rpc("authority", "call_local", "reliable")
func _begin(new_seed: int, roster: Dictionary, new_tempo: int) -> void:
	match_seed = new_seed
	players = roster
	tempo = new_tempo
	in_match = true
	_loaded.clear()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.is_server():
		multiplayer.multiplayer_peer.refuse_new_connections = true
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME)


func report_loaded() -> void:
	_report_loaded.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _report_loaded() -> void:
	if multiplayer.is_server():
		_loaded[multiplayer.get_remote_sender_id()] = true
		_check_loaded()


func _check_loaded() -> void:
	for id: int in players:
		if not _loaded.has(id):
			return
	all_loaded.emit()


## Host only: everybody goes back to the class selection.
func return_to_lobby() -> void:
	if sandbox:
		start_sandbox()
		return
	if multiplayer.is_server():
		_to_lobby.rpc()


@rpc("authority", "call_local", "reliable")
func _to_lobby() -> void:
	in_match = false
	get_tree().paused = false
	if multiplayer.is_server():
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			multiplayer.multiplayer_peer.refuse_new_connections = false
			var alive := multiplayer.get_peers()
			for id: int in players.keys():
				if id != 1 and id not in alive:
					players.erase(id)
		for id: int in players:
			players[id].ready = false
		_sync.rpc(players, tempo)
	get_tree().change_scene_to_file(LOBBY)
