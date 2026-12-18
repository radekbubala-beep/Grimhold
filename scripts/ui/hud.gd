class_name Hud
extends CanvasLayer
## In-game interface: HUD plus the modal screens and the mouse mode.

static var grab_mouse := true  ## Tests turn this off.

var root := Control.new()
var _hud := Control.new()
var _inventory := InventoryScreen.new()
var _build := BuildMenu.new()
var _reward := Panels.RewardPanel.new()
var _mastery_screen: MasteryScreen
var _pause: Panels.PausePanel
var _over: Panels.GameOverPanel
var _dev: Label

var _hp: Bar
var _armor_badge: ArmorBadge
var _armor_name: Label
var preview_mate := false  ## Test range: a team list row that mirrors you, to see it without a second player.
var _sta: Bar
var _mp: Bar
var _heart: Bar
var _heart_label: Label
var _phase: Label
var _clock: Label
var _clock_bar: Bar
var _objective: Label
var _prompt: Label
var _warn: Label
var _toast_big: Label
var _toast: Label
var _tools: Array[HudSlot] = []
var _abil: Array[HudSlot] = []
var _abil_row: HBoxContainer
var _mastery: Label
var _team: VBoxContainer
var _team_rows := {}
var _feed: VBoxContainer
var _cross: Cross
var _vignette: TextureRect
var _down: Label
var _wait: Label
var _warn_t := 0.0
var _modal_frame := -10


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.theme = UI.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud)
	_build_hud()
	_reward.visible = false
	for screen: Control in [_inventory, _build, _reward]:
		root.add_child(screen)
	_build.picked.connect(func() -> void: _build.visible = false)
	on_phase()


# --- Layout ------------------------------------------------------------------------

