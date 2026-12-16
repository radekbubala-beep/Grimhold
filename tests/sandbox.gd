extends "res://tests/smoke.gd"
## Test range and developer tools. Run:
##   godot --headless --path . --fixed-fps 60 res://tests/sandbox.tscn
## With a window and "-- <folder>" it also saves screenshots of every panel tab.

var _out := ""


const PROP_LIMIT := 12  ## 1 cm cells of a held prop inside its own body in the worst move (the handle by its own wrist).
## 1 cm cells of an arm (below the shoulder cap) inside its own tunic in the worst moment of any move; standing, the
## hanging arms touch the sides for up to ~25. The archer's start pose had ~270, its nocking ~200, the mage's ~45.
const ARM_LIMIT := 40
const SKIRT_LIMIT := 200  ## Trouser points through the tabard in the worst frame of any move: 114 now (attack lunge).
const STRETCH_LIMIT := 0.09  ## Share of hip edges (20-45 % of the height) torn or squashed in the worst pose.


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
	ok(g.structures.all.size() == 1, "poligon wymaga podparcia")
	g.structures.req_place.rpc_id(1, "floor", Vector3(8, 0, 5), 0.0)
	await frames(3)
	ok(g.structures.all.size() == 2, "darmowe budowanie na ziemi")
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
		ok(p.cls == cls and p.hp == Classes.DB[cls].hp and g.hud.is_inside_tree() and p.inv.main().begins_with(Items.weapon_line(cls)), "zmiana klasy: " + cls)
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
	# The shield came last: it pushed the greatsword out of the hands.
	ok(p.inv.off() == "shield_4" and p.inv.main() == "" and p.inv.set_tier() == 4, "rozdawanie przedmiotow: zbroja 4 i tarcza (zdjela wielki miecz)")
	t.clear_inventory()
	await _hands(g, t, p)
	t.wear_set(4)

	# Health bar and armour in the HUD.
	var hud := g.hud
	await frames(2)
	ok(hud._armor_badge.rarity == 4 and p.armor_r == 4, "pancerz 4: ikona przy pasku i stan u wszystkich")
	ok(ArmorBadge.icon_of(4) == "armor_4" and Items.DB.chest_4.icon == "armor_4", "kazdy napiersnik ma wlasna ikone")
	ok(hud._armor_name.text == "pancerz −47% (komplet)", "przy pasku pancerz razem z kompletem: " + hud._armor_name.text)
	t.wear_set(-1)
	await frames(2)
	ok(hud._armor_badge.rarity == 0 and p.armor_r == 0 and hud._armor_name.text == "bez pancerza", "bez pancerza: ikona zwyklego stroju")
	t.wear_set(2)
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
		t.wear_set(4)
		await secs(0.3)
		await shot("nameplate")
	t.wear_set(-1)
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
	await frames(2)
	ok(m != null and m.model != null and m.in_hands() == ["sword", "shield"], "manekin wojownika: model z mieczem i tarcza w dloniach (%s)" % [m.in_hands() if m else []])
	ok(m.model.find_children("*", "BoneAttachment3D", true, false).size() == 2, "model nie ma wlasnej broni, tylko dwa uchwyty dloni")
	for tool: String in ToolProps.TOOLS:
		var holder := Node3D.new()
		ToolProps.build(holder, tool)
		ok(holder.get_child_count() > 0, "przedmiot %s ma wyglad w dloni (%s)" % [tool, "model" if ToolProps.has_model(tool) else "bryly"])
		holder.free()
	for cls: String in ClassBody.MODELS:
		ok(ClassBody.SOURCES.has(cls) and FileAccess.file_exists(ClassBody.SOURCES[cls]), "model klasy %s ma skrypt, ktory go buduje od nowa" % cls)
	var slots := []
	for mi: MeshInstance3D in Skins.parts(m.model):
		slots.append(Skins.slot_of(mi))
	ok(["body", "helmet", "torso", "hand_L", "hand_R", "forearm_L", "forearm_R"].all(func(x: String) -> bool: return x in slots), "model jest podzielony na czesci pod skorki (%d)" % slots.size())
	var sym := t.body_symmetry(m)
	ok(sym > 0.97, "wojownik jest symetryczny lewo-prawo, bez rak (%d%% punktow ma odbicie)" % roundi(sym * 100.0))
	var stretch := 0.0
	var stretch_at := ""
	for c: Array in [["idle", 0.3], ["walk", 0.25], ["attack", 0.5], ["block", 0.5]]:
		var st := t.hip_stretch(m, c[0], c[1])
		if st > stretch:
			stretch = st
			stretch_at = c[0]
	print("    rozciaganie przy biodrach: %.2f%% (%s)" % [stretch * 100.0, stretch_at])
	ok(stretch >= 0.0 and stretch < STRETCH_LIMIT, "szata przy biodrach nie rwie sie w ruchu (%.1f%% krawedzi, %s)" % [stretch * 100.0, stretch_at])
	# Trousers under the tabard (one round skirt): none through it standing or walking, little in the block (the first
	# smooth model, with two flat panels: 161 / 33 / 95).
	var calm := 0
	var guard := 0
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		calm = maxi(calm, ModelChecks.skirt_clip(m, "idle", frac) + ModelChecks.skirt_clip(m, "walk", frac))
		guard = maxi(guard, ModelChecks.skirt_clip(m, "block", frac))
	var worst: Array = ModelChecks.worst_skirt_clip(m)
	print("    spodnie przez szate: stanie i chod %d, blok %d, najgorzej %d (%s)" % [calm, guard, worst[0], worst[1]])
	ok(calm == 0, "spodnie nie przechodza przez szate, gdy wojownik stoi i idzie (%d punktow)" % calm)
	ok(guard < 25, "  ani w bloku (%d punktow)" % guard)
	ok(worst[0] < SKIRT_LIMIT, "  w biegu, ciosie i gotowosci najwyzej %d punktow (%d, %s)" % [SKIRT_LIMIT, worst[0], worst[1]])
	# Nothing hangs from the belt into the skirt (a pouch there stuck out through the back of the tabard).
	var belt_low := 9.0
	for mi: MeshInstance3D in Skins.parts(m.model):
		if Skins.slot_of(mi) == "belt":
			belt_low = mi.get_aabb().position.y
	ok(belt_low > 0.98, "nic nie wisi z pasa pod szata (dol pasa na %.2f m)" % belt_low)
	# Pauldrons on the shoulders in every move (they used to slide off to the side as two balls), plates round the arm.
	# The centre of the plates is 6 cm below the shoulder joint standing (the plates reach down the arm).
	var paul := Vector2(0, 9)
	var paul_at := ""
	for c: String in ["idle", "ready", "walk", "run", "attack", "block"]:
		for frac: float in [0.0, 0.5]:
			var f := ModelChecks.pauldron_fit(m, c, frac)
			if f.x > paul.x:
				paul_at = "%s %d%%" % [c, roundi(frac * 100.0)]
			paul = Vector2(maxf(paul.x, f.x), minf(paul.y, f.y))
	print("    naramienniki: najdalej %.1f cm od barku (%s), najnizej %.1f cm nad nim" % [paul.x * 100.0, paul_at, paul.y * 100.0])
	ok(paul.x < 0.08 and paul.y > -0.08, "naramienniki siedza na barkach w kazdym ruchu (%.1f cm w bok, %.1f cm w pionie)" % [paul.x * 100.0, paul.y * 100.0])
	var wrap := 12
	for c: String in ["idle", "ready", "attack"]:
		wrap = mini(wrap, ModelChecks.pauldron_wrap(m, c, 0.5))
	ok(wrap == 12, "  i obejmuja cale ramie dookola (%d z 12 wycinkow po 30 stopni)" % wrap)
	# Whatever the animation does, a weapon does not go into its own body: the wrist turns and the arm moves it out.
	_props_inside(m, "wojownik")
	_arms_inside(m, "wojownik")
	# Standing at ease in the game, the fighting stance only on the start screen.
	var skel: Skeleton3D = m.hands.get_skeleton()
	ok(m.anim.has_animation("idle") and m.anim.has_animation("ready") and m.stance == "idle", "w grze wojownik stoi spokojnie (idle), gotowosc do walki to osobna animacja")
	var hand_y := {}
	var feet := {}
	for c: String in ["idle", "ready"]:
		m.anim.play(c)
		m.anim.seek(m.anim.current_animation_length * 0.3, true)
		m.anim.pause()
		hand_y[c] = skel.get_bone_global_pose(skel.find_bone("R_Hand")).origin.y
		feet[c] = absf(skel.get_bone_global_pose(skel.find_bone("L_Foot")).origin.x - skel.get_bone_global_pose(skel.find_bone("R_Foot")).origin.x)
	ok(hand_y.idle < 1.05 and hand_y.ready > hand_y.idle + 0.1, "  rece opuszczone wzdluz ciala (dlon na %.2f m, w gotowosci %.2f m)" % [hand_y.idle, hand_y.ready])
	ok(feet.idle < 0.4 and feet.idle < feet.ready, "  stopy pod biodrami (%.2f m, w gotowosci %.2f m)" % [feet.idle, feet.ready])
	# Skins: a skin recolours its roles and may hide a slot; the first-person hands follow it.
	var tunic := Skins.shown_color(m.model, "cloth")
	t.set_skin("watch")
	ok(not Skins.shown_color(m.model, "cloth").is_equal_approx(tunic), "skorka zmienia kolor szaty")
	t.set_skin("bare")
	var helmet: MeshInstance3D = Skins.parts(m.model).filter(func(mi: MeshInstance3D) -> bool: return Skins.slot_of(mi) == "helmet")[0]
	ok(not helmet.visible, "skorka bez helmu chowa helm")
	t.set_skin("default")
	ok(helmet.visible and Skins.shown_color(m.model, "cloth").is_equal_approx(tunic), "domyslna skorka wraca")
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
	t.mannequin_play("idle")
	# Hands: each prop sits in a hand and the fingers close round its handle.
	await secs(0.5)
	var hr: Dictionary = t.hand_report(m, "R")
	ok(hr.prop == "sword" and hr.curl > 35.0 and hr.gap < 0.12, "palce prawej dloni zaciskaja sie na rekojesci (%d°, %.1f cm)" % [roundi(hr.curl), hr.gap * 100.0])
	t.mannequin_hold("axe")
	await secs(0.5)
	hr = t.hand_report(m, "R")
	ok(m.held == "axe" and m.in_hands() == ["axe", "shield"] and m._grip.get_child_count() > 0, "manekin trzyma siekiere, tarcza zostaje w lewej")
	ok(hr.curl > 35.0 and hr.gap < 0.12, "dlon obejmuje trzonek siekiery (%d°, %.1f cm od kosci)" % [roundi(hr.curl), hr.gap * 100.0])
	if _out != "":
		t.turn_mannequin(-60.0)
		await shot("mannequin_axe")
		t.turn_mannequin(60.0)
	m.set_armed(false)
	await secs(0.5)
	ok(m.in_hands() == ["axe", ""], "narzedzie dziala tez bez broni")
	var hl: Dictionary = t.hand_report(m, "L")
	ok(hl.curl < 30.0, "pusta lewa dlon jest rozluzniona (%d°)" % roundi(hl.curl))
	m.set_armed(true)
	t.mannequin_hold("weapon")
	ok(m.in_hands() == ["sword", "shield"], "z powrotem miecz w dloni")
	# Weapons in both hands: a battle axe in each, a greatsword without the shield.
	t.mannequin_hands("waraxe", "waraxe")
	await secs(0.5)
	ok(m.in_hands() == ["waraxe", "waraxe"], "manekin z dwoma toporami")
	hl = t.hand_report(m, "L")
	ok(hl.curl > 35.0 and m._left_grip.global_position.distance_to(m._grip.global_position) > 0.25, "lewy topor w zacisnietej lewej dloni (%d°)" % roundi(hl.curl))
	if _out != "":
		t.turn_mannequin(-60.0)
		await shot("mannequin_axes")
		t.turn_mannequin(60.0)
	t.mannequin_hands("greatsword", "")
	await frames(2)
	ok(m.in_hands() == ["greatsword", ""], "manekin z wielkim mieczem")
	if _out != "":
		t.turn_mannequin(-60.0)
		await shot("mannequin_greatsword")
		t.turn_mannequin(60.0)
	t.mannequin_hands("sword", "shield")
	ok(m.in_hands() == ["sword", "shield"], "miecz i tarcza z powrotem")
	if _out != "":
		await secs(0.5)
		t.turn_mannequin(-60.0)
		await shot("mannequin_sword")
		t.turn_mannequin(60.0)
	t.clear_mannequin()
	# Your own hands in first person come from the same model.
	var view: ViewModel = p.view
	ok(view.hands.size() == 2, "wojownik widzi w pierwszej osobie dlonie z modelu")
	var fp: FPHand = view.hands.R
	var fp_slots := Skins.parts(fp.model).filter(func(mi: MeshInstance3D) -> bool: return mi.visible).map(func(mi: MeshInstance3D) -> String: return Skins.slot_of(mi))
	ok(fp_slots == ["arm_R", "forearm_R", "hand_R"], "  z calego modelu widac ramie, przedramie i dlon (%s)" % [fp_slots])
	ok(fp.radius > 0.0 and fp.model.find_child("grip_R", true, false).global_position.distance_to(view._rp.global_position) / view.scale.x < 0.04, "  dlon trzyma bron w uchwycie")
	# The view model is drawn at a tenth of its size right before the eye (the same picture), so a weapon in your hands
	# never goes into someone in front of you or into a wall; its own lamp lights it like the world.
	ok(is_equal_approx(view.scale.x, ViewModel.SHRINK) and p.cam.near <= 0.005, "  widok z pierwszej osoby zmniejszony do %.0f%% tuz przed okiem (bron nie wchodzi w innych ani w sciany)" % [view.scale.x * 100.0])
	ok(p.cam.cull_mask & ViewModel.LAYER != 0 and fp.model.find_children("*", "MeshInstance3D", true, false).all(func(mi: MeshInstance3D) -> bool: return mi.layers == ViewModel.LAYER),
		"  dlonie na wlasnej warstwie z wlasna lampa")
	# The arm comes from the body: it reaches for a shoulder fixed below and behind the eye, so the top of the arm is off
	# the screen and the arm enters the picture from the bottom edge instead of floating in the air.
	await frames(2)
	ok(_fp_shoulders_off(p), "  bark poza ekranem, reka wchodzi w kadr od dolu (z ciala, nie z powietrza)")
	ok(view._rp.get_child_count() > 0 and fp.is_visible_in_tree(), "  bron w dloni widoczna")
	# In a swing or a punch too: the top of the arm follows a hand that goes further than the arm reaches, but stays off
	# the screen (it used to stop short of the shoulder and show in the air in the middle of the screen).
	for tool: String in ["weapon", "fists", "axe"]:
		view.show_tool(tool)
		await frames(2)
		view.swing()
		var all_off := true
		for i in 30:
			await frames(1)
			all_off = all_off and _fp_shoulders_off(p)
		ok(all_off, "  w zamachu (%s) reka nie odrywa sie od ciala, bark caly czas poza ekranem" % tool)
	view.show_tool("weapon")
	t.slow_swing()
	ok(Engine.time_scale < 1.0 and view._swing < 1.0, "  poligon: zamach w zwolnionym tempie")
	await get_tree().create_timer(0.5, true, false, true).timeout
	ok(is_equal_approx(Engine.time_scale, 1.0), "  i czas wraca do normy")
	await frames(2)
	if _out != "":
		await shot("fp_hands")
	# The archer and the mage: models in the warrior's style, each holding its own weapon its own way (the bow in the
	# left hand, the staff in the right), upright beside the body while standing.
	for c: Array in [["archer", ["", "bow"], "L", "hood"], ["mage", ["staff", ""], "R", "hat"]]:
		var cls: String = c[0]
		t.set_class(cls)
		await frames(3)
		t.spawn_mannequin()
		var cm: ClassBody = t.mannequin
		await secs(0.6)
		ok(cm.model != null and cm.in_hands() == c[1], "%s: model z bronia w dloni (%s)" % [cls, cm.in_hands()])
		var cslots := Skins.parts(cm.model).map(func(mi: MeshInstance3D) -> String: return Skins.slot_of(mi))
		ok([c[3], "torso", "shoulders", "belt", "boots", "hand_L", "hand_R", "forearm_L", "forearm_R"].all(func(x: String) -> bool: return x in cslots),
			"  podzielony na czesci pod skorki (%d)" % cslots.size())
		var csym := t.body_symmetry(cm)
		ok(csym > 0.97, "  symetryczny lewo-prawo bez rak (%d%%)" % roundi(csym * 100.0))
		ok(["idle", "ready", "walk", "run", "attack", "block", "down", "show"].all(func(a: String) -> bool: return cm.anim.has_animation(a)),
			"  ma wszystkie animacje")
		var weapon: String = c[1][0] + c[1][1]
		var rep: Dictionary = t.hand_report(cm, c[2])
		ok(rep.prop == weapon and rep.curl > 35.0 and rep.gap < 0.12, "  palce zaciskaja sie na %s (%d°, %.1f cm)" % [weapon, roundi(rep.curl), rep.gap * 100.0])
		var cg: Node3D = cm._grip if c[2] == "R" else cm._left_grip
		var upright := cg.global_basis.y.normalized().dot(Vector3.UP)
		# Nearly: a bow along the forearm is turned off it at the wrist (PropGuard).
		ok(upright > 0.8, "  stojac trzyma bron prawie pionowo (%.2f)" % upright)
		_props_inside(cm, cls)
		_arms_inside(cm, cls)
		# A closed top: the archer's hood had a hole on top and a slit over the forehead, the hair only a band round a bald
		# crown (it showed with the hood off).
		var gap := ModelChecks.top_gap(cm, c[3])
		ok(gap < 0.006, "  %s zamkniety na czubku (dziura %.1f cm)" % [c[3], gap * 100.0])
		if cls == "archer":
			var hair := ModelChecks.top_of(cm, "body", "hair")
			var scalp := ModelChecks.top_of(cm, "body", "skin")
			ok(hair > scalp + 0.002, "  wlosy na czubku glowy, bez lysiny (wlosy do %.3f m, glowa do %.3f m)" % [hair, scalp])
			# Rays from inside the head: out through the face opening at eye level, but nowhere through the hood over the
			# forehead (it had a slit up the front there that the top test did not see).
			var rays: Array = ModelChecks.rays_through(cm, "hood", [0, 35, 50, 65, 90])
			ok(rays[0] == 3 and rays.slice(1).all(func(n: int) -> bool: return n == 0),
				"  kaptur zszyty nad czolem, nic nie przeswituje (promienie przez kaptur: %s)" % [rays.slice(1)])
		if _out != "":
			t.turn_mannequin(-40.0)
			await shot("mannequin_" + cls)
			t.turn_mannequin(40.0)
		t.mannequin_hold("pick")
		ok(cm.in_hands() == ["pick", ""], "  odklada bron i bierze kilof")
		t.mannequin_hold("weapon")
		ok(cm.in_hands() == c[1], "  i wraca do broni")
		t.set_skin("bare")
		var cover: MeshInstance3D = Skins.parts(cm.model).filter(func(mi: MeshInstance3D) -> bool: return Skins.slot_of(mi) == c[3])[0]
		ok(not cover.visible, "  skorka chowa %s" % c[3])
		t.set_skin("default")
		ok(cover.visible, "  domyslna skorka wraca")
		var cview: ViewModel = p.view
		var cholder: Node3D = cview._rp
		ok(cview.hands.size() == 2 and cholder.get_child_count() > 0 and cview.hands.R.is_visible_in_tree(),
			"  w pierwszej osobie dlon z modelu trzyma %s" % weapon)
		if _out != "":
			await shot("fp_" + cls)
		ok(_fp_shoulders_off(p), "  reka wchodzi w kadr od dolu ekranu")
		if cls == "archer":
			ok(cview._arrow != null and not cview._arrow.visible and not cview.hands.L.visible and cview._arrow.get_parent().get_parent() == cview._rp, "  w spoczynku tylko prawa dlon trzyma luk")
		t.clear_mannequin()
	t.set_class("archer")
	t.spawn_lineup()
	await frames(2)
	ok(get_tree().get_nodes_in_group("lineup").size() == Classes.ORDER.size(), "poligon stawia wszystkie klasy obok siebie")
	if _out != "":
		await shot("lineup")
	t.clear_mannequin()
	ok(get_tree().get_nodes_in_group("lineup").is_empty(), "  i je sprzata")
	t.set_mastery(1)
	await frames(3)
	ok(p.abil.is_empty() and g.hud._abil.is_empty(), "maestria 1: bez umiejetnosci")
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
	ok(p.perks.is_empty() and p.abil.is_empty(), "i je cofa")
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

	await _resource_layout(g, t, p)
	await _weak_points(g, t, p)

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


