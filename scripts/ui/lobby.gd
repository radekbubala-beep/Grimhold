extends Control
## Class and ability selection, party list, start.

var _cls := "warrior"
var _picks := {}  ## class -> chosen abilities (kept while browsing)
var _ready_flag := false
var _cards := {}
var _abil_row: HBoxContainer
var _abil_title: Label
var _party: VBoxContainer
var _tempo: OptionButton
var _start: Button
var _mastery_btn: Button
var _ranks := {}  ## class -> Label


func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 56 if side in ["left", "right"] else 40)
	add_child(m)
	var cols := UI.hbox(m, 48)
	var main := UI.vbox(cols, 22)
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	main.add_child(UI.label("Wybierz klasę", 42, UI.BONE, true))
	var row := UI.hbox(main, 20)
	for c in Classes.ORDER:
		_picks[c] = Classes.default_abilities(c, Settings.perks(c))
		row.add_child(_card(c))
	_abil_title = UI.label("", 24, UI.BONE, true)
	main.add_child(_abil_title)
	_abil_row = UI.hbox(main, 16)
	_abil_row.custom_minimum_size.y = 210

	var side := UI.vbox(cols, 14)
	side.custom_minimum_size.x = 360
	side.add_child(UI.label("Drużyna", 28, UI.BONE, true))
	_party = UI.vbox(side, 10)
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(spacer)
	side.add_child(UI.label("Długość doby", 17, UI.DIM))
	_tempo = OptionButton.new()
	for t: Dictionary in Tuning.TEMPOS:
		_tempo.add_item(t.name)
	_tempo.custom_minimum_size.y = 48
	_tempo.disabled = not Net.is_host()
	_tempo.item_selected.connect(func(i: int) -> void: Net.set_tempo(i))
	side.add_child(_tempo)
	_mastery_btn = UI.button("Maestrie", _show_mastery)
	side.add_child(_mastery_btn)
	side.add_child(UI.button("Drzewko progresji", _show_tree))
	_start = UI.button("", _on_start)
	_start.custom_minimum_size.y = 64
	_start.add_theme_font_size_override("font_size", 24)
	side.add_child(_start)
	side.add_child(UI.button("Wróć do menu", Net.leave_to_menu))
	Net.roster_changed.connect(_refresh)
	var mine := Net.me()
	_cls = mine.cls
	_picks[_cls] = Classes.valid_abilities(_cls, mine.abil, Settings.perks(_cls))
	_select(_cls)


func _card(c: String) -> Button:
	var d: Dictionary = Classes.DB[c]
	var b := UI.button("", func() -> void: _select(c))
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 530
	var v := UI.vbox(b, 16)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 28)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var ic := IconRect.make(d.icon, 110, Color(d.color).lightened(0.25))
	ic.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_BEGIN
	var head := UI.hbox(v)
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(ic)
	var rank := UI.label("", 18, Color(d.color).lightened(0.35))
	rank.size_flags_vertical = SIZE_SHRINK_BEGIN
	var notes := UI.vbox(head, 4)
	notes.mouse_filter = MOUSE_FILTER_IGNORE
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notes.add_child(rank)
	_ranks[c] = rank
	var level := UI.label(d.level, 16, UI.DIM)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notes.add_child(level)
	v.add_child(UI.label(d.name, 36, UI.BONE, true))
	# Two lines for everybody, so the bars of all cards line up.
	var tag := UI.wrap(UI.label(d.tag, 18, UI.DIM), 200)
	tag.custom_minimum_size.y = 60
	v.add_child(tag)
	for k: String in d.bars:
		var h := UI.hbox(v, 10)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		var l := UI.label(k, 16, UI.DIM)
		l.custom_minimum_size.x = 96
		h.add_child(l)
		var bar := Bar.make(100, 10, d.color)
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		bar.put(d.bars[k], 1.0)
		h.add_child(bar)
	for pair: Array in [["Lewy przycisk", d.primary], ["Prawy przycisk", d.secondary]]:
		var h := UI.hbox(v, 10)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		var l := UI.label(pair[0], 16, UI.DIM)
		l.custom_minimum_size.x = 120
		h.add_child(l)
		h.add_child(UI.label(pair[1], 17))
	_cards[c] = b
	return b


func _select(c: String) -> void:
	_cls = c
	for k: String in _cards:
		var b: Button = _cards[k]
		var color: Color = Classes.DB[k].color
		if k == c:
			for st: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, UI.box(color.darkened(0.72), color, 2))
		else:
			for st: String in ["normal", "hover", "pressed"]:
				b.remove_theme_stylebox_override(st)
	_fill_abilities()
	_push()


## What the masteries say on the class cards and on the button.
func _show_ranks() -> void:
	var left := 0
	for c: String in _ranks:
		var owned := Settings.perks(c)
		var way := Mastery.title(c, owned) + "   ·   " if not owned.is_empty() else ""
		_ranks[c].text = way + "Maestria %d" % Settings.mastery_level(c)
		left += Settings.mastery_points(c)
	_mastery_btn.text = "Maestrie" + ("   (punkty: %d)" % left if left > 0 else "")


