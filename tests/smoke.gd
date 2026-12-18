extends Node
## Headless solo test of the whole loop. Run:
##   godot --headless --path . res://tests/smoke.tscn
## Exit code 0 = everything passed.

var _fails := 0
var _checks := 0
var _mouse_pos := Vector2.ZERO


func _ready() -> void:
	# Survive the scene changes made by Net.
	if get_parent() != get_tree().root or name != "SmokeDriver":
		var me: Node = get_script().new()
		me.name = "SmokeDriver"
		get_tree().root.add_child.call_deferred(me)
		return
	_run()


func _finish_craft(inv: PlayerInventory, id: String) -> void:
	Game.inst.structures.advance_production(Recipes.seconds(id))
	inv.req_collect(_station_for(id))


func _station_for(id: String) -> int:
	var kind: String = Recipes.find(id).station
	if kind != "":
		for s: Structure in Game.inst.structures.all.values():
			if s.def().get("station") == kind:
				return s.sid
	return -1


func ok(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
	print(("  ok    " if cond else "  FAIL  ") + what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Physics frames can run several to one drawn frame after a slow one (night start loads monsters),
## so a state change is awaited up to a time limit instead of a fixed number of frames.
func until(cond: Callable, limit := 2.0) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not cond.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout


func start(cls: String, abil: Array, equipped := true) -> Game:
	Net.start_solo()
	await frames(5)
	Net.set_my_loadout(cls, abil, true)
	Net.start_match()
	await frames(10)
	if equipped:
		Game.inst.me().inv.full_kit()
		await frames(2)
	return Game.inst


func _run() -> void:
	print("== łup Rogatego Kolosa")
	await _boss_loot_run()
	print("== maestria i drzewko")
	await _progress_run()
	for cls in Classes.ORDER:
		Settings.profile.mastery[cls] = 9999
		Settings.profile.perks[cls] = Mastery.path_nodes(cls, 0).duplicate()
	for cls in Classes.ORDER:
		print("== ", cls)
		await _class_run(cls)
	print("== podklasy")
	await _mastery_run()
	print("== start z niczym")
	for cls in Classes.ORDER:
		await _bare_run(cls)
	print("== klikanie w interfejs")
	await _ui_run()
	print("== sterowanie")
	await _input_run()
	print("== budowanie")
	await _build_run()
	print("== brama")
	await _gate_run()
	print("== noc i koniec podejscia")
	await _night_run()
	print("== dzwiek")
	for id: String in Sfx.CLIPS:
		ok(ResourceLoader.exists("res://audio/sfx/%s.mp3" % id), "plik dzwieku: " + id)
	for id: String in Sfx.MUSIC:
		ok(ResourceLoader.exists("res://audio/music/%s.mp3" % id), "muzyka: " + id)
	for id: String in Bestiary.DB:
		ok(Sfx.CLIPS.has(id), "glos potwora: " + id)
	print("  nie zagraly w tescie: ", Sfx.CLIPS.keys().filter(func(id: String) -> bool: return not Sfx._last.has(id)))
	print("RESULT %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _boss_loot_run() -> void:
	for cls: String in Classes.ORDER:
		var g := await start(cls, [])
		var p := g.me()
		var boss := g.raid.spawn_at("boss", p.global_position + Vector3(8, 0, 0))
		boss.take(boss.hp * 2.0, p.pid)
		ok(not g.raid.all.has(boss.eid), "Kolos znika z najazdu (" + cls + ")")
		var crystals := 0
		var class_gear := 0
		var supplies := 0
		for drop in g.drops.all.values():
			if drop.item == "crystal":
				crystals += drop.n
			elif drop.item in ["rawhide","iron"]:
				supplies += drop.n
			elif Items.DB.has(drop.item) and Items.DB[drop.item].get("cls") == cls:
				class_gear += drop.n
		ok(crystals == 6 and class_gear == 0 and supplies == 9, "Kolos daje surowce bez gotowego sprzętu " + cls)
		var boss_id := boss.get_instance_id()
		await until(func() -> bool: return not is_instance_id_valid(boss_id))
		ok(not is_instance_valid(boss), "Kolos znika po animacji śmierci (" + cls + ")")


func _progress_run() -> void:
	var old: Dictionary = Settings.profile.duplicate(true)
	Settings.profile.merge({"tree": [], "mastery": {}, "perks": {}, "currency": 70}, true)
	# Mastery: no ability at the start, points for the tree during the run.
	var g := await start("warrior", Classes.DB.warrior.pool)
	var p := g.me()
	ok(p.abil.is_empty() and g.hud._abil.is_empty(), "na start zadnej umiejetnosci")
	ok(not p.act.use_ability(0) and not p.act.use_ability(1), "pusty slot nic nie robi")
	ok(Classes.unlocked("warrior", []).is_empty() and Classes.valid_abilities("warrior", ["charge"], []).is_empty(), "host nie daje umiejetnosci bez wezla")
	g.gain_mastery(Progress.MASTERY[1])
	await frames(2)
	ok(p.abil.is_empty() and Settings.mastery_points("warrior") == 1, "maestria 2 daje punkt")
	await tap(KEY_K)
	ok(g.hud._mastery_screen != null and g.hud.modal(), "K otwiera drzewko maestrii w grze")
	await press(find_button("Odbicie"))
	ok(find_button("Wybierz za 1 punkt") == null, "najpierw pierwszy wezel")
	await press(find_button("Okrzyk bojowy"))
	await press(find_button("Wybierz za 1 punkt"))
	ok(p.abil == ["charge", "warcry"] and p.perk("warcry") and g.hud._abil.size() == 2, "pierwszy wezel uczy tez Szarzy, dziala od razu w trakcie gry")
	ok(find_button("Zacznij od nowa") == null, "w trakcie gry nie ma cofania")
	await tap(KEY_ESCAPE)
	ok(g.hud._mastery_screen == null and g.hud._pause == null, "Esc zamyka drzewko maestrii")
	g.gain_mastery(Progress.MASTERY[3])
	ok(Settings.mastery_points("warrior") == 2, "nastepne punkty")
	ok(not Settings.buy_perk("warrior", "whirl"), "druga podklasa jest zamknieta")
	ok(Settings.buy_perk("warrior", "unbroken") and Settings.buy_perk("warrior", "slam"), "jeden z dwoch srodkowych wystarczy")
	p.learn(Settings.perks("warrior"))
	ok(p.abil == ["charge", "warcry", "slam"], "trzy umiejetnosci straznika")
	ok(Settings.mastery_level("mage") == 1, "maestria maga osobno")
	# Without the tree its content does not exist.
	ok(not Parts.known("slit", p) and not Recipes.for_player(p).any(func(r: Dictionary) -> bool: return r.id == "bomb"), "bez drzewka nie ma nowych rzeczy")
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	p.inv.give("wood", 40, false)
	g.structures.req_place.rpc_id(1, "slit", Vector3(3, 0, 0), 0.0)
	ok(g.structures.all.size() == 1, "host nie stawia nieodblokowanej budowli")
	g.start_night()
	await frames(2)
	g.raid.kill_all()
	g.clock = 0.01
	await until(func() -> bool: return g.phase == Game.Phase.DAY)
	ok(g.phase == Game.Phase.DAY, "noc 1 za nami")
	Net.leave_to_menu()
	await frames(5)
	ok(int(Settings.profile.currency) == 70 + Tuning.currency_for(1), "wyjscie z gry tez wyplaca popiol za przetrwana noc")
	# The mastery screen in the menu.
	await press(find_button("Progresja"))
	await press(find_button("Maestrie"))
	await press(find_button("Wojownik"))
	await press(find_button("Zacznij od nowa"))
	ok(Settings.perks("warrior").is_empty() and Settings.mastery_points("warrior") == 3, "punkty maestrii wracaja")
	await press(find_button("Wir ostrza"))
	await press(find_button("Wybierz za 1 punkt"))
	ok(Mastery.title("warrior", Settings.perks("warrior")) == "Berserker", "teraz berserker")
	await press(find_button("Gotowe"))
	ok(Mastery.valid("warrior", ["whirl", "warcry", "frenzy", "leech", "frenzy"]) == ["whirl", "leech", "frenzy"], "host odrzuca niemozliwe wybory")
	# Buying on the real screen.
	Settings.profile.currency = 70
	await press(find_button("Drzewko progresji"))
	await press(find_button("Dół ze smołą"))
	ok(find_button("Odblokuj za 45") == null, "zablokowany wezel wymaga poprzedniego")
	await press(find_button("Strzelnica"))
	await press(find_button("Odblokuj za 20"))
	ok("slit" in Settings.profile.tree and Settings.profile.currency == 50, "zakup strzelnicy")
	await press(find_button("Dół ze smołą"))
	await press(find_button("Odblokuj za 45"))
	ok("tar" in Settings.profile.tree and Settings.profile.currency == 5, "zakup smoly")
	await press(find_button("Odzyskaj cały popiół"))
	ok(Settings.profile.tree.is_empty() and Settings.profile.currency == 70, "zwrot popiolu")
	for id: String in Progress.TREE:
		Settings.profile.currency = 1000
		ok(Settings.buy_node(id), "da sie kupic: " + id)
	await press(find_button("Wróć"))
	await _tree_run()
	Settings.profile = old
	Settings.save_profile()


## Everything the tree unlocks, in a real run.
func _tree_run() -> void:
	var g := await start("mage", [])
	var p := g.me()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	p.global_position = Vector3(0, 0.1, 0)
	await frames(3)
	for id: String in ["wood", "stone", "fiber", "iron", "herb", "crystal"]:
		p.inv.give(id, 100 if id == "wood" else 50, false)
	# Free the ground of trees and rocks.
	for n in g.world.nodes:
		if n.position.length() < 22.0:
			n.deplete(Vector3.ZERO)
	await frames(3)
	var built := {}
	var spots := {"slit": Vector3(5, 0, 0), "tar": Vector3(-6, 0, 0), "ballista": Vector3(2.5, 0, 3), "bell": Vector3(-2.5, 0, 3),
		"shrine": Vector3(0, 0, 4), "frost": Vector3(5, 0, 5), "portal": Vector3(-5, 0, 4)}
	for id: String in spots:
		g.structures.req_place.rpc_id(1, id, spots[id], 0.0)
		await secs(Parts.build_seconds(id) + 0.05)
		built[id] = g.structures.all.values().back()
		ok(built[id].part == id, "zbudowane: " + id)
	var far: Structure = g.structures.all[g.structures.place("portal", Vector3(15, 0, 12), 0.0)]
	g.structures.place("alchemy", Vector3(-2, 0, 0.2), 0.0)
	g.structures.place("workbench", Vector3(2, 0, -1), 0.0)
	await frames(3)
	for id: String in ["bomb", "recall", "phoenix", "hook"]:
		p.inv.req_craft.rpc_id(1, id, _station_for(id))
		_finish_craft(p.inv,id)
		ok(p.inv.box.count(id) > 0, "wytworzone: " + id)
	built.portal.interact(p)
	ok(p.global_position.distance_to(far.position) < 3.0, "portal przenosi")
	await frames(5)
	p.inv.req_use.rpc_id(1, p.inv.box.slots.find_custom(func(s: Variant) -> bool: return s != null and s.id == "recall"))
	ok(p.global_position.distance_to(g.structures.heart().position) < 3.5 and p.inv.box.count("recall") == 0, "kamien powrotu")
	p.global_position = Vector3(0, 0.1, 2.0)
	p.hp = 40.0
	await secs(2.2)
	ok(p.hp > 40.0, "kapliczka leczy")
	g.start_night()
	g.raid.stop()
	await frames(2)
	p.global_position = Vector3(1.5, 0.1, 1.5)
	var e := await _dummy(g, p, 4.0)
	built.bell.interact(p)
	await frames(2)
	ok(e._stun_t > 2.0 and built.bell.wait() > 30, "dzwon oglusza")
	e.global_position = spots.frost + Vector3(0, 0, -3)
	await secs(0.6)
	ok(e._slow_t > 0.0, "totem spowalnia")
	# Ballista pierces two monsters in a row.
	var e2 := await _dummy(g, p, 4.0)
	e.global_position = Vector3(2.5, 0, -4)
	e2.global_position = Vector3(2.5, 0, -9)
	g.structures.remove(g.structures.all.values().filter(func(s: Structure) -> bool: return s.part == "workbench")[0].sid)
	await frames(3)
	var hp1 := e.hp
	var hp2 := e2.hp
	p.yaw = 0.0
	p.pitch = -0.2
	p.global_position = Vector3(2.5, 0.1, 4.6)
	built.ballista.interact(p)
	await secs(0.6)
	ok(e.hp <= hp1 - 80.0 and e2.hp <= hp2 - 80.0, "belt przebija dwa potwory: %s %s" % [e.hp, e2.hp])
	# Tar slows, a bomb sets it on fire.
	e.global_position = spots.tar
	e._slow_t = 0.0
	await secs(0.5)
	ok(e._slow_t > 0.0, "smola spowalnia")
	p.global_position = spots.tar + Vector3(0, 0.1, 5)
	p.yaw = 0.0
	p.pitch = -0.2
	await frames(3)
	var bombs := p.inv.box.count("bomb")
	hp1 = e.hp
	await tap(KEY_6)
	await secs(1.5)
	ok(p.inv.box.count("bomb") == bombs - 1 and e.hp < hp1 - 40.0, "6: bomba")
	ok(built.tar.fire_t > 0.0, "bomba podpala smole")
	await secs(7.0)
	ok(built.tar.fire_t <= 0.0 and built.tar.hp < 90.0, "smola sie wypala")
	var gems := p.inv.box.count("crystal")
	g.structures.heart().interact(p)
	await frames(2)
	ok(g.structures.heart().prompt(p).is_empty() and p.inv.box.count("crystal") == gems, "serce nie ma platnej umiejetnosci")
	# The hook carries to the top of a tall wall.
	g.structures.place("wall", Vector3(0, 0, 14), 0.0)
	g.structures.place("wall", Vector3(0, Parts.STOREY, 14), 0.0)
	p.global_position = Vector3(0, 0.1, 6.5)
	look_at_point(p, Vector3(0, 5.3, 14))
	await secs(0.5)
	await tap(KEY_7)
	var top := 0.0
	for i in 60:
		await frames(1)
		top = maxf(top, p.global_position.y)
	ok(top > 4.5 and p.act.cds.hook > 0.0, "hak wciaga na mur (%.1f m)" % top)
	g.structures.place("alchemy", p.global_position + Vector3.RIGHT * 3, 0.0)
	p.inv.req_craft.rpc_id(1, "potion_mana", _station_for("potion_mana"))
	_finish_craft(p.inv, "potion_mana")
	p.mana = 10.0
	var flasks := p.inv.box.count("potion_mana")
	await tap(KEY_C)
	ok(p.mana >= 70.0 and p.mana < 75.0 and p.inv.box.count("potion_mana") == flasks - 1, "C: mikstura many")
	ok(not Recipes.for_player(p).any(func(r: Dictionary) -> bool: return r.id == "arrow"), "mag nie robi strzal")
	p.hurt(9999.0, Vector3.ZERO)
	await frames(2)
	ok(not p.downed and p.hp > 0.0 and p.inv.box.count("phoenix") == 0, "pioro feniksa ratuje")
	p.hurt(9999.0, Vector3.ZERO)
	await frames(3)
	ok(p.downed and g.phase == Game.Phase.OVER, "drugi raz juz nie")
	Net.leave_to_menu()
	await frames(5)


func _class_run(cls: String) -> void:
	var pool: Array = Classes.DB[cls].pool
	var mine := Classes.default_abilities(cls, Mastery.path_nodes(cls, 0))
	mine.reverse()
	var g := await start(cls, mine)
	var p := g.me()
	ok(g.started and g.phase == Game.Phase.SETUP, "mecz startuje w fazie umieszczania artefaktu")
	ok(p.cls == cls and p.abil == mine, "klasa i wybrane umiejetnosci przechodza z lobby")
	ok(p.hp == Classes.DB[cls].hp and p.inv.main().ends_with("_0"), "zycie i bron startowa")
	ok(not g.structures.check("wall", Transform3D(Basis(), Vector3(3, 0, 3)), p).ok, "nie mozna budowac przed artefaktem")
	g.structures.req_place.rpc_id(1, "heart", p.global_position + Vector3(0, 0, -4), 0.0)
	await frames(3)
	ok(g.phase == Game.Phase.DAY and g.structures.heart() != null, "artefakt zaczyna pierwszy dzien")
	g.start_night()
	await frames(3)
	ok(g.phase == Game.Phase.NIGHT and g.night == 1, "zapada noc 1")
	ok(not g.structures.check("wall", Transform3D(Basis(), p.position + Vector3(3, 0, 0)), p).ok, "noca nie mozna budowac")
	g.raid.stop()
	# Basic attack against a dummy right in front of the player.
	p.yaw = 0.0
	p.pitch = -0.05
	await frames(3)
	var e := await _dummy(g, p, 2.0)
	match cls:
		"warrior": p.act.melee()
		"archer":
			p.act.charge = 1.0
			p.act.release_arrow()
		"mage": p.act.req_shot.rpc_id(1, "bolt", p.eye(), (e.center() - p.eye()).normalized(), 1.0)
	await secs(0.6)
	ok(e.hp < e.max_hp, "atak podstawowy rani wroga (%.0f/%.0f)" % [e.hp, e.max_hp])
	# Every ability of the class, one after another, each on a fresh dummy.
	for id: String in pool:
		p.abil = [id, pool[0], pool[1]]
		p.act.cds.clear()
		p.stamina = 100.0
		p.mana = p.max_mana
		p.guard_t = 0.0
		p.hp = p.max_hp * 0.5
		for old: Enemy in g.raid.all.values():
			old.take(1e6, 0)
		await frames(2)
		e = await _dummy(g, p, 2.2)
		p.pitch = -0.35 if id in ["meteor", "snare", "blizzard"] else -0.05
		var at := p.global_position
		var fired := p.act.use_ability(0)
		await secs(1.7)
		var moved := p.global_position.distance_to(at)
		var effect := e.hp < e.max_hp or e.dead or not is_instance_valid(e)
		if id == "backstep":
			effect = moved > 2.0
		elif id == "warcry":
			effect = p.guard_t > 0.0 and e._taunted
		elif id == "frenzy":
			effect = p.frenzy_t > 0.0
		elif id == "mark":
			effect = e._mark_t > 0.0
		elif id == "icetomb":
			effect = e._stun_t > 1.0 and e.hp < e.max_hp
		elif id == "healring":
			effect = p.hp > p.max_hp * 0.5
		ok(fired and effect, "umiejetnosc: " + Classes.ABIL[id].name)
		ok(p.act.cds[id] > 0.0, "  odnowienie odlicza")
		p.global_position = at
		p.velocity = Vector3.ZERO
	Net.leave_to_menu()
	await frames(5)


## Every perk of the mastery trees does what it says.
func _mastery_run() -> void:
	for cls in Classes.ORDER:
		for id: String in Mastery.all_nodes(cls):
			ok(Mastery.info(id).desc != "" and Classes.ABIL.has(id) == (id in Classes.DB[cls].pool), "wezel: " + id)
	var g := await start("warrior", [])
	var p := g.me()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	g.start_night()
	g.raid.stop()
	p.global_position = Vector3(0, 0.1, 12)
	p.yaw = 0.0
	p.pitch = -0.05
	await frames(3)
	# Perfect guard needs a fresh edge and a direct, ordinary melee hit.
	var attacker := await _dummy(g, p, 1.5)
	p.perks = []
	attacker._target = p
	var full := p.hp
	p.blocking = true
	attacker._strike()
	ok(p.hp == full and attacker._stun_t > 1.0, "idealny blok zatrzymuje cios i ogłusza")
	attacker._stun_t = 0.0
	attacker._strike()
	ok(p.hp < full and attacker._stun_t == 0.0, "jeden idealny blok na podniesienie tarczy")
	p.blocking = false
	p.blocking = true
	ok(p._perfect_t == 0.0, "szybkie klikanie nie odnawia okna")
	p.blocking = false
	p._guard_cd = 0.0
	p.blocking = true
	full = p.hp
	p.hurt(10.0, attacker.global_position)
	ok(p.hp < full, "pocisk przebija idealny blok")
	attacker.kind = "boss"
	full = p.hp
	attacker._strike()
	ok(p.hp < full and attacker._stun_t == 0.0, "boss nie podlega parowaniu")
	attacker.kind = "ghoul"
	full = p.hp
	p.hurt(10.0, p.global_position + Vector3.BACK, attacker)
	ok(p.hp < full and attacker._stun_t == 0.0, "cios w plecy omija idealny blok")
	p.blocking = false
	p._guard_cd = 0.0
	Input.action_press("alt_attack")
	await secs(0.23)
	full = p.hp
	attacker._strike(p)
	ok(p.blocking and p.hp < full and attacker._stun_t <= 0.0, "po oknie zostaje zwykly blok")
	Input.action_release("alt_attack")
	p.blocking = false
	g.raid.kill(attacker, 0)
	p.restore(p.max_hp)
	p._guard_cd = 0.0
	# Guardian.
	p.perks = ["riposte", "bulwark", "unbroken"]
	var e := await _dummy(g, p, 2.0)
	p.blocking = true
	p.hurt(10.0, e.global_position, e)
	ok(e.hp < e.max_hp and e._stun_t > 0.0, "odbicie rani i chwieje napastnika")
	p.blocking = true
	var hp := p.hp
	p.hurt(100.0, p.global_position + Vector3(0, 0, 3))
	ok(hp - p.hp < 20.0, "mur tarcz blokuje cios w plecy")
	p.blocking = false
	p.hurt(9999.0, Vector3.ZERO)
	ok(not p.downed and p.hp == 1.0, "niezlomny przezywa")
	p.hurt(9999.0, Vector3.ZERO)
	ok(not p.downed, "  i przez chwile jest nietykalny")
	ok(p._saved_night == g.night, "  raz na dobe")
	p.immune_t = 0.0
	p.restore(60.0)
	p.give_ward(60.0, 10.0)
	p.hurt(20.0, Vector3.ZERO)
	ok(p.hp == 60.0 and p.ward > 0.0 and p.ward < 60.0, "bariera pochlania obrazenia")
	p.give_ward(0.0, 0.0)
	# Berserker.
	p.perks = ["leech", "execute", "slaughter"]
	e.hp = 110.0
	p.act.cds.charge = 9.0
	p.frenzy_t = 5.0
	p.act.req_melee(p.aim_dir())
	await frames(2)
	ok(e.dead, "egzekucja dobija")
	ok(p.hp == 70.0, "krwiopijca leczy")
	ok(not p.act.cds.has("charge") and p.frenzy_t > 5.5, "rzez odnawia szarze i wydluza szal")
	p.frenzy_t = 3.0
	p.stamina = 50.0
	p.act.melee()
	ok(p.stamina == 50.0 and is_equal_approx(p.act._cd, Items.LINES.sword.pace * 0.5), "szal krwi: szybko i bez kondycji")
	await secs(0.3)
	Net.leave_to_menu()
	await frames(5)
	# Archer.
	g = await start("archer", [])
	p = g.me()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	g.start_night()
	g.raid.stop()
	p.global_position = Vector3(0, 0.1, 12)
	p.yaw = 0.0
	await frames(3)
	p.perks = ["weakspot"]
	e = await _dummy(g, p, 4.0)
	var head := (e.global_position + Vector3(0, 1.65, 0) - p.eye()).normalized()
	g.shots.fire("arrow", p.eye(), head, 1, 20.0)
	await secs(0.4)
	ok(is_equal_approx(e.hp, 460.0), "strzal w glowe razy dwa (%.0f)" % e.hp)
	e.mark(8.0)
	e.take(10.0, 1)
	ok(is_equal_approx(e.hp, 445.0), "znamie zwieksza obrazenia")
	var e2 := await _dummy(g, p, 7.0)
	p.perks = ["steady"]
	hp = e.hp
	p.act.req_shot.rpc_id(1, "piercer", p.eye(), (e.center() - p.eye()).normalized() * Vector3(1, 0.8, 1), 1.0)
	await secs(0.5)
	ok(e.hp < hp and e2.hp < e2.max_hp, "pewna reka przebija dwa potwory")
	p.perks = ["nets", "hail", "scavenge"]
	e.global_position = Vector3(20, 0, 20)
	e2.global_position = Vector3(22, 0, 20)
	e._root_t = 0.0
	e2._root_t = 0.0
	g.raid.add_trap(Vector3(20, 0, 20), 1, 5.0)
	await frames(3)
	ok(e._root_t > 3.0 and e2._root_t > 3.0, "wnyki lapia oba potwory")
	var arrows := p.inv.box.count("arrow")
	for i in 12:
		g.shots.fire("hotarrow", e.center() + Vector3(0, 0, 2), Vector3(0, 0, -1), 1, 1.0)
	await secs(0.3)
	ok(e.burning(), "plonacy grad podpala")
	ok(p.inv.box.count("arrow") > arrows, "odzysk zwraca strzaly")
	Net.leave_to_menu()
	await frames(5)
	# Mage.
	g = await start("mage", [])
	p = g.me()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	g.start_night()
	g.raid.stop()
	p.global_position = Vector3(0, 0.1, 12)
	p.yaw = 0.0
	await frames(3)
	p.perks = ["embers", "combust"]
	e = await _dummy(g, p, 5.0)
	e2 = await _dummy(g, p, 6.5)
	g.shots.fire("fireball", p.eye(), (e.center() - p.eye()).normalized(), 1, 1.0)
	await secs(0.5)
	ok(g.raid._zones.size() == 1 and e.burning(), "zar zostawia plonaca ziemie")
	hp = e2.hp
	e.take(1e6, 1)
	await secs(0.3)
	ok(e2.hp <= hp - 20.0 and e2.burning(), "zaplon wysadza")
	p.perks = ["permafrost", "wellspring", "sanctuary", "rain"]
	p.abil = ["nova", "healring", "meteor"]
	e2.global_position = p.global_position + Vector3(0, 0, -3)
	e2._root_t = 0.0
	p.act.use_ability(0)
	await frames(2)
	ok(e2._root_t > 1.0, "zmarzlina unieruchamia")
	p.perks = ["shatter", "stormeye"]
	hp = e2.hp
	g.shots.fire("bolt", p.eye(), (e2.center() - p.eye()).normalized(), 1, 10.0)
	await secs(0.3)
	ok(is_equal_approx(hp - e2.hp, 20.0), "roztrzaskanie: pocisk w zamrozonego razy dwa")
	g.raid.add_blizzard(Vector3(30, 0, 30), 7.0, 6.0, p)
	p.global_position += Vector3(1, 0, 0)
	hp = e2.hp
	await secs(0.8)
	ok(e2.hp < hp and e2._slow_t > 0.0, "oko zamieci idzie za magiem")
	g.raid._zones.clear()
	for cls in Classes.ORDER:
		for id: String in Mastery.all_nodes(cls) + Classes.DB[cls].pool:
			ok(id not in ["healring", "barrier", "wellspring", "sanctuary"], "wsparcie czeka na osobna role: " + id)
	ok(Mastery.valid("mage", ["healring", "barrier"]).is_empty(), "stary wybor Opiekuna oddaje punkty")
	# Saved for the support role, still working.
	p.perks = ["wellspring", "sanctuary", "rain"]
	p.act.use_ability(1)
	e2._root_t = 0.0
	p.mana = 0.0
	p.hp = 20.0
	await secs(1.2)
	ok(p.hp > 20.0 and p.mana > 5.0, "krag leczy i oddaje mane")
	ok(e2.global_position.distance_to(p.global_position) > 3.5, "azyl wypycha potwory")
	p.restore(0.0)
	p.downed = true
	await secs(0.7)
	ok(not p.downed and p.hp > 0.0, "azyl podnosi powalonego")
	p.mana = 100.0
	p.act.use_ability(2)
	await secs(0.6)
	ok(p.act.cds.meteor > 0.0, "meteor leci")
	await secs(2.0)
	Net.leave_to_menu()
	await frames(5)


## Empty hands: gather from the ground with [E], craft the tools, only then chop, mine and build.
func _bare_run(cls: String) -> void:
	var g := await start(cls, Classes.default_abilities(cls, Mastery.path_nodes(cls, 0)), false)
	var p := g.me()
	ok(p.act.unarmed() and p.inv.gear.values().all(func(id: String) -> bool: return id == "")
		and p.inv.box.slots.all(func(s: Variant) -> bool: return s == null), cls + ": pusty ekwipunek")
	for i in [1, 2, 3]:
		p.act.select(i)
	ok(p.act.tool == 0 and p.view.held() == "fists", "bez narzedzi zostaja piesci")
	ok(not p.act.use_ability(0), "bez broni nie ma umiejetnosci")
	var near := {"branch": 0, "pebble": 0}
	for n in g.world.nodes:
		if near.has(n.kind) and n.position.length() < World.LITTER_NEAR:
			near[n.kind] += 1
	ok(near.branch >= 20 and near.branch <= 30 and near.pebble >= 16 and near.pebble <= 25, "galazki i kamienie blisko startu: %s" % [near])
	var litter := {"branch": [], "pebble": [], "bush": []}
	for n in g.world.nodes:
		if litter.has(n.kind):
			litter[n.kind].append(n)
	# One of each with the real key, before the artifact stands.
	for kind: String in ["branch", "pebble"]:
		var n: ResNode = litter[kind][0]
		p.global_position = n.position + Vector3(0, 0.1, 1.5)
		await frames(3)
		look_at_point(p, n.position + Vector3(0, 0.1, 0))
		await secs(0.3)
		await click(MOUSE_BUTTON_LEFT)
		ok(g.phase == Game.Phase.SETUP and p.builder.current() == "", "klik przy zbieraniu nie stawia artefaktu")
		ok(p.act.prompt_text == "[E]  Zbierz: " + ResNode.KINDS[kind].name, "podpowiedz: " + p.act.prompt_text)
		await tap(KEY_E)
		await frames(3)
		ok(not n.alive and p.inv.box.count(ResNode.KINDS[kind].item) == 1, "E podnosi: " + ResNode.KINDS[kind].name)
	p.inv.req_craft.rpc_id(1, "axe", _station_for("axe"))
	ok(p.inv.box.count("axe") == 0, "za malo materialow na siekiere")
	g.hud._inventory._fill_recipes(p.inv)
	var axe_button := recipe_button(g.hud._inventory._recipes, "axe")
	ok(axe_button != null and axe_button.disabled, "bez materialow widac przepis z nieaktywnym przyciskiem")
	var tree: ResNode = g.world.nodes[0]
	p.global_position = tree.position + Vector3(1.5, 0.1, 0)
	for i in tree.hits():
		g.world.req_hit.rpc_id(1, tree.rid, "axe")
	ok(tree.alive and tree.hp == tree.hits(), "bez siekiery drzewo stoi")
	g.structures.place("heart", Vector3.ZERO, 0.0)
	p.inv.give("wood", 20, false)
	p.inv.give("stone", 20, false)
	p.global_position = Vector3(0, 0.1, 5)
	await frames(3)
	g.structures.req_place.rpc_id(1, "wall", Vector3(3, 0, 5), 0.0)
	ok(g.structures.all.size() == 1, "bez mlotka nie ma budowania")
	p.inv.box.take("wood", 99)
	p.inv.box.take("stone", 99)
	for kind: String in ["branch", "pebble", "bush"]:
		for n: ResNode in litter[kind].slice(1, 40):
			p.global_position = n.position + Vector3(0, 0.1, 1)
			g.world.req_hit.rpc_id(1, n.rid, "")
	var e := await _dummy(g, p, 1.5)
	p.yaw = 0.0
	e.global_position = p.global_position + Vector3(0, 0, -1.5)
	p.stamina = 100.0
	p.act.melee()
	await secs(0.5)
	ok(is_equal_approx(e.hp, e.max_hp - 8.0), "piesci bija za 8")
	var line := Items.weapon_line(cls) + "_0"
	var manual := Recipes.for_player(p).map(func(r: Dictionary) -> String: return r.id)
	ok(manual == ["axe", "pick", "hammer"], "tylko trzy narzedzia bez stanowisk")
	g.structures.place("forge" if cls == "warrior" else "workbench", p.global_position + Vector3.RIGHT * 3, 0.0)
	for id: String in ["axe", "pick", "hammer", line]:
		p.inv.req_craft.rpc_id(1, id, _station_for(id))
		_finish_craft(p.inv, id)
	await frames(2)
	ok(p.inv.has_tool("axe") and p.inv.has_tool("pick") and p.inv.has_tool("hammer"), "narzedzia z rzeczy z ziemi")
	# Crafting now lowers the fists before raising the first weapon.
	await secs(0.25)
	ok(p.inv.main() == line and p.view.held() == "weapon", "pierwsza bron trafia do reki")
	p.act.select(1)
	ok(p.act.tool_name() == "axe", "siekiera da sie wybrac")
	p.global_position = tree.position + Vector3(1.5, 0.1, 0)
	for i in tree.hits():
		g.world.req_hit.rpc_id(1, tree.rid, "axe")
	ok(not tree.alive, "wytworzona siekiera scina drzewo")
	p.inv.req_drop.rpc_id(1, p.inv.box.slots.find_custom(func(s: Variant) -> bool: return s != null and s.id == "axe"))
	await frames(2)
	ok(p.act.tool == 0, "upuszczona siekiera znika z reki")
	Net.leave_to_menu()
	await frames(5)


## Spawns an armoured, rooted ghoul straight ahead of the player.
func _dummy(g: Game, p: Player, dist: float) -> Enemy:
	g.raid.spawn("ghoul", 0.0)
	var e: Enemy = g.raid.all.values().back()
	e.max_hp = 500.0
	e.hp = 500.0
	e._cd = 999.0
	e.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -dist)
	e.global_position.y = 0.0
	e.root(99.0)
	await frames(2)
	return e


func _night_run() -> void:
	var g := await start("warrior", Classes.default_abilities("warrior", Mastery.path_nodes("warrior", 0)))
	var p := g.me()
	p.perks = []
	var c := p.global_position + Vector3(0, 0, -4)
	c = Vector3(roundf(c.x), 0, roundf(c.z))
	g.structures.req_place.rpc_id(1, "heart", c, 0.0)
	await frames(3)

	# Gathering
	var tree: ResNode = null
	for n in g.world.nodes:
		if n.kind == "tree":
			tree = n
			break
	p.global_position = tree.position + Vector3(1.5, 0, 0)
	await frames(2)
	for i in tree.hits():
		g.world.req_hit.rpc_id(1, tree.rid, "pick")
	ok(p.inv.box.count("wood") == 0, "kilof nie scina drzew")
	for i in tree.hits():
		g.world.req_hit.rpc_id(1, tree.rid, "axe")
	await frames(2)
	ok(p.inv.box.count("wood") == ResNode.KINDS.tree.n and not tree.alive, "sciete drzewo daje drewno")

	# Building, snapping lattice and support
	for id: String in ["wood", "stone", "fiber", "iron", "herb", "crystal"]:
		p.inv.give(id, 120 if id == "wood" else 60, false)
	p.global_position = c + Vector3(0, 0.1, 5)
	await frames(3)
	var wood := p.inv.box.count("wood")
	g.structures.req_place.rpc_id(1, "wall", c + Vector3(0, 0, 3), 0.0)
	await secs(Parts.build_seconds("wall") + 0.05)
	await frames(2)
	ok(g.structures.all.size() == 2 and p.inv.box.count("wood") == wood - Parts.DB.wall.cost.wood, "sciana kosztuje drewno")
	g.structures.req_place.rpc_id(1, "wall", c + Vector3(0, 0, 3), 0.0)
	await secs(Parts.build_seconds("wall") + 0.05)
	await frames(2)
	ok(g.structures.all.size() == 2, "nie mozna postawic dwoch scian w jednym miejscu")
	ok(not g.structures.check("wall", Transform3D(Basis(), c + Vector3(3, 4, 3)), p).ok, "sciana w powietrzu nie ma podparcia")
	g.structures.req_place.rpc_id(1, "wall", c + Vector3(0, 2.75, 3), 0.0)
	await secs(Parts.build_seconds("wall") + 0.05)
	await frames(2)
	g.structures.req_place.rpc_id(1, "floor", c + Vector3(0, 5.5, 4.25), 0.0)
	await secs(Parts.build_seconds("floor") + 0.05)
	await frames(2)
	ok(g.structures.all.size() == 4, "pietro i podloga na scianie")
	var low: Structure = null
	for s: Structure in g.structures.all.values():
		if s.part == "wall" and s.position.y < 0.1:
			low = s
	g.structures.req_demolish.rpc_id(1, low.sid)
	await frames(2)
	ok(g.structures.all.size() == 1, "po rozebraniu dolnej sciany reszta sie zawala")

	# Crafting from a chest next to a workbench
	g.structures.req_place.rpc_id(1, "workbench", c + Vector3(3, 0, 4), 0.0)
	await secs(Parts.build_seconds("workbench") + 0.05)
	g.structures.req_place.rpc_id(1, "chest", c + Vector3(-3, 0, 4), 0.0)
	await secs(Parts.build_seconds("chest") + 0.05)
	await frames(3)
	var chest: int = g.structures.boxes.keys()[0]
	for i in p.inv.box.slots.size():
		var s: Variant = p.inv.box.slots[i]
		if s != null and s.id in ["wood", "fiber"]:
			p.inv.req_transfer.rpc_id(1, -1, i, chest)
	ok(p.inv.box.count("wood") == 0 and g.structures.boxes[chest].count("wood") > 0, "przenoszenie do skrzyni")
	p.inv.req_craft.rpc_id(1, "shield_0", _station_for("shield_0"))
	_finish_craft(p.inv, "shield_0")
	ok(p.inv.box.count("shield_0") == 1, "wytwarzanie tarczy pobiera materialy ze skrzyni")
	g.structures.boxes[chest].add("iron_bar", 2)
	g.structures.boxes[chest].add("resin", 1)
	g.structures.boxes[chest].add("dawn_shard", 4)
	p.inv.req_craft.rpc_id(1, "sword_1", _station_for("sword_1"))
	ok(p.inv.box.count("sword_1") == 0, "bez kuzni nie ma miecza z kuzni")
	var forge := g.structures.place("forge", p.position + Vector3.RIGHT * 3, 0.0)
	p.inv.req_craft.rpc_id(1, "sword_1", _station_for("sword_1"))
	_finish_craft(p.inv, "sword_1")
	ok(p.inv.box.count("sword_1") == 1, "kuznia pobiera materialy ze skrzyni")
	g.structures.remove(forge)
	for i in p.inv.box.slots.size():
		var s: Variant = p.inv.box.slots[i]
		if s != null and s.id == "sword_1":
			p.inv.req_use.rpc_id(1, i)
			break
	ok(p.inv.main() == "sword_1" and p.inv.box.count("sword_0") == 1, "zalozenie broni zamienia stara")

	# A full night without defenders against the clock: the raid must come, hit things and end.
	g.start_night()
	await secs(1.0)
	ok(g.raid.left() > 5, "noc ma zaplanowany najazd (%d)" % g.raid.left())
	Engine.time_scale = 8.0
	p.global_position = c + Vector3(0, 0.1, 3)
	var reached := false
	for i in 600:
		await frames(4)
		if g.structures.heart().hp < 500.0 or p.hp < p.max_hp:
			reached = true
			break
	ok(reached, "potwory docieraja i atakuja")
	p.hp = p.max_hp
	g.raid.kill_all()
	await frames(10)
	ok(g.phase == Game.Phase.NIGHT, "wybicie potworow nie skraca nocy")
	g.clock = 0.01
	await until(func() -> bool: return g.hud._reward.visible)
	Engine.time_scale = 1.0
	ok(g.phase == Game.Phase.DAY and g.night == 1 and g.stats.nights == 1, "po uplywie czasu nastaje swit")
	ok(g.hud._reward.visible and g.structures.heart().hp == 500.0, "swit: nagroda i odnowiony artefakt")
	var reward: Dictionary = g._pending_rewards[p.pid][2]
	var before := p.inv.box.count(reward.id)
	g.pick_reward.rpc_id(1, 2)
	await frames(2)
	ok(p.inv.box.count(reward.id) == before + reward.n, "nagroda trafia do ekwipunku")
	g.hud._reward.visible = false

	# Blocking
	g.start_night()
	g.raid.stop()
	await frames(2)
	p.hp = p.max_hp
	p.blocking = true
	p.yaw = 0.0
	p.hurt(50.0, p.global_position + Vector3(0, 0, -2))
	ok(is_equal_approx(p.hp, p.max_hp - 8.0), "blok zatrzymuje 80% obrazen od przodu")

	# Defeat
	var profile_before := int(Settings.profile.currency)
	p.blocking = false
	p.hurt(9999.0, Vector3.ZERO)
	await frames(3)
	ok(g.phase == Game.Phase.OVER and g.hud._over != null, "smierc solo konczy podejscie")
	ok(int(Settings.profile.currency) == profile_before + Tuning.currency_for(1), "wyplata waluty za 1 noc")
	Net.return_to_lobby()
	await frames(5)
	ok(get_tree().current_scene.name == "Lobby" and Game.inst == null, "nowe podejscie wraca do wyboru klasy")
	Net.leave_to_menu()
	await frames(5)


# --- Real key and mouse events through the input map ------------------------------------

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await frames(3)
	key(code, false)
	await frames(3)


func mouse(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = Vector2(5, 5)
	Input.parse_input_event(e)


func click(button: MouseButton) -> void:
	mouse(button, true)
	await frames(3)
	mouse(button, false)
	await frames(3)


func _input_run() -> void:
	var g := await start("archer", Classes.default_abilities("archer", Mastery.path_nodes("archer", 0)))
	var p := g.me()
	p.learn(["pierce"])  # Nothing at the start: the first node brings Wielostrzał.
	await frames(2)
	ok(p.abil == ["multishot", "pierce"], "pierwszy wezel uczy wielostrzalu")
	p.yaw = 0.0
	p.pitch = -0.3  # Beyond arm's reach: nothing to pick up there.
	await secs(0.5)
	var at := p.global_position
	key(KEY_W, true)
	await secs(0.5)
	key(KEY_W, false)
	ok(p.global_position.z < at.z - 1.0, "W: ruch do przodu")
	key(KEY_SPACE, true)
	await secs(0.2)
	key(KEY_SPACE, false)
	ok(p.global_position.y > 0.4, "Spacja: skok")
	await secs(1.0)
	await click(MOUSE_BUTTON_LEFT)
	ok(g.phase == Game.Phase.DAY, "LPM: umieszczenie artefaktu")
	ok(p.act.charge == 0.0 and g.shots.get_child_count() == 0, "stawianie artefaktu nie strzela z luku")
	await tap(KEY_2)
	ok(p.act.tool_name() == "axe", "2: siekiera w dloni")
	var tree: ResNode = g.world.nodes[0]
	p.global_position = tree.position + Vector3(0, 0.1, 1.6)
	p.yaw = 0.0
	p.pitch = -0.1
	await frames(5)
	ok(p.act.prompt_text == "", "z siekiera przy drzewie bez napisu: " + p.act.prompt_text)
	mouse(MOUSE_BUTTON_LEFT, true)
	await until(func() -> bool: return not tree.alive, 40.0)
	mouse(MOUSE_BUTTON_LEFT, false)
	ok(p.inv.box.count("wood") == ResNode.KINDS.tree.n, "przytrzymany LPM scina drzewo")
	p.inv.give("wood", Parts.DB.wall.cost.wood, false)
	await tap(KEY_4)
	await click(MOUSE_BUTTON_RIGHT)
	ok(g.hud._build.visible, "PPM z mlotkiem: menu budowania")
	await click(MOUSE_BUTTON_RIGHT)
	ok(not g.hud._build.visible, "PPM zamyka menu")
	p.global_position = g.structures.heart().position + Vector3(0, 0.1, 6)
	p.yaw = PI
	p.pitch = -0.4
	await secs(0.6)
	await click(MOUSE_BUTTON_LEFT)
	await secs(1.2)
	ok(g.structures.all.size() == 2, "LPM z mlotkiem stawia sciane (%s)" % p.builder.status)
	var wall: Structure = g.structures.all.values().back()
	var to := wall.position + Vector3(0, 1, 0) - p.eye()
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await secs(0.3)
	await tap(KEY_X)
	ok(g.structures.all.size() == 1, "X rozbiera element")
	await tap(KEY_TAB)
	ok(g.hud._inventory.visible, "Tab: ekwipunek")
	await tap(KEY_ESCAPE)
	ok(not g.hud.modal(), "Esc zamyka ekwipunek")
	await tap(KEY_ESCAPE)
	ok(g.hud._pause != null and get_tree().paused, "Esc: pauza solo")
	await tap(KEY_ESCAPE)
	ok(not get_tree().paused, "Esc: wznowienie")
	await tap(KEY_1)
	p.yaw = 0.0
	p.pitch = 0.1
	mouse(MOUSE_BUTTON_LEFT, true)
	await secs(1.0)
	ok(p.act.charge > 0.8, "przytrzymany LPM napina luk")
	mouse(MOUSE_BUTTON_LEFT, false)
	await frames(6)
	ok(g.shots.get_child_count() == 1, "puszczenie wypuszcza strzale")
	ok(p.inv.box.count("arrow") == 39, "strzal zuzywa strzale")
	await tap(KEY_Q)
	ok(p.inv.box.count("arrow") == 36, "wielostrzal zuzywa trzy")
	ok(p.act.cds.get("multishot", 0.0) > 0.0, "Q: umiejetnosc")
	p.inv.box.take("arrow", 99)
	p.act.cds.clear()
	ok(not p.act.use_ability(0), "bez strzal nie ma wielostrzalu")
	await secs(0.5)
	mouse(MOUSE_BUTTON_LEFT, true)
	await secs(0.5)
	ok(p.act.charge == 0.0, "bez strzal luk sie nie napina")
	mouse(MOUSE_BUTTON_LEFT, false)
	for id: String in ["wood", "stone", "fiber"]:
		p.inv.give(id, 2, false)
	p.inv.req_craft.rpc_id(1, "arrow", _station_for("arrow"))
	ok(p.inv.box.count("arrow") == 0, "host odrzuca strzaly bez warsztatu")
	g.structures.place("workbench", p.global_position + Vector3.RIGHT * 3, 0.0)
	p.inv.req_craft.rpc_id(1, "arrow", _station_for("arrow"))
	_finish_craft(p.inv, "arrow")
	ok(p.inv.box.count("arrow") == 20, "strzaly powstaja w warsztacie")
	p.hp = 20.0
	await tap(KEY_5)
	ok(p.hp == 55.0 and p.inv.box.count("potion_hp") == 1, "5: mikstura leczy")
	Net.leave_to_menu()
	await frames(5)


# --- Placing with the crosshair ------------------------------------------------------------

func look_at_point(p: Player, at: Vector3) -> void:
	var d := at - p.eye()
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())


## Aims the hammer and waits for the ghost to follow.
func aim(p: Player, at: Vector3) -> void:
	look_at_point(p, at)
	await frames(4)


func ghost_at(p: Player, pos: Vector3) -> bool:
	var there: Vector3 = p.builder._ghost.global_position
	if there.distance_to(pos) > 0.06:
		print("        duch: %s zamiast %s (%s)" % [there, pos, p.builder.status])
		return false
	return true


func _build_run() -> void:
	var g := await start("warrior", Classes.default_abilities("warrior", Mastery.path_nodes("warrior", 0)))
	var p := g.me()
	g.structures.place("heart", Vector3(0, 0, -20), 0.0)
	for id: String in ["wood", "stone", "fiber", "herb", "crystal"]:
		p.inv.give(id, 120 if id == "wood" else 60, false)
	p.global_position = Vector3(0, 0.05, 4)
	await tap(KEY_4)
	await secs(0.4)
	p.builder.choose("wall")

	await aim(p, Vector3(0.3, 0, 0.5))
	ok(ghost_at(p, Vector3(0.3, 0, 0.5)), "duch stoi dokladnie pod celownikiem")
	await click(MOUSE_BUTTON_LEFT)
	await secs(1.2)
	var first: Structure = g.structures.all.values().back()
	ok(first.part == "wall" and first.position.distance_to(Vector3(0.3, 0, 0.5)) < 0.06, "element staje pod celownikiem")
	g.structures.remove(first.sid)
	await frames(3)

	# Turning: R is a quarter turn and does not fire the ability on the same key.
	await aim(p, Vector3(0, 0, 0))
	var yaw := p.builder._yaw
	await tap(KEY_R)
	ok(is_equal_approx(absf(wrapf(p.builder._yaw - yaw, -PI, PI)), PI / 2.0), "R obraca o 90 stopni")
	ok(p.act.cds.is_empty() and p.act.tool_name() == "hammer", "R z mlotkiem nie odpala umiejetnosci")
	var turned := p.builder._yaw
	await aim(p, Vector3(3, 0, 3))
	ok(is_equal_approx(p.builder._yaw, turned), "rozgladanie sie nie obraca elementu")
	for i in 3:
		await tap(KEY_R)
	ok(absf(wrapf(p.builder._yaw - yaw, -PI, PI)) < 0.01, "cztery obroty wracaja do poczatku")

	# Walls: sideways, on top, round the corner.
	g.structures.place("wall", Vector3.ZERO, 0.0)
	await frames(3)
	await aim(p, Vector3(2.25, 0, 0.5))
	ok(p.builder.joined and ghost_at(p, Vector3(2.5, 0, 0)), "ziemia obok sciany: przedluzenie muru")
	await aim(p, Vector3(1.15, 0.8, 0.15))
	ok(ghost_at(p, Vector3(2.5, 0, 0)), "bok sciany: przedluzenie muru")
	await aim(p, Vector3(0.2, 2.52, 0.15))
	ok(ghost_at(p, Vector3(0, 2.75, 0)), "gora sciany: nastepne pietro")
	await tap(KEY_R)
	await aim(p, Vector3(1.15, 0.8, 0.15))
	ok(ghost_at(p, Vector3(1.25, 0, 1.25)) and is_equal_approx(absf(p.builder._yaw), PI / 2.0), "obrocona sciana tworzy naroznik")
	await click(MOUSE_BUTTON_LEFT)
	await secs(1.2)
	ok(g.structures.all.size() == 3 and g.structures.taken("wall", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(1.25, 0, 1.25))), "naroznik postawiony")
	p.builder.choose("floor")
	await aim(p, Vector3(0, 2.58, 0.15))
	ok(ghost_at(p, Vector3(0, 2.75, 1.25)) and p.builder.ok, "podloga opiera sie o szczyt sciany")
	p.builder.choose("gate")
	await tap(KEY_R)
	await aim(p, Vector3(-1.15, 0.8, 0.15))
	ok(ghost_at(p, Vector3(-2.5, 0, 0)), "brama wpasowuje sie w linie muru")

	# Far from any piece nothing pulls the ghost away, and Alt always wins.
	await aim(p, Vector3(-4, 0, 3))
	ok(not p.builder.joined and ghost_at(p, Vector3(-4, 0, 3)), "z dala od budowli duch zostaje pod celownikiem")
	key(KEY_ALT, true)
	await aim(p, Vector3(-1.25, 0, 0.5))
	ok(not p.builder.joined and ghost_at(p, Vector3(-1.25, 0, 0.5)), "Alt wylacza laczenie")
	key(KEY_ALT, false)

	# A piece set at an odd angle passes its own grid on.
	g.structures.place("floor", Vector3(-4, 0, 1), 0.4)
	await frames(3)
	p.builder.choose("floor")
	await aim(p, Vector3(-4, 0, 1) + Basis(Vector3.UP, 0.4) * Vector3(0.1, 0.15, 1.15))
	ok(ghost_at(p, Vector3(-4, 0, 1) + Basis(Vector3.UP, 0.4) * Vector3(0, 0, 2.5)), "podloga laczy sie z podloga pod katem")
	p.builder.choose("chest")
	await aim(p, Vector3(0, 0.6, 0.1))
	ok(not p.builder.joined and p.builder._ghost.global_position.z > 0.3, "skrzynia staje przed sciana, nie w niej")
	Net.leave_to_menu()
	await frames(5)


## Walks through doors and gates with real keys: bare, with floors, with a storey above, off-centre, both ways.
func _gate_run() -> void:
	var g := await start("warrior", Classes.default_abilities("warrior", Mastery.path_nodes("warrior", 0)))
	var p := g.me()
	g.structures.place("heart", Vector3(0, 0, -30), 0.0)
	# Random trees and ruins must not stand in the way of the test.
	for b: Node in g.world.get_children():
		if b is StaticBody3D and b.position.y > -0.5 and b.position.y < 5.0:
			b.collision_layer = 0
	var i := 0
	for parts: Array in [[], [-1], [1], [-1, 1], [-1, 1, "roof"], [-1, "roof"], ["wall"]]:
		var at := Vector3(-18.0 + i * 6.0, 0, 8)
		i += 1
		var gate: Structure = g.structures.all[g.structures.place("door", at, 0.0)]
		for x: Variant in parts:
			if x is int:
				g.structures.place("floor", at + Vector3(0, 0, x * 1.25), 0.0)
			elif x == "wall":
				g.structures.place("wall", at + Vector3(0, 2.75, 0), 0.0)
			else:
				for z: int in [-1, 1]:
					g.structures.place("floor", at + Vector3(0, 2.75, z * 1.25), 0.0)
		await frames(5)
		ok(not await _walk_through(p, at, 0.0), "zamkniete drzwi zatrzymuje %s" % [parts])
		g.structures.req_toggle.rpc_id(1, gate.sid)
		await secs(0.4)
		for yaw: float in [0.0, PI]:
			for off: float in [-0.35, 0.0, 0.35]:
				ok(await _walk_through(p, at + Vector3(off, 0, 0), yaw), "otwarte drzwi przepuszcza %s kierunek %.0f bok %.2f" % [parts, yaw, off])
	var entrance := Vector3(0, 0, -15)
	var large := g.structures.place("gate", entrance, 0.0)
	ok(not await _walk_through(p, entrance, 0.0), "zamknieta brama zatrzymuje")
	g.structures.req_toggle.rpc_id(1, large)
	await secs(0.4)
	for offset: float in [-0.83, 0.0, 0.83]:
		ok(await _walk_through(p, entrance + Vector3.RIGHT * offset, 0.0), "oba skrzydla bramy otwarte %.2f" % offset)
	g.structures.req_toggle.rpc_id(1, large)
	await secs(0.4)
	ok(not await _walk_through(p, entrance, PI), "ponownie zamknieta brama zatrzymuje")
	# Stairs up to a floor: one held key, no jump, and the same way down.
	for low: float in [0.0, 0.15]:
		for above: bool in [false, true]:
			var at := Vector3(-12.0 + low * 80.0 + (6.0 if above else 0.0), low, 20)
			g.structures.place("stairs", at, 0.0)
			for x: float in [-5.0, -2.5]:
				g.structures.place("floor", Vector3(at.x, 2.75, at.z + x), 0.0)
			if low > 0.0:
				for z: float in [0.0, 2.5]:
					g.structures.place("floor", Vector3(at.x, 0, at.z + z), 0.0)
			if above:
				g.structures.place("wall", at + Vector3(0, 0, -1.25), 0.0)
			p.velocity = Vector3.ZERO
			p.global_position = at + Vector3(0.2, 0.1, 2.5)
			p.yaw = 0.0
			await frames(20)
			var slowest := INF
			var last := p.global_position
			key(KEY_W, true)
			await frames(15)
			for n in 175:
				await frames(1)
				if p.global_position.z < at.z - 3.5:
					break
				if n % 10 == 9:
					slowest = minf(slowest, (p.global_position - last).length())
				if n % 10 == 9:
					last = p.global_position
			key(KEY_W, false)
			await frames(15)
			ok(p.global_position.z < at.z - 2.0 and absf(p.global_position.y - 2.90) < 0.1, "schody na podloge bez skoku (%.2f, sciana %s)" % [low, above])
			ok(slowest > 0.35, "bez zaciecia na krawedzi: %.2f m na 10 klatek" % slowest)
			p.global_position = at + Vector3(0.2, 3.0, -2.5)
			p.velocity = Vector3.ZERO
			p.yaw = PI
			await frames(20)
			key(KEY_W, true)
			await frames(95)
			key(KEY_W, false)
			await frames(15)
			ok(p.global_position.z > at.z + 0.8 and p.global_position.y < 0.6, "zejscie schodami")

	# Spikes stand in front of a wall, whichever side is aimed at, and in a row with other spikes.
	for yaw: float in [0.0, PI / 2.0, 0.4]:
		var at := Vector3(-8.0 + yaw * 10.0, 0, -8)
		var b := Basis(Vector3.UP, yaw)
		var wall: Structure = g.structures.all[g.structures.place("wall", at, yaw)]
		p.velocity = Vector3.ZERO
		p.global_position = at + b * Vector3(0, 0.05, 4)
		await frames(5)
		if p.act.tool_name() != "hammer":
			p.act.select(3)
		await secs(0.4)
		p.builder.choose("spikes")
		p.inv.give("wood", 20, false)
		for spot: Vector3 in [Vector3(0.2, 0.8, 0.1), Vector3(0.2, 0, 0.3)]:
			await aim(p, at + b * spot)
			var l := wall.to_local(p.builder._ghost.global_position)
			ok(p.builder.ok and not p.builder.joined and absf(l.y) < 0.05 and absf(l.z) > 0.5 and absf(l.z) < 1.1, "kolce przed sciana %s: %s %s" % [spot, l, p.builder.status])
		await click(MOUSE_BUTTON_LEFT)
		await secs(0.85)
		ok(g.structures.all.values().back().part == "spikes", "kolce postawione")
		ok(not g.structures.check("spikes", Transform3D(b, at)).ok, "kolce nie wchodza w sciane")
		var first: Structure = g.structures.all.values().back()
		await aim(p, first.to_global(Vector3(1.6, 0, 0.2)))
		ok(p.builder.joined, "kolce lacza sie z kolcami")
	Net.leave_to_menu()
	await frames(5)


func _walk_through(p: Player, at: Vector3, yaw: float) -> bool:
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.7)
	p.velocity = Vector3.ZERO
	p.global_position = at + back + Vector3(0, 0.25, 0)
	p.yaw = yaw
	p.pitch = 0.0
	await frames(25)
	key(KEY_W, true)
	await frames(55)
	key(KEY_W, false)
	await frames(10)
	return (p.global_position - at).dot(back) < -0.8