## Resources lie where they make sense: woods with a clearing round the start, branches under the trees,
## scree under the rocks, iron in the far outcrops, crystal by distant clearings, bushes on the edges of the woods.
func _resource_layout(g: Game, t: Devtools, p: Player) -> void:
	var w := g.world
	var by := {}
	for n in w.nodes:
		if not by.has(n.kind):
			by[n.kind] = []
		by[n.kind].append(Vector2(n.position.x, n.position.z))
	var counts_ok := true
	for d: Dictionary in [World.COUNTS, World.LITTER]:
		for kind: String in d:
			counts_ok = counts_ok and by.get(kind, []).size() == d[kind]
	ok(counts_ok, "wszystkie surowce na mapie: %s" % [by.keys().map(func(k: String) -> String: return "%s %d" % [k, by[k].size()])])
	var share := func(kind: String, good: Callable) -> float:
		return by[kind].filter(good).size() / float(by[kind].size())
	var near_any := func(q: Vector2, list: Array, r: float) -> bool:
		return list.any(func(a: Vector2) -> bool: return a.distance_to(q) <= r + 0.01)
	var clear := w.nodes.all(func(n: ResNode) -> bool: return not n.is_big() or n.position.length() >= World.START_CLEAR)
	ok(clear and w.groves.size() == World.GROVES, "polana przy starcie, %d lasow" % w.groves.size())
	var in_wood: float = share.call("tree", func(q: Vector2) -> bool:
		return w.groves.any(func(gr: Vector3) -> bool: return Vector2(gr.x, gr.y).distance_to(q) <= gr.z + 0.01))
	ok(in_wood >= 0.8, "drzewa rosna w lasach (%d%%)" % roundi(in_wood * 100))
	var under: float = share.call("branch", func(q: Vector2) -> bool: return near_any.call(q, by.tree, World.UNDER_TREE.y))
	ok(under >= 0.95, "galazki leza pod drzewami (%d%%)" % roundi(under * 100))
	var scree: float = share.call("pebble", func(q: Vector2) -> bool:
		return near_any.call(q, by.rock, World.SCREE.y) or near_any.call(q, w.resource_sites, 6.5))
	ok(scree >= 0.95, "kamyki pod skalami i na polanach (%d%%)" % roundi(scree * 100))
	var veins: float = share.call("iron", func(q: Vector2) -> bool: return q.length() >= World.IRON_MIN and near_any.call(q, w.outcrops, 5.5))
	ok(veins >= 0.9, "zelazo w dalekich skalkach (%d%%)" % roundi(veins * 100))
	ok(by.crystal.all(func(q: Vector2) -> bool: return q.length() >= World.CRYSTAL_MIN), "krysztaly daleko od startu")
	var edge: float = share.call("bush", func(q: Vector2) -> bool:
		return w.groves.any(func(gr: Vector3) -> bool:
			var d := Vector2(gr.x, gr.y).distance_to(q)
			return d >= gr.z * 0.85 and d <= gr.z * 1.4))
	ok(edge >= 0.7, "krzewy na skraju lasu (%d%%)" % roundi(edge * 100))
	for kind: String in ["tree", "rock", "iron", "crystal"]:
		p.global_position = Vector3(0, 0.1, 0)
		var n := t.go_to_resource(kind)
		await frames(2)
		ok(n != null and n.kind == kind and p.global_position.distance_to(n.global_position) < 4.5, "poligon: idz do " + kind)
		ok(n == null or n.prompt(p) == "", "bez napisu przy %s z narzedziem: %s" % [kind, n.prompt(p) if n else ""])
		if _out != "" and kind == "tree":
			await secs(0.4)
			await shot("grove")
	p.global_position = Vector3(0, 0.1, 3)


