class_name Game
extends Node3D
## Root of a run. Owns the phase clock (host authoritative) and the systems as fixed-name children,
## so RPC paths are identical on every peer.

enum Phase { SETUP, DAY, NIGHT, OVER }

const RunSave := preload("res://scripts/world/run_save.gd")
const Wildlife := preload("res://scripts/world/wildlife.gd")
const EVENT_NAMES := {"": "", "mist": "Magiczna mgła", "blood": "Krwawy księżyc"}

static var inst: Game

var phase := Phase.SETUP
var clock := 0.0  ## Seconds left in the current phase.
var night := 0  ## Night in progress, or the last one finished.
var event := ""
var started := false  ## Every peer finished loading.
var elapsed := 0.0
var stats := {"nights": 0, "kills": 0, "built": 0, "time": 0.0}
var players := {}  ## pid -> Player

var world: World
var wildlife: Wildlife
var structures: Structures
var raid: Raid
var drops: Drops
var shots: Shots
var fx: Fx
var sky: SkyCycle
var hud: Hud
var tools: Devtools  ## Only on the test range.

var _dawn_pending := false
var _sync_t := 0.0
var _hinted := false
var _paid := false  ## The run has been written to the profile.
var _settled := false
var _test := false  ## Test range with everything unlocked: the run counts for nothing.
var _my_cls := ""
var _mastery_gained := 0
var _pending_rewards := {}  ## pid -> options (server)


func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	settle()
	if inst == self:
		inst = null


## Writes the run to the profile, once. The test range calls it before the profile is switched back.
func settle() -> void:
	if _test or _settled:
		return
	_settled = true
	# Leaving early still pays for the nights survived.
	var survived := night - int(phase == Phase.NIGHT)
	if not _paid and survived > 0:
		Settings.record_run({"nights": survived, "kills": stats.kills, "cls": _my_cls, "party": players.size()})
	else:
		Settings.save_profile()


func _ready() -> void:
	sky = _add(SkyCycle.new(), "Sky")
	world = _add(World.new(), "World")
	structures = _add(Structures.new(), "Structures")
	raid = _add(Raid.new(), "Raid")
	drops = _add(Drops.new(), "Drops")
	shots = _add(Shots.new(), "Shots")
	fx = _add(Fx.new(), "Fx")
	world.legacy_core = not RunSave.pending.is_empty() and RunSave.pending.get("legacy_core", true)
	world.generate(Net.match_seed, structures)
	wildlife = _add(Wildlife.new(), "Wildlife")
	wildlife.populate(world, Net.match_seed)
	sky.add_grove_mist(world.groves)
	var ids: Array = Net.players.keys()
	ids.sort()
	for i in ids.size():
		var p := Player.new()
		p.setup(ids[i], Net.players[ids[i]])
		p.position = Vector3(cos(i * TAU / 4.0), 0.1, sin(i * TAU / 4.0)) * 2.0
		_add(p, "P%d" % ids[i])
		players[ids[i]] = p
	_test = Net.sandbox and Settings.profile_mode == "all"
	_my_cls = me().cls
	hud = _add(Hud.new(), "Hud")
	if Net.sandbox:
		tools = _add(Devtools.new(), "Devtools")
	Net.all_loaded.connect(_on_all_loaded, CONNECT_ONE_SHOT)
	Net.report_loaded()


func _add(n: Node, node_name: String) -> Node:
	n.name = node_name
	add_child(n)
	return n


func _on_all_loaded() -> void:
	if multiplayer.is_server():
		_go.rpc()


@rpc("authority", "call_local", "reliable")
func _go() -> void:
	started = true
	if multiplayer.is_server():
		for p: Player in players.values():
			p.inv.starting_kit()
		if tools:
			tools.begin()
		elif not RunSave.pending.is_empty() and not Net.online:
			RunSave.restore(self)


func me() -> Player:
	return players.get(multiplayer.get_unique_id())


## Player who sent the RPC being handled.
func sender_player() -> Player:
	var id := multiplayer.get_remote_sender_id()
	return players.get(id if id != 0 else multiplayer.get_unique_id())


## Monsters and turrets act. The test range stages fights in daylight too.
func hostile() -> bool:
	return phase == Phase.NIGHT or (Net.sandbox and phase == Phase.DAY)


func tempo() -> Dictionary:
	return Tuning.TEMPOS[Net.tempo]


# --- Clock ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if started and phase != Phase.OVER:
		elapsed += delta
	if (phase == Phase.DAY or phase == Phase.NIGHT) and not Devtools.on("clock"):
		clock = maxf(0.0, clock - delta)
	var frac := 1.0 - clock / float(tempo().day) if phase == Phase.DAY else 0.0
	sky.show_state(phase == Phase.NIGHT or (phase == Phase.OVER and stats.get("at_night", false)), frac, event, delta)
	if not multiplayer.is_server() or not started:
		return
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 1.0
		_sync_clock.rpc(phase, night, clock, raid.left())
	match phase:
		Phase.DAY:
			if _dawn_pending and clock <= float(tempo().day) - Raid.DAWN_SECONDS:
				_finish_dawn()
			if clock <= 90.0 and not _hinted:
				_hinted = true
				toast_all(raid.hint())
			if clock <= 0.000001:
				start_night()
		Phase.NIGHT:
			if clock <= 0.000001:
				end_night()


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_clock(stage: int, n: int, t: float, enemies_left: int) -> void:
	if stage != phase or n != night:
		return
	clock = t
	raid.client_left = enemies_left


