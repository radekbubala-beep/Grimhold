class_name Nameplate
extends Node3D
## Nick above another player's head, and the armour badge above it (hidden without armour).

const HEIGHT := 2.35

var label := Label3D.new()
var badge := Sprite3D.new()
var digit := Label3D.new()
var rarity := -1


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
	n.badge.texture = ArmorBadge.texture()
	n.badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.badge.pixel_size = 0.0044
	n.badge.position.y = HEIGHT + 0.27
	n.badge.no_depth_test = false
	n.add_child(n.badge)
	n.digit.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.digit.pixel_size = 0.003
	n.digit.font_size = 52
	n.digit.outline_size = 8
	n.digit.position.y = HEIGHT + 0.28
	n.digit.render_priority = 1
	n.digit.outline_render_priority = 0
	n.add_child(n.digit)
	n.set_armor(0)
	return n


func set_armor(r: int) -> void:
	if r == rarity:
		return
	rarity = r
	badge.visible = r > 0
	digit.visible = r > 0
	var c := ArmorBadge.tint(r)
	badge.modulate = c
	digit.text = str(r)
	digit.modulate = c.lightened(0.55)