## The resource matching `want` whose nearest big neighbour is farthest away.
func _loneliest(g: Game, want: Callable) -> ResNode:
	var best: ResNode = null
	var room := -1.0
	for n: ResNode in g.world.nodes.filter(want):
		var gap := INF
		for o in g.world.nodes:
			if o != n and o.is_big():
				gap = minf(gap, o.position.distance_to(n.position))
		if gap > room:
			room = gap
			best = n
	return best


## Trees and rocks: slow to fell, a big pile at the end, a weak point that moves after each strike on it.
func _weak_points(g: Game, t: Devtools, p: Player) -> void:
	t.give_materials(30)
	p.inv.give("axe", 1, false)
	p.inv.give("pick", 1, false)
	var tree: ResNode = null
	for n in g.world.nodes:
		if n.kind == "tree" and n.alive:
			tree = n
			break
	p.global_position = tree.global_position + Vector3(1.6, 0.1, 0)
	await frames(2)
	ok(tree.hits() >= 15 and ResNode.KINDS.tree.n >= 15 and not tree.weak.is_finite(), "drzewo twarde, duzy lup, slaby punkt dopiero po ciosie")
	g.world.req_hit_at.rpc_id(1, tree.rid, "axe", Vector3.INF)
	await frames(2)
	ok(tree.hp == tree.hits() - 1 and tree.weak.is_finite() and tree._mark.visible, "pierwszy cios odslania znak X")
	var side := tree.to_local(p.global_position)
	ok(absf(angle_difference(tree.weak.x, atan2(side.z, side.x))) < 1.3, "znak po stronie gracza")
	var spot := tree.to_global(tree.weak_spot(tree.weak))
	var old := tree.weak
	g.world.req_hit_at.rpc_id(1, tree.rid, "axe", spot)
	await frames(2)
	ok(tree.hp == tree.hits() - 1 - ResNode.weak_dmg and tree.weak != old, "cios w znak x3 i znak sie przesuwa")
	var miss := tree.to_global(tree.weak_spot(Vector2(tree.weak.x + PI, tree.weak.y)))
	old = tree.weak
	g.world.req_hit_at.rpc_id(1, tree.rid, "axe", miss)
	await frames(2)
	ok(tree.hp == tree.hits() - 2 - ResNode.weak_dmg and tree.weak == old, "pudlo w znak: zwykly cios, znak zostaje")
	var wood := p.inv.box.count("wood")
	var blows := 3
	while tree.alive and blows < 40:
		g.world.req_hit_at.rpc_id(1, tree.rid, "axe", tree.to_global(tree.weak_spot(tree.weak)))
		blows += 1
		await frames(1)
	ok(not tree.alive and p.inv.box.count("wood") == wood + ResNode.KINDS.tree.n, "drzewo scinane w znaki: %d ciosow zamiast %d" % [blows, tree.hits()])
	ok(not tree._mark.visible, "sciete drzewo bez znaku")
	# Rocks stand in outcrops: take the loneliest one, so the aim ray below cannot clip a neighbour.
	var rock := _loneliest(g, func(n: ResNode) -> bool: return n.kind == "rock" and n.alive)
	p.global_position = rock.global_position + Vector3(0, 0.1, 2.0)
	await frames(2)
	g.world.req_hit.rpc_id(1, rock.rid, "pick")
	await frames(2)
	var hp := rock.hp
	g.world.req_hit_at.rpc_id(1, rock.rid, "pick", rock.to_global(rock.weak_spot(rock.weak)))
	await frames(2)
	ok(rock.weak.is_finite() and rock.hp == hp - ResNode.weak_dmg, "skala ma swiecaca zyle")
	t.show_weak_points()
	ok(g.world.nodes.filter(func(n: ResNode) -> bool: return n.alive and n.is_big() and n.weak.is_finite()).size() >= 2, "poligon: pokaz slabe punkty")
	ResNode.weak_dmg = 1
	hp = rock.hp
	g.world.req_hit_at.rpc_id(1, rock.rid, "pick", rock.to_global(rock.weak_spot(rock.weak)))
	await frames(2)
	ok(rock.hp == hp - 1, "poligon: mnoznik slabego punktu")
	ResNode.weak_dmg = 3
	# Aimed at the glowing mark, the real aim ray (it hits the collision shape) counts as a weak-point blow.
	for n: ResNode in [rock, _loneliest(g, func(x: ResNode) -> bool: return x.kind == "tree" and x.weak.is_finite())]:
		var face := n.to_global(n.weak_spot(n.weak))
		var out := ((face - n.global_position) * Vector3(1, 0, 1)).normalized()
		p.global_position = Vector3(face.x, 0.1, face.z) + out * 1.8
		var d := face - p.eye()
		p.yaw = atan2(-d.x, -d.z)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await secs(0.3)
		var hit := p.aim_ray(Tuning.REACH, Tuning.L_RES)
		ok(hit and hit.collider == n and n.on_weak(hit.position), "celownik na znaku trafia slaby punkt: " + n.kind)
		if _out != "":
			await secs(0.3)
			await shot("weak_" + n.kind)
	t.regrow_all()
	await frames(2)
	ok(tree.alive and tree.hp == tree.hits() and rock.hp == rock.hits() and not rock.weak.is_finite(), "poligon: odnow surowce")
	t.clear_inventory()