# --- Mouse clicks on real controls ---------------------------------------------------------

func mouse_at(pos: Vector2, button := MOUSE_BUTTON_NONE, down := false, mask := 0) -> void:
	var e: InputEventMouse
	if button == MOUSE_BUTTON_NONE:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
	e.button_mask = mask
	e.position = pos
	e.global_position = pos
	if e is InputEventMouseMotion:
		e.relative = pos - _mouse_pos  # Godot starts a drag from accumulated relative motion.
	_mouse_pos = pos
	get_tree().root.push_input(e, true)


func press(c: Control, button := MOUSE_BUTTON_LEFT) -> void:
	var at := c.get_global_rect().get_center()
	mouse_at(at)
	await frames(2)
	mouse_at(at, button, true, 1)
	await frames(2)
	mouse_at(at, button, false)
	await frames(4)


func find_button(text: String) -> Button:
	for b: Button in get_tree().root.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree():
			continue
		if b.text == text:
			return b
		for l: Label in b.find_children("*", "Label", true, false):
			if l.text == text:
				return b
	return null


func drag(a: Control, b: Vector2) -> void:
	var from := a.get_global_rect().get_center()
	mouse_at(from)
	await frames(2)
	mouse_at(from, MOUSE_BUTTON_LEFT, true, 1)
	await frames(2)
	for i in 6:
		mouse_at(from.lerp(b, (i + 1) / 6.0), MOUSE_BUTTON_NONE, false, 1)
		await frames(1)
	mouse_at(b, MOUSE_BUTTON_LEFT, false)
	await frames(4)