func _at(c: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> Control:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(c)
	return c


func _build_hud() -> void:
	var me := Game.inst.me()

	_vignette = TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.6, 0.05, 0.03, 0.0), Color(0.6, 0.05, 0.03, 0.0), Color(0.55, 0.04, 0.02, 0.75)])
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	_vignette.texture = tex
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_vignette)

	_cross = _at(Cross.new(), Vector2(0.5, 0.5), Vector2(-60, -60), Vector2(120, 120))

	# Top centre: compass and clock.
	_at(Compass.new(), Vector2(0.5, 0), Vector2(-330, 14), Vector2(660, 44))
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 14)
	_at(top, Vector2(0.5, 0), Vector2(-330, 60), Vector2(660, 40))
	_phase = UI.hud_label("", 26, UI.BONE, true)
	top.add_child(_phase)
	_clock = UI.hud_label("", 24)
	top.add_child(_clock)
	_clock_bar = _at(Bar.make(260, 5, UI.STAMINA), Vector2(0.5, 0), Vector2(-130, 100), Vector2(260, 5))

	# Top right: the artifact.
	_heart_label = _at(UI.hud_label("Przeklęty artefakt", 17, UI.BONE), Vector2(1, 0), Vector2(-344, 20), Vector2(320, 24))
	_heart_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_heart = _at(Bar.make(320, 18, UI.CURSE), Vector2(1, 0), Vector2(-344, 46), Vector2(320, 18))

	# Top left: objective and team.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	_at(left, Vector2(0, 0), Vector2(24, 20), Vector2(380, 300))
	_objective = UI.wrap(UI.hud_label("", 19), 380)
	left.add_child(_objective)
	_team = UI.vbox(left, 8)
	_team.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Bottom left: vitals. The icon of the worn armour, in its rarity colour, sits left of the health bar.
	var y := -118 if me.max_mana > 0.0 else -92
	var x := 72
	_at(UI.hud_label(me.info().name, 20, me.info().color.lightened(0.3), true), Vector2(0, 1), Vector2(x, y - 34), Vector2(200, 28))
	_armor_name = _at(UI.hud_label("", 15, UI.DIM), Vector2(0, 1), Vector2(x + 140, y - 30), Vector2(200, 24))
	_armor_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_armor_badge = _at(ArmorBadge.make(46), Vector2(0, 1), Vector2(20, y - 9), Vector2(46, 46))
	_hp = _at(Bar.make(340, 28, UI.BLOOD), Vector2(0, 1), Vector2(x, y), Vector2(340, 28))
	_hp.show_numbers = true
	_hp.health = true
	_sta = _at(Bar.make(340, 14, UI.STAMINA), Vector2(0, 1), Vector2(x, y + 36), Vector2(340, 14))
	_mp = _at(Bar.make(340, 14, UI.MANA), Vector2(0, 1), Vector2(x, y + 56), Vector2(340, 14))
	_mp.visible = me.max_mana > 0.0

	# Bottom centre: tools.
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 8)
	_at(tools, Vector2(0.5, 1), Vector2(-300, -104), Vector2(600, 84))
	for d: Array in [[me.info().icon, "1", me.info().color.lightened(0.25)], ["axe", "2", UI.BONE], ["pick", "3", UI.BONE],
			["hammer", "4", UI.BONE], ["flask", "5", Color("c8463c")], ["bomb", "6", Color("ff8a3c")], ["hook", "7", UI.BONE], ["flask", "C", UI.MANA]]:
		var s := HudSlot.make(62, d[0], d[1], d[2])
		tools.add_child(s)
		_tools.append(s)

	_tools[6].cooldown_max = 5.0
	_tools[7].visible = me.cls == "mage"
	tools.move_child(_tools[7], 5)

	# Bottom right: abilities.
	var ab := HBoxContainer.new()
	ab.alignment = BoxContainer.ALIGNMENT_END
	ab.add_theme_constant_override("separation", 10)
	_at(ab, Vector2(1, 1), Vector2(-344, -122), Vector2(320, 104))
	_abil_row = ab
	fill_abilities()
	_mastery = _at(UI.hud_label("", 15, UI.DIM), Vector2(1, 1), Vector2(-344, -150), Vector2(320, 24))
	_mastery.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mastery.visible = not Game.inst._test

	# Right edge: pickups.
	_feed = VBoxContainer.new()
	_feed.alignment = BoxContainer.ALIGNMENT_END
	_at(_feed, Vector2(1, 0.5), Vector2(-324, 0), Vector2(300, 200))

	_prompt = _centered(20, 0.5, 70)
	_warn = _centered(18, 0.5, 106, UI.EMBER.lightened(0.2))
	_toast = _centered(21, 0.0, 180)
	_toast_big = _centered(46, 0.0, 220, UI.BONE, true)
	_down = _centered(34, 0.5, -120, UI.BLOOD.lightened(0.35), true)
	_wait = _centered(26, 0.5, -60, UI.BONE, true)
	_wait.text = "Oczekiwanie na drużynę…"
	for l: Label in [_toast, _toast_big]:
		l.modulate.a = 0.0

	if OS.is_debug_build():
		_dev = _at(UI.hud_label("Skróty testowe (host)\nF6  następna faza / zabij falę\nF7  +30 surowców\nF8  przywołaj bossa (noc)", 16, UI.DIM),
			Vector2(0, 0.5), Vector2(24, -40), Vector2(400, 120))
		_dev.visible = false