## The test profile: normal rules, saved apart from the real one.
## Hands and armour pieces on the test range: the buttons, two axes, the greatsword, block and parry, the set.
func _hands(g: Game, t: Devtools, p: Player) -> void:
	t.set_class("warrior")
	t.wear_set(-1)
	t.arm("sword", "shield", 0)
	await frames(2)
	ok(p.inv.has_shield() and not p.inv.dual() and p.view.built_for == ["sword_0", "shield_0"], "przycisk: miecz i tarcza w rekach")
	ok(Items.ARMOR_SLOTS == ["helm", "chest", "hands", "legs"] and not Items.DB.has("boots_0"), "cztery sloty")
	for tier in Items.RARITY_NAMES.size():
		var total := 0
		for piece in Items.ARMOR_SLOTS:
			total += Items.hp_of(piece, tier)
		ok(total == Items.ARMOR_HP[tier], "zycie kompletu %d" % tier)
	ok(Recipes.find("sword_0").station == "forge" and Recipes.find("legs_0").station == "workbench", "stanowiska")
	# Two axes: the hands take turns, each swing quicker than one axe.
	t.arm("waraxe", "waraxe", 0)
	await frames(2)
	ok(p.inv.dual() and not p.inv.has_shield(), "dwa topory")
	var e := await _dummy(g, p, 1.5)
	t._hits.clear()  # Towers of the sample fort may shoot the dummy too: count only the axe blows.
	p.stamina = 100.0
	p.act._cd = 0.0
	p.act.melee()
	ok(p.act._left_next and is_equal_approx(p.act._cd, 0.66 * Items.DUAL_PACE), "pierwszy cios prawa reka, szybciej niz jednym toporem")
	await secs(0.4)
	p.act.melee()
	ok(not p.act._left_next, "drugi cios lewa reka")
	await secs(0.4)
	var blows := t._hits.filter(func(h: Array) -> bool: return is_equal_approx(h[1], 40.0)).size()
	ok(blows == 2, "kazdy topor rani za 40 (%d takich ciosow)" % blows)
	t.clear_enemies()
	# Right click on a greatsword: both hands, the shield goes to the bag; a shield then pushes the greatsword out.
	t.arm("sword", "shield", 0)
	p.inv.box.add("greatsword_1", 1)
	p.inv.req_use(p.inv.box.slots.find_custom(func(x: Variant) -> bool: return x != null and x.id == "greatsword_1"))
	ok(p.inv.main() == "greatsword_1" and p.inv.off() == "" and p.inv.box.count("shield_0") == 1 and p.inv.box.count("sword_0") == 1, "wielki miecz zajmuje obie rece, tarcza wraca do plecaka")
	ok(not p.inv.fits("greatsword_0", "off") and p.inv.slot_for("greatsword_0") == "main", "wielki miecz tylko w prawej rece")
	p.inv.req_use(p.inv.box.slots.find_custom(func(x: Variant) -> bool: return x != null and x.id == "shield_0"))
	ok(p.inv.off() == "shield_0" and p.inv.main() == "" and p.inv.box.count("greatsword_1") == 1, "tarcza zdejmuje wielki miecz")
	p.inv.req_use(p.inv.box.slots.find_custom(func(x: Variant) -> bool: return x != null and x.id == "sword_0"))
	p.inv.box.add("waraxe_2", 1)
	p.inv.req_use(p.inv.box.slots.find_custom(func(x: Variant) -> bool: return x != null and x.id == "waraxe_2"))
	ok(p.inv.main() == "waraxe_2" and p.inv.off() == "shield_0", "topor zastepuje miecz, gdy lewa reka ma tarcze")
	p.inv.req_move(PlayerInventory.GEAR, 1, -1, p.inv.box.slots.find(null))
	p.inv.box.add("waraxe_0", 1)
	p.inv.req_use(p.inv.box.slots.find_custom(func(x: Variant) -> bool: return x != null and x.id == "waraxe_0"))
	ok(p.inv.off() == "waraxe_0" and p.inv.dual(), "drugi topor sam idzie do wolnej lewej reki")
	p.inv.req_move(PlayerInventory.GEAR, 0, PlayerInventory.GEAR, 1)
	ok(p.inv.main() == "waraxe_0" and p.inv.off() == "waraxe_2", "topory da sie zamienic rekami")
	t.clear_inventory()
	# Block with a shield, parry without one (god mode off for a moment).
	t.flags.god = false
	var front := p.global_position + Basis(Vector3.UP, p.yaw) * Vector3.FORWARD * 2.0
	for c: Array in [["sword", "shield", 100.0 * 0.8 * 0.2, "tarcza zatrzymuje 80%"], ["greatsword", "", 100.0 * 0.8 * 0.5, "parowanie wielkim mieczem zatrzymuje polowe"]]:
		t.arm(c[0], c[1], 0)
		p.restore(p.max_hp)
		p.blocking = true
		p.hurt(100.0, front)
		ok(is_equal_approx(p.max_hp - p.hp, c[2]), "%s (%.0f)" % [c[3], p.max_hp - p.hp])
	p.blocking = false
	t.flags.god = true
	# Armour: health and damage reduction from each piece, the set bonus for the warrior only.
	t.arm("sword", "shield", 0)
	t.wear_set(4)
	await frames(2)
	var hp4 := 0
	for slot: String in Items.ARMOR_SLOTS:
		hp4 += Items.hp_of(slot, 4)
	ok(p.max_hp == Classes.DB.warrior.hp + hp4 and is_equal_approx(p.inv.armor_cut(), 0.42 + Items.SET_BONUS) and p.inv.set_bonus(),
		"komplet 4: zycie +%d, obrazenia −%d%% z bonusem kompletu" % [hp4, roundi(p.inv.armor_cut() * 100.0)])
	p.restore(p.max_hp)
	p.inv.req_unequip(Items.GEAR_SLOTS.find("helm"))
	ok(not p.inv.set_bonus() and p.max_hp == Classes.DB.warrior.hp + hp4 - Items.hp_of("helm", 4) and p.hp == p.max_hp and p.inv.box.count("helm_4") == 1,
		"bez helmu: nie ma kompletu, zycia ubywa")
	t.clear_inventory()
	t.set_class("mage")
	await frames(4)
	ok(not p.inv.set_bonus() and is_equal_approx(p.inv.armor_cut(), 0.42 - Items.armor_of("helm", 4)) and not p.inv.fits("shield_0", "off") and p.inv.slot_for("staff_1") == "main",
		"mag nosi zbroje bez bonusu kompletu, tarczy nie zalozy")
	t.set_class("warrior")
	await frames(4)
	t.wear_set(-1)
	t.arm("sword", "shield", 0)


