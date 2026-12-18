class_name InventoryScreen
extends Control
## [Tab]: equipment, slots, an optional chest and timed crafting. The worn equipment is a row of slots for the two
## hands and a row for the four armour pieces; items are dragged onto them or put on with a right click.

var chest := -1
var _station_sid := -1
var _slots: GridContainer
var _chest_col: VBoxContainer
var _chest_grid: GridContainer
var _preview := ShowStage.new()
var _gear: VBoxContainer
var _gear_slots: Array[ItemSlot] = []
var _gear_info: Label
var _recipes: VBoxContainer
var _chest_hint: Label
var _drop_zone: Control
var _t := 0.0
var _crafted_key := ""
var _progress: ProgressBar
var _queue_title: Label
var _collect: Button


func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_drop_zone = DropZone.new()
	_drop_zone.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_drop_zone)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var row := UI.hbox(center, 20)

	_preview.custom_minimum_size = Vector2(342, 620)
	_preview.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_preview)
	var left := PanelContainer.new()
	row.add_child(left)
	var lv := UI.vbox(left, 14)
	lv.add_child(UI.label("Ekwipunek", 28, UI.BONE, true))
	_gear = UI.vbox(lv, 8)
	var hands := UI.hbox(_gear, 8)
	for slot: String in ["main", "off"]:
		_gear_slot(hands, slot)
	_gear_info = UI.label("", 15, UI.DIM)
	_gear_info.custom_minimum_size.x = 200
	_gear_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_info.size_flags_vertical = SIZE_SHRINK_CENTER
	hands.add_child(_gear_info)
	var armor := UI.hbox(_gear, 8)
	for slot: String in Items.ARMOR_SLOTS:
		_gear_slot(armor, slot)
	_slots = GridContainer.new()
	_slots.columns = 5
	lv.add_child(_slots)
	for i in Tuning.INVENTORY_SLOTS:
		_slots.add_child(ItemSlot.make(-1, i, self))
	lv.add_child(UI.label("Przeciągnij poza okno, aby upuścić", 15, UI.DIM))

	var mid := PanelContainer.new()
	row.add_child(mid)
	_chest_col = UI.vbox(mid, 14)
	_chest_col.add_child(UI.label("Skrzynia", 28, UI.BONE, true))
	_chest_grid = GridContainer.new()
	_chest_grid.columns = 4
	_chest_col.add_child(_chest_grid)
	_chest_hint = UI.label("Prawy przycisk przenosi cały stos", 15, UI.DIM)
	_chest_col.add_child(_chest_hint)

	var right := PanelContainer.new()
	row.add_child(right)
	var rv := UI.vbox(right, 14)
	var heading := UI.hbox(rv, 12)
	heading.add_child(UI.label("Rzemiosło", 28, UI.BONE, true))
	_collect = UI.button("Odbierz", func() -> void: Game.inst.me().inv.req_collect.rpc_id(1, _station_sid))
	_collect.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(_collect)
	_queue_title = UI.label("", 16, UI.EMBER)
	_queue_title.custom_minimum_size.x = 510
	_queue_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_queue_title)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 10
	_progress.add_theme_stylebox_override("background", UI.box(UI.LINE, Color.TRANSPARENT, 0, 0))
	_progress.add_theme_stylebox_override("fill", UI.box(UI.EMBER, Color.TRANSPARENT, 0, 0))
	_progress.max_value = 1.0
	_progress.step = 0.001
	rv.add_child(_progress)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(scroll)
	_recipes = UI.vbox(scroll, 8)
	_recipes.size_flags_horizontal = SIZE_EXPAND_FILL
	visible = false


## One worn slot with its name above it.
func _gear_slot(parent: Control, slot: String) -> void:
	var v := UI.vbox(parent, 2)
	var name_l := UI.label(Items.SLOT_NAMES[slot], 13, UI.DIM)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.custom_minimum_size.x = ItemSlot.PX
	v.add_child(name_l)
	var s := ItemSlot.make(PlayerInventory.GEAR, Items.GEAR_SLOTS.find(slot), self)
	_gear_slots.append(s)
	v.add_child(s)


func box(which: int) -> ItemBox:
	if which < 0:
		return Game.inst.me().inv.box
	return Game.inst.structures.boxes.get(which)


func open(chest_sid := -1, station_sid := -1) -> void:
	_station_sid = station_sid
	chest = chest_sid
	_chest_col.get_parent().visible = chest >= 0
	for c in _chest_grid.get_children():
		c.queue_free()
	if chest >= 0:
		for i in Tuning.CHEST_SLOTS:
			_chest_grid.add_child(ItemSlot.make(chest, i, self))
	_crafted_key = ""
	visible = true
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		refresh()


func refresh() -> void:
	# Chest destroyed or out of reach.
	if chest >= 0:
		var s: Structure = Game.inst.structures.all.get(chest)
		if s == null or s.position.distance_to(Game.inst.me().global_position) > 6.0:
			open(-1)
			return
	for g: GridContainer in [_slots, _chest_grid]:
		for s in g.get_children():
			s.queue_redraw()
	for s in _gear_slots:
		s.queue_redraw()
	var inv := Game.inst.me().inv
	if inv.station_at(_station_sid) == "invalid":
		open(-1)
		return
	_show_queue(inv)
	# Rebuild the lists only when something they show has changed.
	var key := str([inv.player.cls, inv.gear, inv.sources().map(func(b: ItemBox) -> Array: return b.slots),
		_station_sid])
	if key == _crafted_key:
		return
	_crafted_key = key
	_preview.visible = chest < 0
	if _preview.visible:
		_preview.show_outfit(inv.player.cls, inv.gear)
	_gear_info.text = gear_text(inv)
	_fill_recipes(inv)