func at_node(n: String) -> Button:
	return get_tree().current_scene.find_child(n, true, false)


## Start screen with a mage: subclass change, points and keys.
func _lobby_run() -> void:
	var stage: ShowStage = get_tree().current_scene._stage
	ok(stage.body.cls == "mage" and stage.body.model != null and stage.body.in_hands() == ["staff", ""], "scena: mag stoi na scenie, model z kosturem")
	await press(find_button("Wojownik"))
	await frames(2)
	ok(stage.body.cls == "warrior" and stage.body.model != null and stage.body.state == "show", "scena: wojownik wchodzi z pokazem")
	ok(stage.body.stance == "ready", "scena: po pokazie zostaje w gotowosci do walki (w grze stoi spokojnie)")
	ok(stage.body.in_hands() == ["sword", "shield"], "scena: miecz i tarcza w rekach")
	var r := stage.get_global_rect()
	ok(r.size.x >= 400 and r.size.y >= 500, "scena jest duza: %s" % r.size)
	await press(find_button("Mag"))
	ok(stage.body.cls == "mage", "scena wraca do maga")
	ok(Net.me().abil == ["nova", "chain", "meteor"], "zestaw niszczyciela")
	await press(at_node("Slot_0"))
	await press(at_node("Slot_2"))
	ok(Net.me().abil == ["meteor", "chain", "nova"], "dwa klikniecia zamieniaja klawisze")
	await press(find_button("Rozdaj od nowa"))
	ok(Net.me().perks.is_empty() and Net.me().abil.is_empty(), "rozdanie od nowa zwraca punkty i umiejetnosci")
	await press(at_node("Perk_meteor"))
	ok(Net.me().perks.is_empty(), "dalszy wezel jest zamkniety")
	await press(at_node("Perk_chain"))
	await press(at_node("Perk_combust"))
	await press(at_node("Perk_meteor"))
	ok(Net.me().perks == ["chain", "combust", "meteor"], "punkty wydaje sie na ekranie startu")
	await press(find_button("Kriomanta"))
	ok(Net.me().perks == Mastery.path_nodes("mage", 1) and "blizzard" in Net.me().abil, "jedno klikniecie zmienia podklase")
	await press(find_button("Niszczyciel"))
	ok(Net.me().perks == ["chain", "combust", "meteor"], "podklasa pamieta swoj uklad")
	var lvl := int(Settings.profile.mastery.mage)
	Settings.profile.mastery.mage = 0
	Settings.reset_perks("mage")
	await press(find_button("Wojownik"))
	await press(find_button("Mag"))
	var shown := get_tree().current_scene._paths.get_child(0) as Button
	ok(Net.me().perks.is_empty() and shown.get_theme_stylebox("normal").border_width_left == 1, "bez punktow zadna podklasa nie jest wybrana")
	await press(find_button("Kriomanta"))
	ok(Net.me().perks.is_empty() and at_node("Perk_blizzard") != null, "mozna tylko obejrzec druga droge")
	Settings.profile.mastery.mage = lvl
	Settings.switch_path("mage", 0)
	await press(find_button("Wojownik"))
	await press(find_button("Mag"))
	ok(Net.me().perks == Mastery.path_nodes("mage", 0).slice(0, Mastery.points(Settings.mastery_level("mage"))), "z punktami podklasa wraca, wezly po kolei")
	ok(get_tree().current_scene._stats.get_child_count() == 16, "cztery paski statystyk klasy")
	ok(find_button("Maestrie") == null and find_button("Drzewko progresji") == null, "bez zbednych przyciskow")
	# A sniper knows one ability too many.
	await press(find_button("Łucznik"))
	var spare := at_node("Slot_3")
	ok(Net.me().abil.size() == 3 and spare != null, "czwarta umiejetnosc czeka w zapasie")
	await press(spare)
	await press(at_node("Slot_0"))
	ok(Net.me().abil == ["mark", "pierce", "backstep"], "zapasowa wchodzi na klawisz: %s" % [Net.me().abil])
	# A full release roster must fit.
	add_classes(12)
	Net.return_to_lobby()
	await frames(6)
	var grid: ClassGrid = get_tree().current_scene.find_children("*", "ClassGrid", true, false)[0]
	var view := get_viewport().get_visible_rect()
	var fits := grid.tiles.size() == 12 and grid.get_v_scroll_bar().max_value <= grid.size.y
	for b: Button in grid.tiles.values():
		fits = fits and grid.get_global_rect().encloses(b.get_global_rect())
	ok(fits and view.encloses(find_button("Rozpocznij podejście").get_global_rect()), "12 klas miesci sie bez przewijania")
	await press(grid.tiles.test_9)
	ok(Net.me().cls == "test_9", "dwunasta klasa daje sie wybrac")
	remove_classes()
	Net.set_my_loadout("mage", [], false)
	Net.return_to_lobby()
	await frames(6)
	ok(Net.me().cls == "mage", "lobby wraca do maga")