func _natural(saved: Dictionary) -> void:
	Net.sandbox_profile = "test"
	Net.start_sandbox(7)
	await frames(15)
	var g := Game.inst
	var t := g.tools
	var p := g.me()
	t.reset_profile()
	ok(p.tree.is_empty() and p.abil.is_empty() and p.act.unarmed() and not p.inv.has_tool("axe"), "profil testowy zaczyna od zera, bez umiejetnosci")
	ok(not p.act.use_ability(0) and g.hud._abil.is_empty(), "  klawisze umiejetnosci puste")
	ok(t._abil_box.find_children("*", "Button", true, false).is_empty(), "  poligon nie pokazuje umiejetnosci na start")
	ok(not Devtools.on("god") and not Devtools.on("clock") and p.act.arrows() == 0, "i bez ulatwien")
	g.gain_mastery(Progress.MASTERY[1])
	await frames(2)
	ok(Settings.mastery_points(p.cls) == 1 and Settings.mastery_level(p.cls) == 2, "maestria rosnie w grze")
	ok(Settings.buy_perk(p.cls, Mastery.path_nodes(p.cls, 1)[0]), "punkt maestrii na poligonie")
	p.learn(Settings.perks(p.cls))
	ok(p.abil == [Classes.DB[p.cls].pool[0], Mastery.path_nodes(p.cls, 1)[0]], "pierwszy wezel daje dwie umiejetnosci: klasowa i swoja")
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
	await press(find_button("Dev Tools"))
	await press(find_button("Profil: Mój"))
	ok(Settings.profile_mode == "test" and Settings._badge.visible and find_button("Profil: Testowy") != null, "profil testowy z menu")
	await shot("menu_profile")
	var normal := await start("mage", [], false)
	ok(normal.tools == null and normal.me().tree.size() == 3 and normal.me().abil.size() == 2, "zwykla gra na profilu testowym")
	Net.leave_to_menu()
	await frames(5)
	await press(find_button("Dev Tools"))
	await press(find_button("Profil: Testowy"))
	ok(Settings.profile_mode == "all", "wszystko z menu")
	normal = await start("archer", [], false)
	ok(normal.me().tree.size() == Progress.TREE.size() and normal.me().abil.size() == 3, "zwykla gra ze wszystkim")
	Net.leave_to_menu()
	await frames(5)
	await press(find_button("Dev Tools"))
	await press(find_button("Profil: Wszystko"))
	ok(Settings.profile_mode == "mine" and Settings.profile == saved and not Settings._badge.visible, "powrot do mojego profilu")
	Net.sandbox_profile = "all"


