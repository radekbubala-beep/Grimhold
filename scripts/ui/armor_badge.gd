class_name ArmorBadge
extends Control
## The armour a player wears, shown by the chest piece: its own icon (Items "icon", armor_0..armor_4) in its rarity colour.
## Armour is never shown on the body (skins stay free): this icon sits next to the health bar, in the team list and
## above the head of the other players (Nameplate).

var rarity := 0:
	set(r):
		rarity = r
		queue_redraw()
var _time := 0.0


static func make(px: float) -> ArmorBadge:
	var b := ArmorBadge.new()
	b.custom_minimum_size = Vector2(px, px)
	b.size = b.custom_minimum_size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Colour of a rarity: the item rarity colours, plain worn cloth without armour.
static func tint(r: int) -> Color:
	return Items.RARITY_COLORS[clampi(r, 0, 4)]


static func icon_of(r: int) -> String:
	return Items.DB["chest_%d" % clampi(r, 0, Items.TIERS - 1)].icon


func _process(delta: float) -> void:
	_time += delta
	if rarity >= 4:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var c := tint(rarity)
	var s := minf(size.x, size.y)
	var icon_r := r.grow(-s * 0.06)
	var lift := maxf(1.0, s * 0.035)
	# A drop shadow, so the icon reads over a bright sky or snow; legendary armour breathes a faint light.
	Icons.draw(self, icon_of(rarity), Rect2(icon_r.position + Vector2(lift, lift * 1.3), icon_r.size), Color(0, 0, 0, 0.75))
	var col := c if rarity > 0 else c.darkened(0.1)
	if rarity >= 4:
		col = col.lightened(0.12 * (0.5 + 0.5 * sin(_time * 2.0)))
	Icons.draw(self, icon_of(rarity), icon_r, col)