func _show_queue(inv: PlayerInventory) -> void:
	var key := -inv.player.pid if _station_sid == -1 else _station_sid
	var q: Dictionary = Game.inst.structures.production.get(key, {})
	var jobs: Array = q.get("jobs", [])
	var ready: Dictionary = q.get("ready", {})
	_collect.visible = key > 0
	_collect.disabled = ready.is_empty()
	var done := PackedStringArray()
	for id: String in ready:
		done.append("%s ×%d" % [Items.get_name_of(id), ready[id]])
	_collect.tooltip_text = "\n".join(done)
	_queue_title.text = "Kolejka pusta"
	_queue_title.tooltip_text = ""
	_progress.visible = not jobs.is_empty()
	if not jobs.is_empty():
		var id: String = jobs[0].id
		_progress.value = 1.0 - q.left / Recipes.seconds(id)
		_queue_title.text = "%s  ·  %.1f s  ·  kolejka %d/%d" % [Items.get_name_of(id), maxf(0, q.left), jobs.size(), Structures.QUEUE_LIMIT]
		var pending := PackedStringArray()
		for job: Dictionary in jobs:
			pending.append(Items.get_name_of(job.id))
		_queue_title.tooltip_text = "\n".join(pending)
	if not done.is_empty():
		_queue_title.text += "\nGotowe  ·  " + ", ".join(done)


## Next to the hands: what the gear gives together.
static func gear_text(inv: PlayerInventory) -> String:
	var lines: Array[String] = []
	if inv.player.act.unarmed():
		lines.append("Gołe pięści")
	elif inv.dual():
		lines.append("Dwie bronie: ciosy na zmianę")
	if inv.player.cls == "warrior" and not inv.player.act.unarmed():
		lines.append("Blok tarczą" if inv.has_shield() else "Parowanie bronią (słabsze niż tarcza)")
	var cut := inv.armor_cut()
	lines.append("Pancerz −%d%%, życie +%d" % [roundi(cut * 100.0), inv.armor_hp()] if cut > 0.0 else "Bez pancerza")
	return "\n".join(lines)


func _fill_recipes(inv: PlayerInventory) -> void:
	for c in _recipes.get_children():
		c.queue_free()
	var src := inv.sources()
	var all := Recipes.for_player(inv.player, _station_sid)
	if all.is_empty():
		_recipes.add_child(UI.label("Brak dostępnych receptur", 18, UI.DIM))
	for station: String in Parts.STATION_NAMES:
		var here := all.filter(func(r: Dictionary) -> bool: return r.station == station)
		if here.is_empty():
			continue
		_recipes.add_child(UI.label(Parts.STATION_NAMES[station], 20, UI.EMBER, true))
		for r: Dictionary in here:
			_recipe_row(inv, r, src)


func _recipe_row(inv: PlayerInventory, r: Dictionary, src: Array) -> void:
	var it: Dictionary = Items.DB[r.id]
	var h := UI.hbox(_recipes, 12)
	h.add_child(IconRect.make(it.icon, 40, it.color))
	var v := UI.vbox(h, 2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	var name_row := UI.vbox(v, 1)
	name_row.add_child(UI.label(it.name + (" ×%d" % r.n if r.n > 1 else ""), 18, it.color if it.get("rarity", 0) > 0 else UI.BONE))
	var description := UI.label(it.get("desc", ""), 14, UI.DIM)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_row.add_child(description)
	var cost := Recipes.cost_for(r, src)
	if r.has("alternative"):
		v.add_child(UI.label("3 × tkanina lub 1 × tkanina i 1 × wyprawiona skóra", 14, UI.DIM))
	var costs := HFlowContainer.new()
	v.add_child(costs)
	for id: String in cost:
		var have := ItemBox.total(src, id)
		var pair := UI.hbox(costs, 3)
		pair.tooltip_text = Items.DB[id].get("desc", "")
		pair.add_child(IconRect.make(Items.DB[id].icon, 20, Items.DB[id].color))
		pair.add_child(UI.label("%d/%d %s" % [have, cost[id], Items.get_name_of(id)], 15, UI.BONE if have >= cost[id] else UI.BLOOD.lightened(0.2)))
	var b := UI.button("Wytwórz", func() -> void: inv.req_craft.rpc_id(1, r.id, _station_sid))
	b.text = "Wytwórz  ·  %s s" % str(Recipes.seconds(r.id)).trim_suffix(".0").replace(".", ",")
	b.disabled = not ItemBox.can_pay(src, cost)
	b.add_theme_font_size_override("font_size", 17)
	b.focus_mode = FOCUS_NONE
	h.add_child(b)


## Dimmed background: items dragged here land on the ground.
class DropZone:
	extends ColorRect

	func _init() -> void:
		color = Color(0.02, 0.02, 0.03, 0.6)

	func _can_drop_data(_at: Vector2, d: Variant) -> bool:
		return d is Dictionary and d.has("box") and d.box == -1

	func _drop_data(_at: Vector2, d: Variant) -> void:
		Game.inst.me().inv.req_drop.rpc_id(1, d.i)
