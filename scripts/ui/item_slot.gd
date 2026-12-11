class_name ItemSlot
extends Control
## One inventory / chest slot with drag & drop. Right click = use, or transfer when a chest is open.

const PX := 72.0

var box_id := -1  ## -1 = own inventory, otherwise chest sid
var index := 0
var screen: InventoryScreen
var _hover := false


static func make(which: int, i: int, owner_screen: InventoryScreen) -> ItemSlot:
	var s := ItemSlot.new()
	s.box_id = which
	s.index = i
	s.screen = owner_screen
	s.custom_minimum_size = Vector2(PX, PX)
	return s


func _ready() -> void:
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw())


func data() -> Variant:
	var b := screen.box(box_id)
	return b.slots[index] if b and index < b.slots.size() else null


func _get_tooltip(_at: Vector2) -> String:
	var d: Variant = data()
	if d == null:
		return ""
	var it: Dictionary = Items.DB[d.id]
	var t: String = it.name
	if it.has("rarity"):
		t += "  (%s)" % Items.RARITY_NAMES[it.rarity]
	if it.get("desc", "") != "":
		t += "\n" + it.desc
	if it.kind not in ["mat", "tool"] and screen.chest < 0:
		t += "\nPrawy przycisk: " + ("użyj" if it.kind == "use" else "załóż")
	return t


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), data(), _hover)


static func paint(ci: Control, r: Rect2, d: Variant, hover := false) -> void:
	ci.draw_rect(r, UI.INK)
	var edge := UI.LINE
	if d != null:
		var it: Dictionary = Items.DB[d.id]
		if it.has("rarity"):
			edge = Items.RARITY_COLORS[it.rarity].darkened(0.2)
		Icons.draw(ci, it.icon, r.grow(-r.size.x * 0.18), it.color)
		if d.n > 1:
			var font := ci.get_theme_default_font()
			var t := str(int(d.n))
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var p := r.end - Vector2(w + 6, 7)
			ci.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color.BLACK)
			ci.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.BONE)
	ci.draw_rect(r, UI.EMBER if hover else edge, false, 2.0 if hover else 1.0)


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and data() != null:
		var inv := Game.inst.me().inv
		if screen.chest >= 0:
			inv.req_transfer.rpc_id(1, box_id, index, screen.chest if box_id < 0 else -1)
		elif box_id < 0:
			inv.req_use.rpc_id(1, index)
		accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	var d: Variant = data()
	if d == null:
		return null
	var ghost := IconRect.make(Items.DB[d.id].icon, 48, Items.DB[d.id].color)
	ghost.size = Vector2(48, 48)
	ghost.position = Vector2(-24, -24)
	var holder := Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	return {"box": box_id, "i": index}


func _can_drop_data(_at: Vector2, d: Variant) -> bool:
	return d is Dictionary and d.has("box")


func _drop_data(_at: Vector2, d: Variant) -> void:
	Game.inst.me().inv.req_move.rpc_id(1, d.box, d.i, box_id, index)