## Stand-ins for the classes that do not exist yet.
func add_classes(total: int) -> void:
	var real := Classes.ORDER.duplicate()
	for i in range(1, total - real.size() + 1):
		var like: String = real[i % real.size()]
		var id := "test_%d" % i
		Classes.DB[id] = Classes.DB[like].duplicate()
		Classes.DB[id].name = "Nowa klasa %d" % i
		Mastery.PATHS[id] = Mastery.PATHS[like]
		Classes.ORDER.append(id)


func remove_classes() -> void:
	for id: String in Classes.ORDER.filter(func(c: String) -> bool: return c.begins_with("test_")):
		Classes.ORDER.erase(id)
		Classes.DB.erase(id)
		Mastery.PATHS.erase(id)


func recipe_button(rows: Node, item: String) -> Button:
	for button: Button in rows.find_children("*", "Button", true, false):
		for label: Label in button.get_parent().find_children("*", "Label", true, false):
			if label.text == Items.get_name_of(item):
				return button
	return null


func _ui_run() -> void:
	get_tree().change_scene_to_file(Net.MENU)
	await frames(5)
	await press(find_button("Graj"))
	await press(find_button("Graj solo"))
	ok(get_tree().current_scene.name == "Lobby", "menu: Graj solo otwiera wybor klasy")
	await press(find_button("Mag"))
	ok(Net.me().cls == "mage", "karta klasy wybiera maga")
	await _lobby_run()
	await press(find_button("Rozpocznij podejście"))
	await frames(10)
	var g := Game.inst
	ok(g != null and g.started and g.me().cls == "mage", "start podejscia")
	var p := g.me()
	g.structures.place("heart", Vector3(0, 0, -6), 0.0)
	g.structures.place("workbench", Vector3(1, 0, -2), 0.0)
	for id: String in ["wood", "fiber", "cloth"]:
		p.inv.give(id, 40)
	p.inv.give("hammer", 1)
	await frames(5)
	p.act.select(3)
	g.hud.open_build()
	await frames(5)
	await press(find_button("Podłoga"))
	ok(p.builder.part == "floor" and not g.hud._build.visible, "menu budowania wybiera element")
	g.hud.open_inventory(-1, _station_for("mage_chest_0"))
	await frames(8)
	var make := recipe_button(g.hud._inventory._recipes, "mage_chest_0")
	(g.hud._inventory._recipes.get_parent() as ScrollContainer).ensure_control_visible(make)
	await frames(3)
	ok(make != null and not make.disabled, "przepis dostepny przy warsztacie")
	var hp0 := p.max_hp
	await press(make)
	_finish_craft(p.inv, "mage_chest_0")
	ok(p.inv.gear.chest == "mage_chest_0" and p.max_hp == hp0 + Items.hp_of("chest", 0), "napiersnik do pustego miejsca od razu na siebie, z zyciem")
	# Crafting can rebuild the list, freeing the previous button.
	await press(recipe_button(g.hud._inventory._recipes, "mage_chest_0"))
	_finish_craft(p.inv, "mage_chest_0")
	ok(p.inv.box.count("mage_chest_0") == 1, "drugi trafia do plecaka")
	var slots: GridContainer = g.hud._inventory._slots
	var worn: Array[ItemSlot] = g.hud._inventory._gear_slots
	var chest_slot := worn[Items.GEAR_SLOTS.find("chest")]
	await press(chest_slot, MOUSE_BUTTON_RIGHT)
	ok(p.inv.gear.chest == "" and p.inv.box.count("mage_chest_0") == 2 and p.max_hp == hp0, "prawy klik na miejscu zbroi zdejmuje ja")
	var i := p.inv.box.slots.find_custom(func(s: Variant) -> bool: return s != null and s.id == "mage_chest_0")
	await press(slots.get_child(i), MOUSE_BUTTON_RIGHT)
	ok(p.inv.gear.chest == "mage_chest_0", "prawy klik zaklada pancerz")
	p.inv.give("mage_helm_0", 1)
	await frames(2)
	i = p.inv.box.slots.find_custom(func(s: Variant) -> bool: return s != null and s.id == "mage_helm_0")
	await drag(slots.get_child(i), worn[Items.GEAR_SLOTS.find("helm")].get_global_rect().get_center())
	ok(p.inv.gear.helm == "mage_helm_0", "przeciagniecie na miejsce helmu zaklada helm")
	i = p.inv.box.slots.find_custom(func(s: Variant) -> bool: return s != null and s.id == "mage_chest_0")
	await drag(slots.get_child(i), worn[Items.GEAR_SLOTS.find("helm")].get_global_rect().get_center())
	ok(p.inv.gear.helm == "mage_helm_0" and p.inv.box.count("mage_chest_0") == 1, "napiersnik nie wejdzie na glowe")
	await drag(worn[Items.GEAR_SLOTS.find("helm")], slots.get_child(p.inv.box.slots.find(null)).get_global_rect().get_center())
	ok(p.inv.gear.helm == "" and p.inv.box.count("mage_helm_0") == 1, "helm przeciagniety do plecaka")
	p.inv.box.take("mage_helm_0", 1)
	p.inv.box.take("mage_chest_0", 1)
	p.inv.push()
	await secs(0.3)
	await drag(slots.get_child(0), slots.get_child(17).get_global_rect().get_center())
	ok(p.inv.box.slots[17] != null and p.inv.box.slots[0] == null, "przeciaganie przenosi przedmiot")
	await drag(slots.get_child(17), Vector2(20, 500))
	ok(p.inv.box.slots[17] == null and g.drops.all.size() == 1, "przeciagniecie poza okno upuszcza przedmiot")
	g.hud._inventory.visible = false
	g.start_night()
	await frames(2)
	g.raid.kill_all()
	g.clock = 0.01
	await until(func() -> bool: return g.hud._reward.visible)
	await frames(2)
	var cards := g.hud._reward.find_children("*", "Button", true, false)
	await press(cards[1])
	ok(not g.hud._reward.visible and g._pending_rewards.is_empty(), "klik wybiera nagrode")
	p.hurt(9999.0, Vector3.ZERO)
	await frames(5)
	await press(find_button("Nowe podejście"))
	ok(get_tree().current_scene.name == "Lobby" and Net.me().cls == "mage", "Nowe podejscie: lobby pamieta klase")
	Net.leave_to_menu()
	await frames(5)
