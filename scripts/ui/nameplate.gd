class_name Nameplate
extends Node3D
## Nick above another player's head, and the icon of the armour worn above it (hidden without armour).
## The icon is the same ArmorBadge as in the HUD, drawn once into a small viewport whenever the armour changes.

const HEIGHT := 2.35
const PX := 96

var label := Label3D.new()
var badge := Sprite3D.new()
var rarity := -1
var _view := SubViewport.new()
var _icon := ArmorBadge.make(PX)


static func make(nick: String, c: Color) -> Nameplate:
	var n := Nameplate.new()
	n.name = "Nameplate"
	n.label.text = nick
	n.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.label.pixel_size = 0.004
	n.label.font_size = 44
	n.label.outline_size = 10
	n.label.modulate = c.lightened(0.35)
	n.label.position.y = HEIGHT
	n.add_child(n.label)
	n._view.size = Vector2i(PX, PX)
	n._view.transparent_bg = true
	n._view.disable_3d = true
	n._view.render_target_update_mode = SubViewport.UPDATE_ONCE
	n._view.add_child(n._icon)
	n.add_child(n._view)
	n.badge.texture = n._view.get_texture()
	n.badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.badge.pixel_size = 0.0034
	n.badge.position.y = HEIGHT + 0.27
	n.add_child(n.badge)
	n.set_armor(0)
	return n


func set_armor(r: int) -> void:
	if r == rarity:
		return
	rarity = r
	badge.visible = r > 0
	_icon.rarity = r
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
