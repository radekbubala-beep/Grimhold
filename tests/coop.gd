extends Node
## Two-process co-op test, driven by tests/run_coop.sh.
##   godot --headless --path . res://tests/coop.tscn -- host|client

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


func _host() -> void:
	ok(Net.host() == OK, "host nasluchuje")
	await secs(0.3)
	ok(await until(func() -> bool: return Net.players.size() == 2, 15.0), "klient dolacza do lobby")
	Settings.profile.mastery = {}
	Settings.profile.perks = {}
	Settings.profile.tree = []
	Net.set_my_loadout("warrior", Classes.default_abilities("warrior", Mastery.path_nodes("warrior", 0)), true)
	ok(await until(func() -> bool: return Net.everyone_ready()), "klient gotowy")
	Net.start_match()
	ok(await until(func() -> bool: return Game.inst != null and Game.inst.started), "obie strony wczytane")
	var g := Game.inst
	var other: Player = null
	for p: Player in g.players.values():
		if p != g.me():
			other = p
	ok(other != null and other.cls == "mage", "klient gra magiem")
	ok(g.me().abil == ["charge"] and other.abil.size() == 3, "maestria kazdego gracza osobno")
	ok(other.knows("shrine") and not g.me().knows("shrine"), "drzewko kazdego gracza osobno")
	# What the client's body holds, model or greybox alike (the mage has a model since 13.12.2026).
	ok(other._body.in_hands() == ["", ""], "postac klienta bez broni")
	other.inv.full_kit()
	await secs(0.1)
	ok(other._body.in_hands() != ["", ""], "postac klienta z bronia (%s)" % [other._body.in_hands()])
	g.me().inv.gear.chest = "chest_3"
	g.me().inv.push()
	ok(await until(func() -> bool: return g.phase == Game.Phase.DAY), "klient umieszcza artefakt")
	ok(await until(func() -> bool: return other.inv.box.count("wood") >= ResNode.KINDS.tree.n), "klient scina drzewo")
	ok(other._body.held == "axe" and other._body._grip.visible, "host widzi siekiere w rece klienta")
	ok(await until(func() -> bool: return g.structures.all.size() == 2), "klient stawia sciane")
	await secs(0.5)
	g.start_night()
	await secs(0.5)
	g.raid._queue.clear()
	g.raid.spawn("ghoul", 0.0)
	var e: Enemy = g.raid.all.values()[0]
	e.global_position = other.global_position + Vector3(0, 0, -4)
	e.hp = 400.0
	e.max_hp = 400.0
	e.root(60.0)
	e._cd = 60.0
	g.me().learn(["whirl"])
	ok(g.me().abil == ["charge", "whirl"], "awans hosta w trakcie gry")
	ok(await until(func() -> bool: return e.hp < 400.0), "zaklecie klienta rani potwora hosta")
	# Downed client is revived by the host.
	other.hurt(9999.0, Vector3.ZERO)
	ok(other.downed and g.phase == Game.Phase.NIGHT, "klient pada, gra trwa")
	await secs(1.0)
	g.me().global_position = other.global_position + Vector3(1.5, 0, 0)
	await secs(0.3)
	other.req_revive.rpc_id(1)
	ok(not other.downed and other.hp > 0.0, "host podnosi klienta")
	await secs(1.0)
	e.take(1e6, 0)
	await secs(0.25)
	ok(g.phase == Game.Phase.NIGHT, "puste pole przed switem")
	g.raid.spawn("ghoul")
	g.clock = 0.3
	ok(await until(func() -> bool: return g.phase == Game.Phase.DAY and g.night == 1), "swit")
	ok(await until(func() -> bool: return other.offline, 15.0), "klient wychodzi, postac zostaje")
	ok(g.players.size() == 2 and g.phase == Game.Phase.DAY, "podejscie trwa bez klienta")
	await secs(1.0)


func _client() -> void:
	await secs(1.5)
	Settings.player_name = "Klient"
	ok(Net.join("127.0.0.1") == OK, "laczenie")
	ok(await until(func() -> bool: return Net.players.size() == 2), "lista graczy")
	await secs(0.5)
	Settings.profile.mastery = {"mage": 9999}
	Settings.profile.perks = {"mage": ["chain", "embers", "meteor"]}
	Settings.profile.tree = ["shrine"]
	Net.set_my_loadout("mage", ["meteor", "nova", "chain"], true)
	ok(await until(func() -> bool: return Game.inst != null and Game.inst.started, 15.0), "start meczu")
	var g := Game.inst
	var me := g.me()
	ok(me.cls == "mage" and me.abil == ["meteor", "nova", "chain"], "klasa i zestaw")
	ok(me.perk("embers"), "maestria klienta")
	var host: Player = g.players[1]
	ok(host._body.model != null and host._body.state == "idle", "klient widzi model wojownika hosta")
	ok(await until(func() -> bool: return host.armor_r == 3 and host.plate.badge.visible), "klient widzi pancerz hosta nad jego glowa")
	ok(await until(func() -> bool: return me.inv.has_tool("axe") and me.inv.main() == "staff_0"), "narzedzia u klienta")
	g.structures.req_place.rpc_id(1, "heart", me.global_position + Vector3(0, 0, -4), 0.0)
	ok(await until(func() -> bool: return g.phase == Game.Phase.DAY), "dzien u klienta")
	me.act.select(1)
	var tree: ResNode = g.world.nodes[0]
	me.global_position = tree.position + Vector3(1.5, 0.1, 0)
	await secs(1.0)
	for i in tree.hits():
		g.world.req_hit.rpc_id(1, tree.rid, "axe")
	ok(await until(func() -> bool: return me.inv.box.count("wood") == ResNode.KINDS.tree.n and not tree.alive), "drewno w ekwipunku klienta")
	g.structures.req_place.rpc_id(1, "wall", me.global_position + Vector3(4, -me.global_position.y, 0), 0.0)
	ok(await until(func() -> bool: return g.structures.all.size() == 2 and me.inv.box.count("wood") == ResNode.KINDS.tree.n - Parts.DB.wall.cost.wood), "sciana u klienta")
	ok(await until(func() -> bool: return g.phase == Game.Phase.NIGHT), "noc u klienta")
	ok(await until(func() -> bool: return g.raid.all.size() >= 1), "potwor u klienta")
	var e: Enemy = g.raid.all.values()[0]
	await secs(1.0)
	ok(e.global_position.distance_to(me.global_position) < 8.0, "pozycja potwora zsynchronizowana")
	me.act.req_shot.rpc_id(1, "bolt", me.eye(), (e.center() - me.eye()).normalized(), 1.0)
	ok(await until(func() -> bool: return e.hp < e.max_hp or e.hp < 400.0), "obrazenia widoczne u klienta")
	ok(g.players[1].abil == ["charge", "whirl"], "klient widzi awans hosta")
	ok(await until(func() -> bool: return me.downed), "klient lezy")
	ok(await until(func() -> bool: return not me.downed), "klient podniesiony")
	ok(await until(func() -> bool: return g.hud._reward.visible, 10.0) and g.raid.all.is_empty() and g.stats.nights == 1, "nagroda o swicie u klienta")
	var n := me.inv.box.count("wood") + me.inv.box.slots.filter(func(s: Variant) -> bool: return s != null).size()
	g.pick_reward.rpc_id(1, 1)
	await secs(0.5)
	ok(me.inv.box.count("wood") + me.inv.box.slots.filter(func(s: Variant) -> bool: return s != null).size() >= n, "wybor nagrody")
	Net.leave_to_menu()
	await secs(0.5)
	ok(Game.inst == null, "powrot do menu")