## A class body's weapons, and then a pick, kept out of its own body in its moves (ModelChecks.prop_clip: 1 cm cells
## inside the clothes; a few where the handle meets its own wrist are allowed).
func _props_inside(body: ClassBody, who: String) -> void:
	var clips := [["idle", 0.25], ["walk", 0.25], ["attack", 0.5], ["block", 0.5], ["run", 0.0], ["show", 0.3]]
	var w: Array = ModelChecks.worst_prop_clip(body, clips)
	print("    %s: bron w ciele najwyzej %d cm (%s, %s)" % [who, w[0], w[1], w[2]])
	ok(body.guard != null and w[0] <= PROP_LIMIT, "  bron nie wchodzi w model postaci w zadnym ruchu (%d punktow, %s)" % [w[0], w[1]])
	var was: String = body.held
	body.hold("pick")
	var t: Array = ModelChecks.worst_prop_clip(body, clips.slice(0, 4))
	body.hold(was)
	ok(t[0] <= PROP_LIMIT, "  ani kilof (%d punktow, %s)" % [t[0], t[1]])


## A class body's arms kept out of its own tunic in every move (ModelChecks.arm_clip, at ten moments of each).
func _arms_inside(body: ClassBody, who: String) -> void:
	var worst := [0, ""]
	for clip: String in ["idle", "ready", "walk", "run", "attack", "block", "show"]:
		for k in 10:
			var r := ModelChecks.arm_clip(body, clip, k / 10.0)
			if r[0] > worst[0]:
				worst = [r[0], "%s %d%% %s" % [clip, k * 10, r[1]]]
	print("    %s: reka w tulowiu najwyzej %d cm (%s)" % [who, worst[0], worst[1]])
	ok(worst[0] <= ARM_LIMIT, "  rece nie wchodza w tulow w zadnym ruchu (%d punktow, %s)" % worst)


## Whether the tops of the visible first-person arms (the upper arm's head) are off the screen.
func _fp_shoulders_off(p: Player) -> bool:
	for side: String in p.view.hands:
		var fp: FPHand = p.view.hands[side]
		if not fp.is_visible_in_tree():
			continue
		var sk: Skeleton3D = fp.model.find_children("*", "Skeleton3D", true, false)[0]
		var top := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "_Upperarm")).origin
		if not p.cam.is_position_behind(top) and get_viewport().get_visible_rect().has_point(p.cam.unproject_position(top)):
			print("    reka %s zaczyna sie na ekranie w %s" % [side, p.cam.unproject_position(top)])
			return false
	return true