func _centered(size: int, anchor_y: float, y: float, color := UI.BONE, display := false) -> Label:
	var l := UI.hud_label("", size, color, display)
	_at(l, Vector2(0.5, anchor_y), Vector2(-600, y), Vector2(1200, size * 1.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Again whenever mastery unlocks an ability during the run.
func fill_abilities() -> void:
	for s in _abil:
		s.queue_free()
	_abil.clear()
	var me := Game.inst.me()
	for i in me.abil.size():
		var a: Dictionary = Classes.ABIL[me.abil[i]]
		var s := HudSlot.make(80, a.icon, ["Q", "R", "F"][i], me.info().color.lightened(0.35))
		s.cooldown_max = a.cd
		_abil_row.add_child(s)
		_abil.append(s)


# --- API used by the game -------------------------------------------------------------

func modal() -> bool:
	return _inventory.visible or _build.visible or _reward.visible or _mastery_screen != null or _pause != null or _over != null \
		or (Devtools.inst != null and Devtools.inst.open)


## Also true for a moment after a screen closes, so the click that closed it does not act in the world.
func busy() -> bool:
	return modal() or Engine.get_physics_frames() - _modal_frame < 4


func open_inventory(chest_sid: int, station_sid := -1) -> void:
	Sfx.play("bag")
	_inventory.open(chest_sid, station_sid)


## Mastery points earned during the run can be spent right away.
func open_mastery() -> void:
	Sfx.play("bag")
	_mastery_screen = MasteryScreen.new()
	_mastery_screen.only = Game.inst.me().cls
	root.add_child(_mastery_screen)
	_mastery_screen.closed.connect(_close_mastery)
	_mastery_screen.changed.connect(func(cls: String) -> void: Game.inst.me().learn(Settings.perks(cls)))


func _close_mastery() -> void:
	if _mastery_screen:
		_mastery_screen.queue_free()
		_mastery_screen = null


func open_build() -> void:
	Sfx.play("bag")
	_build.open()


func show_rewards(options: Array) -> void:
	_inventory.visible = false
	_build.visible = false
	_reward.show_options(options, Game.inst.night)


func show_game_over(reason: String, stats: Dictionary, earned: int) -> void:
	_close_all()
	_over = Panels.GameOverPanel.new()
	root.add_child(_over)
	_over.show_stats(reason, stats, earned)


func toast(text: String, big := false) -> void:
	var l := _toast_big if big else _toast
	l.text = text
	l.modulate.a = 1.0
	var t := l.create_tween()
	t.tween_interval(2.2 if big else 3.2)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	if l.has_meta("t") and is_instance_valid(l.get_meta("t")):
		(l.get_meta("t") as Tween).kill()
	l.set_meta("t", t)


## Short note under the crosshair ("not enough stamina").
func warn(text: String) -> void:
	_warn.text = text
	Sfx.play("click", 2.0, 0.6)
	_warn_t = 1.2


func pickup(id: String, n: int, audible := true) -> void:
	if audible:
		Sfx.play("pickup")
	var it: Dictionary = Items.DB[id]
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	_feed.add_child(h)
	h.add_child(UI.hud_label("+%d  %s" % [n, it.name], 18))
	h.add_child(IconRect.make(it.icon, 26, it.color))
	var t := h.create_tween()
	t.tween_interval(2.0)
	t.tween_property(h, "modulate:a", 0.0, 0.5)
	t.tween_callback(h.queue_free)
	if _feed.get_child_count() > 6:
		_feed.get_child(0).queue_free()


func on_phase() -> void:
	var g := Game.inst
	match g.phase:
		Game.Phase.DAY:
			if g.night == 0:
				toast("Artefakt stoi. Przygotuj się przed zmrokiem.", false)
		Game.Phase.NIGHT:
			var ev: String = Game.EVENT_NAMES.get(g.event, "")
			toast("Noc %d" % g.night + ("  ·  " + ev if ev != "" else ""), true)


# --- Input -------------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if _over != null or _mastery_screen != null:
		return
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _pause:
			_toggle_pause()
		elif _inventory.visible or _build.visible:
			_inventory.visible = false
			_build.visible = false
		elif not _reward.visible:
			_toggle_pause()
	elif e.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		if _inventory.visible:
			_inventory.visible = false
		elif not modal() and not Game.inst.me().downed:
			open_inventory(-1)
	elif e.is_action_pressed("mastery") and not modal():
		get_viewport().set_input_as_handled()
		open_mastery()
	elif e.is_action_pressed("interact") and _inventory.visible:
		_inventory.visible = false
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("alt_attack") and _build.visible:
		_build.visible = false
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and OS.is_debug_build() and multiplayer.is_server() and not Net.sandbox:
		match e.keycode:
			KEY_F1:
				_dev.visible = not _dev.visible
			KEY_F6:
				Game.inst.dev("skip")
			KEY_F7:
				Game.inst.dev("items")
			KEY_F8:
				Game.inst.dev("boss")


func _toggle_pause() -> void:
	if _pause:
		_pause.queue_free()
		_pause = null
		get_tree().paused = false
		return
	_pause = Panels.PausePanel.new()
	root.add_child(_pause)
	_pause.resume.connect(_toggle_pause)
	# Solo only: pausing a co-op run needs everyone's consent (GDD ch. 8), not built yet.
	get_tree().paused = not Net.online


func _close_all() -> void:
	_close_mastery()
	_inventory.visible = false
	_build.visible = false
	_reward.visible = false
	if _pause:
		_toggle_pause()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Refresh -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var g := Game.inst
	if g == null or g.me() == null:
		return
	var me := g.me()
	if modal():
		_modal_frame = Engine.get_physics_frames()
	var want := Input.MOUSE_MODE_VISIBLE if modal() else Input.MOUSE_MODE_CAPTURED
	if grab_mouse and Input.mouse_mode != want and DisplayServer.get_name() != "headless":
		Input.mouse_mode = want
	if me.downed:
		_inventory.visible = false
		_build.visible = false
	_hud.visible = _over == null
	_wait.visible = not g.started

	_hp.put(me.hp, me.max_hp)
	var ar := me.inv.badge_rarity()
	var cut := me.inv.armor_cut()
	_armor_badge.rarity = ar
	_armor_name.text = armor_text(me.inv)
	_armor_name.add_theme_color_override("font_color", ArmorBadge.tint(ar).lightened(0.15) if cut > 0.0 else Color(UI.DIM, 0.7))
	_sta.put(me.stamina, 100.0)
	_mp.put(me.mana, me.max_mana)
	_vignette.modulate.a = clampf(me.hurt_flash + (0.5 if me.hp < me.max_hp * 0.25 else 0.0), 0.0, 1.0)

	var heart := g.structures.heart()
	_heart.visible = heart != null
	_heart_label.visible = heart != null
	if heart:
		_heart.put(heart.hp, heart.def().hp)

	match g.phase:
		Game.Phase.SETUP:
			_phase.text = "Przed świtem"
			_clock.text = ""
		Game.Phase.DAY:
			_phase.text = ("Świt %d" if g.clock > 840.0 else ("Zmierzch %d" if g.clock <= 90.0 else "Dzień %d")) % (g.night + 1)
			_clock.text = UI.clock(g.clock)
			_clock.add_theme_color_override("font_color", UI.EMBER if g.clock < 30.0 else UI.BONE)
			_clock_bar.put(g.clock, g.tempo().day)
			_clock_bar.color = UI.STAMINA
		Game.Phase.NIGHT:
			_phase.text = "Noc %d" % g.night
			_clock.text = UI.clock(g.clock)
			_clock.add_theme_color_override("font_color", UI.BLOOD.lightened(0.3))
			_clock_bar.put(g.clock, g.tempo().night)
			_clock_bar.color = UI.BLOOD
	_clock_bar.visible = g.phase != Game.Phase.SETUP
	_objective.text = _objective_text(g, me)

	for i in _tools.size():
		_tools[i].selected = i == me.act.tool
	for i in PlayerActions.TOOLS.size():
		_tools[i].affordable = me.act.has_slot(i) and (i > 0 or not me.act.unarmed())
		var id: String = me.inv.main() if i == 0 else PlayerActions.TOOLS[i]
		if me.inv.improved(id):
			id = "iron_" + id
		_tools[i].icon = Items.DB[id].icon if id != "" else me.info().icon
		_tools[i].tint = Items.RARITY_COLORS[1] if Items.rarity_of(id) == 1 else (me.info().color.lightened(0.25) if i == 0 else UI.BONE)
	_tools[4].count = me.inv.box.count("potion_hp")
	_tools[0].count = me.act.arrows() if me.cls == "archer" and not me.act.unarmed() else -1
	_tools[7].count = me.inv.box.count("potion_mana")
	var bombs := me.inv.box.count("bomb")
	_tools[5].visible = bombs > 0 or me.knows("bomb")
	_tools[5].count = bombs
	_tools[6].visible = me.knows("hook") or me.inv.box.count("hook") > 0
	_tools[6].affordable = me.inv.has_tool("hook")
	_tools[6].cooldown = me.act.cds.get("hook", 0.0)
	_mastery.text = Progress.mastery_text(Settings.mastery(me.cls))
	var left := Settings.mastery_points(me.cls)
	if left > 0:
		_mastery.text = "[K]  Punkty maestrii: %d" % left
	_mastery.add_theme_color_override("font_color", UI.EMBER if left > 0 else UI.DIM)
	_hp.caption = "Bariera %d   ·   " % ceili(me.ward) if me.ward > 0.0 else ""
	for i in _abil.size():
		var id: String = me.abil[i]
		_abil[i].cooldown = me.act.cds.get(id, 0.0)
		var a: Dictionary = Classes.ABIL[id]
		_abil[i].affordable = me.mana >= a.mana if a.has("mana") else me.stamina >= float(a.sta)

	_warn_t -= delta
	_warn.modulate.a = clampf(_warn_t * 3.0, 0.0, 1.0)
	var building := me.builder != null and me.builder.current() != ""
	_prompt.text = me.act.prompt_text
	if me.builder and _prompt.text == "" and not modal():
		if building:
			var p := me.builder.current()
			_prompt.text = ("LPM  Umieść artefakt" if p == "heart" else "%s   ·   R obróć   ·   PPM menu" % Parts.DB[p].name) + "   ·   " + me.builder.status
		elif me.builder.hammer():
			_prompt.text = me.builder.status + "   ·   PPM menu"
	_prompt.add_theme_color_override("font_color", UI.BLOOD.lightened(0.3) if building and not me.builder.ok else UI.BONE)
	_prompt.visible = not modal() and not me.downed
	_cross.visible = not modal() and not me.downed
	_cross.charge = me.act.charge
	_cross.hold = me.act.hold
	_down.visible = me.downed
	_down.text = "Leżysz. Sojusznik może cię podnieść." if g.players.size() > 1 else "Polegasz…"
	_update_team(g, me)


func _objective_text(g: Game, me: Player) -> String:
	match g.phase:
		Game.Phase.SETUP:
			return "Zbierz z ziemi gałązki i kamienie [E], wytwórz narzędzia [Tab]. Dzień ruszy, gdy umieścisz artefakt."
		Game.Phase.NIGHT:
			return "Broń artefaktu do świtu. Nowych elementów nie postawisz, ale młotkiem możesz naprawiać."
		Game.Phase.DAY:
			if g.night > 0:
				return "Napraw twierdzę i przygotuj się na noc %d." % (g.night + 1)
			for id: String in ["axe", "hammer", "pick"]:
				if not me.inv.has_tool(id):
					return _gather_text(me, id)
			if me.act.unarmed():
				return _gather_text(me, Items.weapon_line(me.cls) + "_0")
			if me.cls == "archer" and me.act.arrows() < 20:
				return _gather_text(me, "arrow")
			if me.cls == "mage" and me.inv.box.count("potion_mana") == 0:
				return "Przy stole alchemicznym [E] zrób mikstury many z ziół i włókna. Wypij miksturę [C]."
			if g.structures.all.size() > 1:
				return "Otocz artefakt murem, zanim zapadnie zmrok. [Tab] rzemiosło."
			if me.inv.box.count("wood") < Parts.DB.wall.cost.wood:
				return "Zetnij drzewo: siekiera [2], lewy przycisk myszy."
			return "Weź młotek [4] i otwórz menu budowania prawym przyciskiem."
	return ""


## Guides through the first tools: what to pick up, or that it is time to craft.
## Above the health bar: what the worn armour stops, and whether the warrior's set is complete.
static func armor_text(inv: PlayerInventory) -> String:
	var cut := inv.armor_cut()
	if cut <= 0.0:
		return "bez pancerza"
	return "pancerz −%d%%" % roundi(cut * 100.0)


func _gather_text(me: Player, id: String) -> String:
	var recipe := Recipes.find(id)
	if not me.inv.station_near(recipe.station):
		return "Zbuduj lub znajdź stanowisko (%s), aby wytworzyć %s." % [Parts.STATION_NAMES[recipe.station], Items.get_name_of(id)]
	var where: String = "[Tab]" if recipe.station == "" else Parts.STATION_NAMES[recipe.station] + " [E]"
	for key: int in Game.inst.structures.production:
		if key < 0 and key != -me.pid:
			continue
		var q: Dictionary = Game.inst.structures.production[key]
		if q.ready.has(id):
			return "%s  ·  Odbierz %s." % [where, Items.get_name_of(id)]
		for job: Dictionary in q.jobs:
			if job.id == id:
				return "%s  ·  W kolejce jest %s." % [where, Items.get_name_of(id)]
	var cost: Dictionary = recipe.cost
	var src := me.inv.sources()
	if ItemBox.can_pay(src, cost):
		return "%s  ·  Wytwórz %s." % [where, Items.get_name_of(id)]
	var parts := PackedStringArray()
	for m: String in cost:
		parts.append("%s %d/%d" % [Items.get_name_of(m).to_lower(), mini(ItemBox.total(src, m), cost[m]), cost[m]])
	return "Zbieraj gałązki, kamienie i włókno [E]. %s: %s." % [Items.get_name_of(id), ", ".join(parts)]


func _update_team(g: Game, me: Player) -> void:
	var mates: Array[Player] = []
	for p: Player in g.players.values():
		if p != me:
			mates.append(p)
	if preview_mate:
		mates.append(me)
	var keep := {}
	for p in mates:
		var key: int = -1 if p == me else p.pid
		keep[key] = true
		if not _team_rows.has(key):
			var h := UI.hbox(_team, 8)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var badge := ArmorBadge.make(30)
			badge.size_flags_vertical = Control.SIZE_SHRINK_END
			h.add_child(badge)
			var v := UI.vbox(h, 3)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var l := UI.hud_label("", 16)
			var b := Bar.make(200, 10, UI.BLOOD)
			b.health = true
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			v.add_child(l)
			v.add_child(b)
			_team_rows[key] = [l, b, badge, h]
		var row: Array = _team_rows[key]
		var nick := "Podgląd drużyny" if key == -1 else p.nick
		row[0].text = nick + ("   rozłączony" if p.offline else ("   leży!" if p.downed else ""))
		row[0].add_theme_color_override("font_color", UI.BLOOD.lightened(0.3) if p.downed else p.info().color.lightened(0.35))
		row[1].put(p.hp, p.max_hp)
		var r := p.inv.badge_rarity() if p == me else p.armor_r
		row[2].rarity = r
	for key: int in _team_rows.keys():
		if not keep.has(key):
			_team_rows[key][3].queue_free()
			_team_rows.erase(key)


## Crosshair with the bow draw / revive ring.
class Cross:
	extends Control
	var charge := 0.0
	var hold := 0.0

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 3.5, Color(0, 0, 0, 0.5))
		draw_circle(c, 2.2, Color(UI.BONE, 0.9))
		if charge > 0.0:
			var gap := lerpf(22.0, 7.0, charge)
			var col := UI.EMBER if charge >= 1.0 else UI.BONE
			for s: float in [-1.0, 1.0]:
				draw_line(c + Vector2(s * gap, 0), c + Vector2(s * (gap + 9), 0), col, 2.0)
		if hold > 0.0:
			draw_arc(c, 26, -PI / 2, -PI / 2 + TAU * hold, 40, UI.MOSS, 5.0, true)