@rpc("authority", "call_local", "reliable")
func _set_phase(new_phase: int, t: float, n: int, ev: String) -> void:
	phase = new_phase as Phase
	raid.client_left = 0
	_dawn_pending = false
	match phase:
		Phase.DAY:
			Sfx.play("awaken" if n == 0 else "dawn")
			stats.nights = n
		Phase.NIGHT:
			Sfx.play("horn")
		Phase.OVER:
			Sfx.play("defeat")
	clock = t
	night = n
	event = ev
	if hud:
		hud.on_phase()


## Server: called once the cursed artifact stands.
func heart_placed() -> void:
	if phase != Phase.SETUP:
		return
	raid.prepare(1)
	_set_phase.rpc(Phase.DAY, tempo().day, 0, "")


## Server.
func start_night(forced_event := "?") -> void:
	if phase != Phase.DAY:
		return
	var roll := randf()
	var ev := ""
	if night > 0:
		ev = "mist" if roll < 0.15 else ("blood" if roll < 0.3 else "")
	if forced_event != "?":
		ev = forced_event
	_set_phase.rpc(Phase.NIGHT, tempo().night, night + 1, ev)
	raid.begin(night, tempo().night, ev)


## Server.
func end_night() -> void:
	if not multiplayer.is_server() or phase != Phase.NIGHT or (clock > 0.000001 and not Net.sandbox):
		return
	raid.stop()
	var survivors := raid.all.size()
	raid.prepare(night + 1)
	_hinted = false
	_set_phase.rpc(Phase.DAY, tempo().day, night, "")
	if survivors > 0:
		raid.sunrise.rpc()
		_dawn_pending = true
	else:
		_finish_dawn()


@rpc("authority", "call_local", "reliable")
func _save_dawn() -> void:
	gain_mastery(Progress.dawn_points(night))
	Settings.save_profile()


func _finish_dawn() -> void:
	_dawn_pending = false
	structures.heal_heart()
	for p: Player in players.values():
		p.restore(p.max_hp)
		if not p.offline:
			var options := Rewards.roll(p.cls, night)
			_pending_rewards[p.pid] = options
			_offer.rpc_id(p.pid, options)
	_save_dawn.rpc()


@rpc("authority", "call_local", "reliable")
func _offer(options: Array) -> void:
	hud.show_rewards(options)


@rpc("any_peer", "call_local", "reliable")
func pick_reward(i: int) -> void:
	if not multiplayer.is_server():
		return
	var p := sender_player()
	if p == null or not _pending_rewards.has(p.pid):
		return
	var options: Array = _pending_rewards[p.pid]
	_pending_rewards.erase(p.pid)
	if i >= 0 and i < options.size():
		p.inv.give(options[i].id, options[i].n)


# --- End of the run -------------------------------------------------------------

## Server: everybody is down -> the run is lost.
func check_wipe() -> void:
	if phase == Phase.OVER:
		return
	for p: Player in players.values():
		if not p.downed and not p.offline:
			return
	game_over("Cała drużyna poległa.")


## Server.
func game_over(reason: String) -> void:
	if phase == Phase.OVER:
		return
	stats.time = elapsed
	stats.at_night = phase == Phase.NIGHT
	raid.stop()
	_set_phase.rpc(Phase.OVER, 0.0, night, event)
	_over.rpc(reason, stats)


@rpc("authority", "call_local", "reliable")
func _over(reason: String, final_stats: Dictionary) -> void:
	stats = final_stats
	stats.cls = me().cls
	stats.party = players.size()
	stats.mastery = _mastery_gained
	_paid = true
	var earned := 0 if _test else Settings.record_run(stats)
	hud.show_game_over(reason, stats, earned)


@rpc("authority", "call_local", "reliable")
func mark_offline(pid: int) -> void:
	var p: Player = players.get(pid)
	if p == null:
		return
	p.offline = true
	hud.toast("%s utracił(a) połączenie" % p.nick)
	if multiplayer.is_server():
		check_wipe()


## Every peer, for its own class: the whole team learns from every kill and every dawn.
func gain_mastery(points: int) -> void:
	if _test or _settled or phase == Phase.OVER:
		return
	_mastery_gained += points
	if not Settings.add_mastery(_my_cls, points):
		return
	Sfx.play("awaken")
	hud.toast("Maestria %d! Masz punkt do wydania: wciśnij [K]." % Settings.mastery_level(_my_cls))


# --- Messages -------------------------------------------------------------------

func toast_to(pid: int, text: String) -> void:
	if not players[pid].offline:
		_toast.rpc_id(pid, text, false)


func toast_all(text: String, big := false) -> void:
	_toast.rpc(text, big)


@rpc("authority", "call_local", "reliable")
func _toast(text: String, big: bool) -> void:
	hud.toast(text, big)
	if big:
		Sfx.play("horn", -3.0, 1.2)


# --- Playtest shortcuts (host, debug builds) --------------------------------------

func dev(cmd: String) -> void:
	if not OS.is_debug_build() or not multiplayer.is_server():
		return
	match cmd:
		"skip":
			clock = 1.0 if phase == Phase.DAY else clock
			if phase == Phase.NIGHT:
				raid.kill_all()
		"items":
			for id: String in ["wood", "stone", "fiber", "iron", "herb", "crystal"]:
				me().inv.give(id, 30)
		"boss":
			if phase == Phase.NIGHT:
				raid.spawn("boss")
	_sync_clock.rpc(phase, night, clock, raid.left())
