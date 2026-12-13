extends "res://tests/smoke.gd"
## Test range and developer tools. Run:
##   godot --headless --path . --fixed-fps 60 res://tests/sandbox.tscn
## With a window and "-- <folder>" it also saves screenshots of every panel tab.

var _out := ""


const STRETCH_LIMIT := 0.09  ## Share of back-panel edges torn or squashed in the worst pose: 0.066 now, 0.141 before the skirt.


func _ready() -> void:
	if get_parent() != get_tree().root or name != "SandboxDriver":
		var me: Node = get_script().new()
		me.name = "SandboxDriver"
		get_tree().root.add_child.call_deferred(me)
		return
	if not OS.get_cmdline_user_args().is_empty():
		_out = OS.get_cmdline_user_args()[0] + "/"
	process_mode = Node.PROCESS_MODE_ALWAYS
	Hud.grab_mouse = false
	_sandbox()


func hotkey(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
	await frames(6)


func shot(n: String) -> void:
	if _out != "":
		await frames(4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out + n + ".png")


func _sandbox() -> void:
	var saved: Dictionary = Settings.profile.duplicate(true)
	Net.start_sandbox(7)
	await frames(15)
	var g := Game.inst
	var t := g.tools
	var p := g.me()
	ok(t != null and g.phase == Game.Phase.DAY and g.structures.heart() != null, "poligon startuje z artefaktem")
	var clock := g.clock
	await secs(0.5)
	ok(g.clock == clock, "zegar stoi")
	p.hurt(9999.0, Vector3.ZERO)
	ok(p.hp == p.max_hp, "niesmiertelnosc")

	await hotkey(KEY_F1)
	ok(t.open and g.hud.modal(), "F1 otwiera panel")
	for i in t._tabs.get_tab_count():
		t._tabs.current_tab = i
		await frames(2)
		await shot("panel_%d" % i)
	await hotkey(KEY_ESCAPE)
	ok(not t.open and g.hud._pause == null, "Esc zamyka panel bez pauzy")

	p.yaw = 0.0
	p.pitch = -0.3
	await hotkey(KEY_F5)
	ok(g.raid.all.size() == 1, "F5 przywoluje potwora")
	var e: Enemy = g.raid.all.values()[0]
	await secs(1.0)
	ok(e._target != null, "potwor dziala w dzien")
	t.set_flag("freeze", true)
	await frames(2)
	var at := e.global_position
	await secs(0.5)
	ok(e.global_position.distance_to(at) < 0.01, "zamrozone potwory stoja")
	t.set_flag("freeze", false)
	await hotkey(KEY_F11)
	ok(g.raid.all.is_empty(), "F11 usuwa potwory")
	t._hits.clear()
	t._dummy = true
	t.spawn("ghoul", 3)
	t._dummy = false
	e = g.raid.all.values()[0]
	t.nums.damage = 1000.0
	e.take(50.0, 1)
	t.nums.erase("damage")
	ok(g.raid.all.size() == 3 and not e.dead and e.hp == e.max_hp, "manekin nie ginie")
	ok(t._hits.size() == 1, "licznik DPS zbiera trafienia")
	t.set_flag("paths", true)
	t.set_flag("nav", true)
	t.set_flag("shapes", true)
	await t.sample_fort()
	await frames(5)
	ok(g.structures.all.size() == 57, "przykladowa twierdza (%d)" % g.structures.all.size())
	var up: Structure = null
	for s: Structure in g.structures.all.values():
		if s.position.y > 1.5:
			up = s
	ok(up != null and not up.links.is_empty(), "elementy sa polaczone")
	p.global_position = Vector3(0, 0.1, 10)
	t.spawn("ghoul", 2)
	await secs(0.8)
	await shot("overlay")
	for f: String in ["paths", "nav", "shapes"]:
		t.set_flag(f, false)
	t.clear_enemies()
	var count := g.structures.all.size()
	t.save_fort()
	t.clear_structures()
	ok(g.structures.all.size() == 1, "usuwanie budowli zostawia artefakt")
	await t.load_fort()
	ok(g.structures.all.size() == count, "zapis i odczyt ukladu")
	t.clear_structures()
	await frames(3)

	t.set_flag("build", true)
	t.clear_inventory()
	p.global_position = Vector3(5, 0.1, 5)
	await frames(3)
	g.structures.req_place.rpc_id(1, "floor", p.global_position + Vector3(3, 3, 0), 0.0)
	await frames(3)
	ok(g.structures.all.size() == 2, "darmowe budowanie w powietrzu")
	t.set_flag("build", false)

	var y := p.global_position.y
	await hotkey(KEY_F2)
	Input.action_press("jump")
	await secs(0.4)
	Input.action_release("jump")
	ok(p.global_position.y > y + 2.0, "latanie")
	await hotkey(KEY_F2)
	var was := t.aim_point()
	await hotkey(KEY_F12)
	ok(p.global_position.distance_to(was) < 4.0, "teleport do celownika")

	for cls: String in ["mage", "archer", "warrior"]:
		t.set_class(cls)
		await frames(6)
		ok(p.cls == cls and p.hp == Classes.DB[cls].hp and g.hud.is_inside_tree() and p.inv.weapon.begins_with(Items.weapon_line(cls)), "zmiana klasy: " + cls)
		t.set_class(cls, [Classes.DB[cls].pool[3]])
		p.stamina = 100.0
		await frames(6)
		ok(p.abil[0] == Classes.DB[cls].pool[3] and p.act.use_ability(0), "  inna umiejetnosc na Q")
	t.set_class("archer")
	var order := t._abil_box.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text.get_slice("]  ", 1) if "]" in b.text else b.text)
	ok(order == ["Wielostrzał", "Strzał przebijający", "Odskok", "Znamię", "Sidła", "Ognista strzała"], "umiejetnosci od startowej do najlepszej: %s" % [order])
	t.set_class("warrior")
	await frames(6)
	await hotkey(KEY_F1)
	ok(t.open, "F1 dziala po zmianie klasy")
	await hotkey(KEY_ESCAPE)
	ok(not t.open and g.hud._pause == null, "Esc po zmianie klasy")

	for id: String in Items.DB:
		t.clear_inventory()
		t.give(id)
	ok(p.inv.weapon == "sword_4" and p.inv.armor == "armor_4", "rozdawanie przedmiotow")
	t.clear_inventory()

	# Health bar and armour in the HUD.
	var hud := g.hud
	await frames(2)
	ok(hud._armor_badge.rarity == 4 and p.armor_r == 4, "pancerz 4: ikona przy pasku i stan u wszystkich")
	ok(ArmorBadge.icon_of(4) == "armor_4" and Items.DB.armor_4.icon == "armor_4", "kazdy pancerz ma wlasna ikone")
	t.give("armor_0")
	await frames(2)
	ok(hud._armor_badge.rarity == 0 and p.armor_r == 0 and hud._armor_name.text == "bez pancerza", "bez pancerza: ikona zwyklego stroju")
	t.give("armor_2")
	t.set_hp(1.0)
	await frames(2)
	var full: Color = hud._hp.fill_color()
	t.set_hp(0.5)
	await frames(2)
	ok(hud._hp._trail > hud._hp.frac() + 0.1 and hud._hp._flash > 0.0, "po ciosie: odlamek straty zostaje i pasek blyska")
	await secs(1.5)
	ok(absf(hud._hp._trail - hud._hp.frac()) < 0.01, "odlamek straty splywa")
	ok(hud._hp.fill_color() != full and hud._hp.beat() == 0.0, "pol zycia: inny kolor, bez bicia serca")
	t.set_hp(0.15)
	await until(func() -> bool: return hud._hp.beat() > 0.5, 3.0)
	ok(hud._hp.beat() > 0.5, "malo zycia: pasek bije jak serce")
	await shot("hp_low")
	t.set_hp(1.0)
	await frames(2)
	ok(hud._hp._shown < hud._hp.frac(), "leczenie wypelnia pasek plynnie")
	await secs(0.6)
	ok(absf(hud._hp._shown - 1.0) < 0.01, "i dochodzi do pelna")
	hud.preview_mate = true
	await frames(2)
	ok(hud._team_rows.has(-1) and hud._team_rows[-1][2].rarity == 2, "wiersz druzyny z ikona pancerza")
	await shot("hud_armor")
	hud.preview_mate = false
	await frames(2)
	ok(not hud._team_rows.has(-1), "wiersz podgladu znika")
	t.spawn_mannequin()
	await frames(2)
	var plate: Nameplate = t.mannequin.get_node("Nameplate")
	ok(plate.rarity == 2 and plate.badge.visible, "ikona pancerza nad glowa (manekin nosi twoj pancerz)")
	if _out != "":
		t.give("armor_4")
		await secs(0.3)
		await shot("nameplate")
	t.give("armor_0")
	await frames(2)
	ok(not plate.badge.visible, "bez pancerza nad glowa sam nick")
	t.clear_mannequin()

	# Progression, ammunition and the newest pieces.
	ok(Progress.TREE.keys().all(func(n: String) -> bool: return p.knows(n)), "poligon zna cale drzewko")
	t.set_tree([])
	ok(not Parts.known("slit", p) and not p.inv.has_tool("hook"), "drzewko da sie zablokowac")
	t.toggle_node("slit")
	ok(Parts.known("slit", p), "i odblokowac jeden wezel")
	t.set_tree(Progress.TREE.keys())
	# The class model as the other players see it.
	t.set_class("warrior")
	t.spawn_mannequin()
	var m: ClassBody = t.mannequin
	ok(m != null and m.model != null and m._gear.size() == 2, "manekin wojownika: model z mieczem i tarcza w rekach")
	var grip: Dictionary = t.sword_grip(m)
	ok(not grip.is_empty() and grip.length > 0.85 and grip.length < 1.05, "miecz wojownika jest caly (%.2f m)" % grip.get("length", 0.0))
	ok(not grip.is_empty() and grip.near < 0.25 and grip.far > 0.6, "miecz trzymany za rekojesc, ostrzem od dloni (%.2f / %.2f m)" % [grip.get("near", 0.0), grip.get("far", 0.0)])
	for tool: String in ToolProps.TOOLS:
		var holder := Node3D.new()
		ToolProps.build(holder, tool)
		ok(holder.get_child_count() > 0, "narzedzie %s ma wyglad w dloni (%s)" % [tool, "model" if ToolProps.has_model(tool) else "bryly"])
		holder.free()
	for cls: String in ClassBody.MODELS:
		ok(FileAccess.file_exists("res://tools/art/classes/%s.json" % cls), "model klasy %s ma plik ustawien do odtworzenia (tools/art/classes)" % cls)
	var sym := t.body_symmetry(m)
	ok(sym > 0.97, "zbroja wojownika jest symetryczna lewo-prawo (%d%% punktow ma odbicie)" % roundi(sym * 100.0))
	var flaps := t.loose_cloth(m)
	ok(flaps >= 0 and flaps < 20, "szata wojownika nie zwisa paskami za nogami (%d punktow)" % flaps)
	var brown := t.leg_brown(m)
	ok(brown >= 0.0 and brown < 0.18, "nogi wojownika sa stalowe jak reszta zbroi, nie brazowe (%d%% brazu na goleniach)" % roundi(brown * 100.0))
	var detail := t.armour_detail(m)
	ok(detail.texture >= 2048 and detail.metal > 0.5, "zbroja wojownika ma ostre tekstury Tripo i lsniaca stal (%d px, %d%% z metalem)" % [detail.texture, roundi(detail.metal * 100.0)])
	var stretch := 0.0
	var stretch_at := ""
	for c: Array in [["idle", 0.3], ["walk", 0.25], ["attack", 0.5], ["block", 0.5]]:
		var st := t.hip_stretch(m, c[0], c[1], true)
		if st > stretch:
			stretch = st
			stretch_at = c[0]
	print("    rozciaganie tylnej poly: %.2f%% (%s)" % [stretch * 100.0, stretch_at])
	ok(stretch >= 0.0 and stretch < STRETCH_LIMIT, "tylna pola szaty nie wygina sie ani nie rwie w ruchu (%.1f%% krawedzi, %s)" % [stretch * 100.0, stretch_at])
	t.spawn_mannequin()
	m = t.mannequin
	await frames(2)
	var facing := m.global_basis.z
	t.turn_mannequin(90.0)
	ok(m.global_basis.z.dot(facing) < 0.01, "manekina da sie obrocic, zeby obejrzec go z boku i od tylu")
	t.mannequin_play("run")
	await until(func() -> bool: return m.state == "run")
	ok(m.state == "run" and m.anim.current_animation == "run", "manekin biegnie")
	t.mannequin_play("attack")
	ok(m.state == "attack", "manekin tnie")
	t.mannequin_play("down")
	await until(func() -> bool: return m.state == "down")
	ok(m.state == "down", "manekin pada nawet w trakcie ciosu")
	# Tools in the hand of the model, in the grip of the sword; the shield stays on the arm.
	var sword: Node3D = m._blades[0]
	var shield: Node3D = m._offhand[0]
	t.mannequin_hold("axe")
	await frames(2)
	ok(m.held == "axe" and m._grip.visible and m._grip.get_child_count() > 0, "manekin trzyma siekiere")
	if _out != "":
		t.mannequin_play("idle")
		await until(func() -> bool: return m.state == "idle")
		await secs(0.6)
		t.turn_mannequin(-60.0)
		await shot("mannequin_axe")
		t.turn_mannequin(60.0)
	ok(not sword.is_visible_in_tree() and shield.is_visible_in_tree(), "z narzedziem miecz znika, tarcza zostaje na ramieniu")
	var hand: Node3D = m._grip.get_parent()
	ok(m._grip.global_position.distance_to(hand.global_position) < 0.15, "narzedzie lezy w dloni (%.2f m od kosci)" % m._grip.global_position.distance_to(hand.global_position))
	m.set_armed(false)
	ok(m._grip.is_visible_in_tree() and not shield.is_visible_in_tree(), "narzedzie dziala tez bez broni")
	m.set_armed(true)
	t.mannequin_hold("weapon")
	ok(sword.is_visible_in_tree() and not m._grip.visible, "z powrotem miecz w dloni")
	t.clear_mannequin()
	t.set_class("archer")
	t.spawn_mannequin()
	ok(t.mannequin.model == null and t.mannequin._gear.size() == 1, "lucznik bez modelu ma bryly z lukiem")
	t.mannequin_hold("pick")
	ok(not t.mannequin._gear[0].visible and t.mannequin._grip.visible, "lucznik z bryl odklada luk i bierze kilof")
	t.clear_mannequin()
	t.set_mastery(1)
	await frames(3)
	ok(p.abil.size() == 1 and g.hud._abil.size() == 1, "maestria 1")
	t.set_mastery(4)
	ok(p.abil.size() == 3, "maestria 4")
	t.set_mastery(6)
	for i in 2:
		t.set_path(i)
		ok(p.perks == Mastery.path_nodes("archer", i), "podklasa: " + Mastery.PATHS.archer[i].name)
	t.swap_path()
	ok(p.perks == Mastery.path_nodes("archer", 0), "poligon zmienia podklase tak jak ekran startu")
	t.swap_path()
	t.toggle_perk("weakspot")
	ok(p.perk("weakspot") and p.perk("hail"), "poligon miesza wezly")
	t._apply_perks([])
	ok(p.perks.is_empty() and p.abil.size() == 1, "i je cofa")
	ok(p.act.arrows() == 999, "nieskonczone strzaly")
	t.set_flag("ammo", false)
	ok(p.act.arrows() == 0, "strzaly mozna policzyc")
	t.give("arrow")
	ok(p.act.arrows() == 50, "poligon daje strzaly")
	t.set_flag("ammo", true)
	var shown := t._tabs.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	for id: String in Items.DB:
		ok(Items.DB[id].name in shown, "na liscie: " + id)
	p.global_position = Vector3(0, 0.1, 30)
	for id: String in Parts.DB:
		if id == "heart":
			continue
		ok(Parts.DB[id].name in shown, "na liscie: " + id)
		t.clear_structures()
		t.drop_piece(id)
		ok(g.structures.all.size() == 2, "  da sie postawic")
	t.clear_structures()
	t.drop_piece("ballista")
	var b: Structure = g.structures.all.values().back()
	t.set_flag("cds", true)
	p.global_position = b.position + Vector3(0, 0.1, 2)
	b.interact(p)
	await frames(3)
	ok(b.wait() == 0, "balista bez przeladowania")
	t.set_flag("cds", false)
	t.clear_structures()
	t.clear_inventory()
	t.set_class("warrior")
	await frames(6)

	t.go_night(7, "blood", true)
	ok(g.phase == Game.Phase.NIGHT and g.night == 7 and g.event == "blood" and g.raid.left() > 20, "noc 7 z najazdem")
	t.go_night(3, "", false)
	await secs(0.3)
	ok(g.phase == Game.Phase.NIGHT and g.night == 3 and g.raid.left() == 0, "pusta noc 3 trwa")
	t.go_day()
	ok(g.phase == Game.Phase.DAY, "powrot do dnia")

	var ghoul_hp: int = Bestiary.DB.ghoul.hp
	Bestiary.DB.ghoul.hp = 999
	ok("hp: %d -> 999" % ghoul_hp in t.changes(), "lista zmian balansu")
	t.run("p.inv.give(\"iron\", 5)")
	ok(p.inv.box.count("iron") == 5, "konsola")
	ok(t.run("foo(").begins_with("Błąd") and t.run("nope()").begins_with("Błąd"), "konsola zglasza bledy")

	await hotkey(KEY_F9)
	ok(get_tree().paused, "F9 zamraza gre")
	await hotkey(KEY_F10)
	ok(get_tree().paused, "F10 robi krok")
	await hotkey(KEY_F9)
	ok(not get_tree().paused, "F9 wznawia gre")
	Engine.time_scale = 2.0

	t.set_flag("god", false)
	p.perks = []  # Nothing may cheat this death.
	p.hurt(9999.0, Vector3.ZERO)
	await frames(3)
	ok(g.phase == Game.Phase.OVER and Settings.profile_mode == "all" and Settings.profile.runs.is_empty(), "przegrana nic nie zapisuje")
	Net.return_to_lobby()
	await frames(15)
	ok(Game.inst != null and Game.inst.tools != null and Game.inst.phase == Game.Phase.DAY, "nowe podejscie wraca na poligon")
	ok(Bestiary.DB.ghoul.hp == ghoul_hp and Engine.time_scale == 1.0, "balans i tempo przywrocone")
	Net.leave_to_menu()
	await frames(5)
	ok(Settings.profile_mode == "mine" and Settings.profile == saved, "prawdziwy profil nietkniety")
	await _natural(saved)
	ok(Devtools.inst == null and not Net.sandbox, "poza poligonem narzedzia sa wylaczone")
	var normal := await start("warrior", Classes.default_abilities("warrior", Mastery.path_nodes("warrior", 0)))
	ok(normal.tools == null and not Devtools.on("god"), "zwykla gra bez narzedzi")
	print("RESULT %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


## The test profile: normal rules, saved apart from the real one.
func _natural(saved: Dictionary) -> void:
	Net.sandbox_profile = "test"
	Net.start_sandbox(7)
	await frames(15)
	var g := Game.inst
	var t := g.tools
	var p := g.me()
	t.reset_profile()
	ok(p.tree.is_empty() and p.abil.size() == 1 and p.inv.weapon == "" and not p.inv.has_tool("axe"), "profil testowy zaczyna od zera")
	ok(not Devtools.on("god") and not Devtools.on("clock") and p.act.arrows() == 0, "i bez ulatwien")
	g.gain_mastery(Progress.MASTERY[1])
	await frames(2)
	ok(Settings.mastery_points(p.cls) == 1 and Settings.mastery_level(p.cls) == 2, "maestria rosnie w grze")
	ok(Settings.buy_perk(p.cls, Mastery.path_nodes(p.cls, 1)[0]), "punkt maestrii na poligonie")
	p.learn(Settings.perks(p.cls))
	ok(p.abil.size() == 2, "daje umiejetnosc")
	t.add_ash(50)
	await hotkey(KEY_F1)
	t._tabs.current_tab = 1
	await frames(3)
	await shot("natural_progress")
	t.open_tree()
	await frames(3)
	await shot("natural_tree")
	await press(find_button("Odblokuj za 20"))
	ok("slit" in Settings.profile.tree and int(Settings.profile.currency) == 30, "zakup w drzewku na poligonie")
	await hotkey(KEY_ESCAPE)
	ok(t.open and t._tree_screen == null and Parts.known("slit", p), "Esc zamyka drzewko, zakup dziala od razu")
	await hotkey(KEY_ESCAPE)
	ok(not t.open, "drugi Esc zamyka panel")
	for s: String in Devtools.STAGES:
		t.go_stage(s)
		ok(Settings.mastery_level("mage") == Devtools.STAGES[s][0] and p.tree == Settings.profile.tree, "etap: " + s)
	ok(p.knows("portal"), "ostatni etap ma cale drzewko")
	t.go_stage("Po kilku podejściach")
	t.set_class("mage")
	await frames(6)
	ok(p.abil.size() == 2 and g.hud._mastery.visible, "zmiana klasy trzyma sie maestrii")
	g.gain_mastery(10000)
	ok(Settings.mastery_level("mage") == 6 and Settings.mastery_level("warrior") == 2, "maestria liczy sie grany klasie")
	t.go_night(3, "", false)
	var ash := int(Settings.profile.currency)
	t.set_profile("all")
	await frames(15)
	ok(Settings.profile_mode == "all" and Game.inst.me().knows("portal") and Game.inst.me().abil.size() == 3, "przelaczenie na wszystko")
	Net.leave_to_menu()
	await frames(5)
	ok(Settings.profile_mode == "mine" and Settings.profile == saved, "prawdziwy profil dalej nietkniety")
	ok(FileAccess.file_exists(Settings.TEST_PATH), "profil testowy ma swoj plik")
	var disk := Settings._load_profile(Settings.TEST_PATH)
	ok(int(disk.currency) == ash + Tuning.currency_for(2) and disk.tree.size() == 3, "wyjscie wyplaca popiol profilowi testowemu")
	# The same switch in the main menu.
	await press(find_button("Profil: Mój"))
	ok(Settings.profile_mode == "test" and Settings._badge.visible and find_button("Profil: Testowy") != null, "profil testowy z menu")
	await shot("menu_profile")
	var normal := await start("mage", [], false)
	ok(normal.tools == null and normal.me().tree.size() == 3 and normal.me().abil.size() == 2, "zwykla gra na profilu testowym")
	Net.leave_to_menu()
	await frames(5)
	await press(find_button("Profil: Testowy"))
	ok(Settings.profile_mode == "all", "wszystko z menu")
	normal = await start("archer", [], false)
	ok(normal.me().tree.size() == Progress.TREE.size() and normal.me().abil.size() == 3, "zwykla gra ze wszystkim")
	Net.leave_to_menu()
	await frames(5)
	await press(find_button("Profil: Wszystko"))
	ok(Settings.profile_mode == "mine" and Settings.profile == saved and not Settings._badge.visible, "powrot do mojego profilu")
	Net.sandbox_profile = "all"
