class_name IconRect
extends Control
## Shows one vector icon.

var icon := "":
	set(v):
		icon = v
		queue_redraw()
var tint := UI.BONE:
	set(v):
		tint = v
		queue_redraw()


static func make(name_of_icon: String, px: float, color: Color) -> IconRect:
	var i := IconRect.new()
	i.icon = name_of_icon
	i.tint = color
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	if icon != "":
		Icons.draw(self, icon, Rect2(Vector2.ZERO, size), tint)