func _fill_abilities() -> void:
	for c in _abil_row.get_children():
		_abil_row.remove_child(c)
		c.queue_free()
	var chosen: Array = _picks[_cls]
	var owned := Settings.perks(_cls)
	var known := Classes.unlocked(_cls, owned)
	_show_ranks()
	_abil_title.text = Progress.mastery_text(Settings.mastery(_cls))
	if not owned.is_empty():
		_abil_title.text = Mastery.title(_cls, owned) + "   ·   " + _abil_title.text
	if known.size() > Classes.ABILITY_SLOTS:
		_abil_title.text += "   ·   wybierz %d z %d umiejętności" % [Classes.ABILITY_SLOTS, known.size()]
	for id: String in known:
		var a: Dictionary = Classes.ABIL[id]
		var color: Color = Classes.DB[_cls].color
		var on := id in chosen
		var b := UI.button("", _toggle.bind(id))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 210
		if on:
			for st: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, UI.box(color.darkened(0.72), color, 2))
		var v := UI.vbox(b, 6)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		var h := UI.hbox(v, 12)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(IconRect.make(a.icon, 52, color.lightened(0.3) if on else UI.DIM.darkened(0.2)))
		var keys := UI.label(["Q", "R", "F"][chosen.find(id)] if on else "", 26, UI.BONE)
		keys.size_flags_horizontal = SIZE_EXPAND_FILL
		keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(keys)
		v.add_child(UI.label(a.name, 20, UI.BONE if on else UI.DIM))
		v.add_child(UI.wrap(UI.label(a.desc, 15, UI.DIM), 120))
		v.add_child(UI.label("%d s   ·   %s" % [a.cd, UI.cost_of(a)], 15, UI.STAMINA.darkened(0.1)))
		_abil_row.add_child(b)
	if known.size() < 4:
		_abil_row.add_child(_more())
	var perks := owned.filter(func(id: String) -> bool: return id not in known)
	if not perks.is_empty():
		_abil_title.text += "   ·   cechy: " + ", ".join(perks.map(func(id: String) -> String: return Mastery.info(id).name))


## Last card of the row: the way to the mastery tree.
func _more() -> Button:
	var n := Settings.mastery_points(_cls)
	var b := UI.button("", _show_mastery.bind(_cls))
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 210
	var v := UI.vbox(b, 6)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var ic := IconRect.make("stairs" if n > 0 else "lock", 52, UI.EMBER if n > 0 else UI.DIM.darkened(0.4))
	ic.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(ic)
	v.add_child(UI.label("Drzewko maestrii", 20, UI.BONE if n > 0 else UI.DIM))
	var paths: Array = Mastery.PATHS[_cls]
	v.add_child(UI.wrap(UI.label("Podklasy: %s albo %s." % [paths[0].name, paths[1].name], 15, UI.DIM), 120))
	var level := Settings.mastery_level(_cls)
	var hint := "Pełna maestria" if level >= Progress.MASTERY.size() else "Następny punkt: maestria %d" % (level + 1)
	v.add_child(UI.label("Punkty do wydania: %d" % n if n > 0 else hint, 16, UI.EMBER.darkened(0.15)))
	return b


## With a class it goes straight to that class's tree.
func _show_mastery(cls := "") -> void:
	var m := MasteryScreen.new()
	add_child(m)
	if cls != "":
		m.open(cls)
	m.closed.connect(func() -> void:
		m.queue_free()
		for c in Classes.ORDER:
			_picks[c] = Classes.valid_abilities(c, _picks[c], Settings.perks(c))
		_fill_abilities()
		_push())


func _show_tree() -> void:
	var t := TreeScreen.new()
	add_child(t)
	t.closed.connect(func() -> void:
		t.queue_free()
		_push())


## A full loadout swaps out its oldest pick, so one click is always enough.
func _toggle(id: String) -> void:
	var chosen: Array = _picks[_cls]
	if id in chosen:
		return
	var out: int = chosen.size() - 1
	chosen[out] = id
	_fill_abilities()
	_push()


func _push() -> void:
	Net.set_my_loadout(_cls, _picks[_cls], _ready_flag)


func _on_start() -> void:
	if Net.is_host():
		Net.start_match()
	else:
		_ready_flag = not _ready_flag
		_push()


func _refresh() -> void:
	for c in _party.get_children():
		c.queue_free()
	for id: int in Net.players:
		var p: Dictionary = Net.players[id]
		var d: Dictionary = Classes.DB[p.cls]
		var h := UI.hbox(_party, 12)
		h.add_child(IconRect.make(d.icon, 40, Color(d.color).lightened(0.25)))
		var v := UI.vbox(h, 0)
		v.add_child(UI.label(p.name + ("  (ty)" if id == Net.my_id() and Net.online else ""), 19))
		var state: String = "" if not Net.online else ("  ·  host" if id == 1 else ("  ·  gotowy" if p.ready else "  ·  wybiera"))
		v.add_child(UI.label(Mastery.title(p.cls, p.perks) + state, 15, UI.MOSS if p.ready else UI.DIM))
	_tempo.select(Net.tempo)
	_tempo.disabled = not Net.is_host()
	if Net.is_host():
		_start.text = "Rozpocznij podejście" if Net.everyone_ready() else "Czekamy na drużynę"
		_start.disabled = not Net.everyone_ready()
	else:
		_start.text = "Nie jestem gotowy" if _ready_flag else "Jestem gotowy"
