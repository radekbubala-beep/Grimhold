class_name Icons
## Early equipment uses thumbnails from the same meshes as the hand rigs.
const KIT := {
	"axe": preload("res://models/kit/icon_axe.res"),
	"bow": preload("res://models/kit/icon_bow.res"),
	"green_bow": preload("res://models/kit/icon_green_bow.res"),
	"green_shield": preload("res://models/kit/icon_green_shield.res"),
	"green_staff": preload("res://models/kit/icon_green_staff.res"),
	"green_sword": preload("res://models/kit/icon_green_sword.res"),
	"hammer": preload("res://models/kit/icon_hammer.res"),
	"iron_axe": preload("res://models/kit/icon_iron_axe.res"),
	"iron_pick": preload("res://models/kit/icon_iron_pick.res"),
	"pick": preload("res://models/kit/icon_pick.res"),
	"shield": preload("res://models/kit/icon_shield.res"),
	"staff": preload("res://models/kit/icon_staff.res"),
	"sword": preload("res://models/kit/icon_sword.res"),
}



static func draw(ci: CanvasItem, icon: String, r: Rect2, c: Color) -> void:
	var s := minf(r.size.x, r.size.y)
	var o := r.position + (r.size - Vector2(s, s)) * 0.5
	if KIT.has(icon):
		var texture: Texture2D = KIT[icon]
		var size := texture.get_size() * (s / maxf(texture.get_width(), texture.get_height()))
		var tint := Color.WHITE if c.v > 0 else Color.BLACK
		tint.a = c.a
		ci.draw_texture_rect(texture, Rect2(r.get_center() - size * 0.5, size), false, tint)
		if icon.begins_with("iron_") or icon.begins_with("green_"):
			var p := o + Vector2(0.86, 0.86) * s
			ci.draw_circle(p, s * 0.115, Color(0.05, 0.10, 0.07, c.a))
			ci.draw_circle(p, s * 0.077, Color("91e498") * tint)
		return
	var dark := c.darkened(0.45)
	var w := maxf(1.5, s * 0.07)
	var at := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var pts := func(a: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, a.size(), 2):
			out.append(at.call(a[i], a[i + 1]))
		return out
	var poly := func(a: Array, col: Color = c) -> void: ci.draw_colored_polygon(pts.call(a), col)
	var line := func(a: Array, col: Color = c, k := 1.0) -> void: ci.draw_polyline(pts.call(a), col, w * k, true)
	var dot := func(x: float, y: float, rad: float, col: Color = c) -> void: ci.draw_circle(at.call(x, y), rad * s, col, true, -1.0, true)
	var arc := func(x: float, y: float, rad: float, a0: float, a1: float, col: Color = c, k := 1.0) -> void:
		ci.draw_arc(at.call(x, y), rad * s, deg_to_rad(a0), deg_to_rad(a1), 24, col, w * k, true)
	var shine := c.lightened(0.52)
	if icon.begins_with("kit_"):
		var keys := icon.split("_")
		var cls := keys[1]
		var piece := keys[2]
		var green := keys[3] == "1"
		var palette: Array = preload("res://scripts/player/outfit.gd").PALETTES[cls][int(green)]
		var fabric := Color(palette[0]).lightened(0.15) if c.v > 0 else c
		var seam := Color(palette[2]) if c.v > 0 else c
		var shade := fabric.darkened(0.52)
		match piece:
			"helm":
				if cls == "mage":
					poly.call([0.13,0.67, 0.42,0.12, 0.7,0.06, 0.62,0.21, 0.82,0.68], fabric)
					line.call([0.24,0.53, 0.51,0.59, 0.75,0.5], seam)
					poly.call([0.04,0.7, 0.5,0.62, 0.96,0.7, 0.84,0.83, 0.31,0.89, 0.08,0.82], shade)
				elif cls == "archer":
					poly.call([0.05,0.85, 0.21,0.58, 0.25,0.21, 0.55,0.05, 0.8,0.26, 0.78,0.57, 0.94,0.86, 0.5,0.95], fabric)
					poly.call([0.31,0.46, 0.53,0.25, 0.72,0.46, 0.57,0.79, 0.37,0.67], shade)
					line.call([0.26,0.47, 0.53,0.21, 0.75,0.43], seam, 0.65)
				else:
					draw(ci, "helm", r, fabric)
					arc.call(0.5,0.44,0.24,195,265,seam,0.6)
			"chest":
				if cls == "mage":
					poly.call([0.35,0.08, 0.5,0.2, 0.65,0.08, 0.9,0.25, 0.81,0.56, 0.66,0.51, 0.79,0.93, 0.21,0.93, 0.34,0.51, 0.19,0.56, 0.1,0.25], fabric)
					line.call([0.34,0.12, 0.52,0.43, 0.43,0.9], seam,0.65)
				else:
					draw(ci, "armor_3" if green and cls == "warrior" else "armor_1", r, fabric)
					if cls == "archer":
						line.call([0.7,0.16, 0.33,0.64], Color(palette[1]) if c.v > 0 else c,1.3)
					elif not green:
						for x in [0.34,0.46,0.58]:
							line.call([x,0.4,x+0.12,0.6],seam,0.42)
							line.call([x,0.6,x+0.12,0.4],shade,0.42)
				line.call([0.29,0.64,0.71,0.64], shade,1.1)
				dot.call(0.5,0.64,0.055,seam)
			"hands":
				draw(ci, "hands", r, fabric)
				line.call([0.28,0.78,0.71,0.78],seam,0.78)
				if cls == "archer":
					line.call([0.34,0.49,0.66,0.65,0.66,0.49,0.34,0.65],shade,0.54)
			"legs":
				draw(ci, "legs", r, fabric)
				for x in [0.33,0.67]:
					line.call([x-0.09,0.67,x+0.09,0.67],seam,0.74)
					if green:
						line.call([x,0.45,x,0.62],seam,1.2)
		if green:
			var y := 0.33 if piece == "chest" else (0.22 if piece == "legs" else 0.55)
			poly.call([0.5,y-0.12,0.6,y,0.5,y+0.12,0.4,y],seam)
			dot.call(0.5,y,0.052,c)
		return
	if icon.begins_with("green_"):
		draw(ci, icon.trim_prefix("green_"), r, c)
		return
	match icon:
		"cloth", "reinforced_cloth", "infused_cloth":
			for y in [0.24,0.08]:
				poly.call([0.09,y+0.26,0.51,y+0.04,0.92,y+0.23,0.91,y+0.4,0.48,y+0.66,0.09,y+0.49],dark)
				poly.call([0.09,y+0.26,0.51,y+0.04,0.92,y+0.23,0.47,y+0.49],c)
				line.call([0.12,y+0.4,0.45,y+0.58],shine,0.48)
			if icon == "reinforced_cloth":
				for x in [0.32,0.48]:
					line.call([x,0.25,x+0.34,0.43,x+0.34,0.7],Color("754a2b"),1.1)
			if icon == "infused_cloth":
				line.call([0.5,0.18,0.7,0.32,0.5,0.46,0.3,0.32,0.5,0.18],shine,0.7)
				dot.call(0.5,0.32,0.05,shine)
		"leather", "hardened_leather":
			poly.call([0.09,0.31,0.63,0.1,0.92,0.24,0.79,0.46,0.92,0.7,0.41,0.9,0.18,0.75],dark)
			poly.call([0.1,0.28,0.61,0.12,0.8,0.31,0.68,0.49,0.79,0.64,0.32,0.81],c)
			line.call([0.17,0.34,0.35,0.72,0.7,0.59],shine,0.48)
			if icon == "hardened_leather":
				line.call([0.27,0.22,0.53,0.83],dark,1.6)
				for y in [0.32,0.63]:
					dot.call(0.16+0.43*y,y,0.05,Color("efbb60"))
		"iron_bar":
			poly.call([0.06,0.53,0.53,0.22,0.85,0.25,0.95,0.5,0.46,0.84,0.06,0.77],dark)
			poly.call([0.06,0.53,0.53,0.22,0.85,0.25,0.39,0.57],shine)
			poly.call([0.39,0.57,0.85,0.25,0.95,0.5,0.46,0.84],c)
			line.call([0.55,0.54,0.66,0.46],shine,0.6)
		"magic_dust":
			poly.call([0.06,0.77,0.32,0.59,0.47,0.38,0.64,0.55,0.93,0.76,0.55,0.9,0.19,0.86],dark)
			poly.call([0.06,0.77,0.32,0.59,0.47,0.38,0.64,0.55,0.38,0.78],c)
			for pos in [Vector2(0.26,0.34),Vector2(0.66,0.21),Vector2(0.71,0.65)]:
				var x: float = pos.x
				var y: float = pos.y
				poly.call([x,y-0.15,x+0.036,y-0.036,x+0.11,y,x+0.036,y+0.036,x,y+0.15,x-0.036,y+0.036,x-0.11,y,x-0.036,y-0.036],shine)
		"log":
			poly.call([0.15, 0.62, 0.65, 0.22, 0.85, 0.42, 0.35, 0.82], dark)
			dot.call(0.25, 0.72, 0.14)
			dot.call(0.25, 0.72, 0.06, dark)
		"rawhide":
			poly.call([0.13,0.22, 0.27,0.08, 0.48,0.22, 0.72,0.08, 0.87,0.22, 0.71,0.42, 0.73,0.6,
				0.9,0.78, 0.71,0.92, 0.5,0.8, 0.29,0.92, 0.1,0.78, 0.27,0.6, 0.29,0.42])
			poly.call([0.27,0.2, 0.48,0.28, 0.73,0.2, 0.64,0.47, 0.74,0.78, 0.5,0.7, 0.25,0.78, 0.36,0.47], dark)
			line.call([0.49,0.36, 0.51,0.63], c, 0.54)
		"hardwood":
			poly.call([0.1,0.52, 0.62,0.17, 0.9,0.28, 0.9,0.55, 0.38,0.9, 0.1,0.79], dark)
			poly.call([0.1,0.52, 0.62,0.17, 0.9,0.28, 0.38,0.63], c.lightened(0.25))
			poly.call([0.1,0.52, 0.38,0.63, 0.38,0.9, 0.1,0.79])
			line.call([0.15,0.72, 0.22,0.66, 0.32,0.74], dark, 0.5)
			line.call([0.45,0.73, 0.84,0.46], c, 0.5)
		"resin":
			poly.call([0.51,0.06, 0.78,0.54, 0.76,0.73, 0.61,0.9, 0.36,0.87, 0.2,0.68, 0.24,0.47])
			poly.call([0.51,0.06, 0.78,0.54, 0.76,0.73, 0.61,0.9, 0.36,0.87, 0.59,0.67], Color("c96419"))
			line.call([0.34,0.63, 0.36,0.51, 0.45,0.37], Color("fff3b1"), 0.85)
		"charcoal":
			for x in [0.15, 0.42]:
				poly.call([x,0.68, x+0.07,0.32, x+0.31,0.17, x+0.43,0.37, x+0.33,0.79, x+0.1,0.84])
				line.call([x+0.12,0.63, x+0.23,0.51, x+0.22,0.31], dark)
		"rock":
			poly.call([0.12, 0.75, 0.22, 0.4, 0.5, 0.22, 0.78, 0.36, 0.88, 0.75])
			poly.call([0.5, 0.22, 0.78, 0.36, 0.88, 0.75, 0.55, 0.75], dark)
		"leaf":
			poly.call([0.2, 0.8, 0.25, 0.45, 0.5, 0.22, 0.82, 0.18, 0.78, 0.5, 0.55, 0.75])
			line.call([0.2, 0.8, 0.7, 0.3], dark)
		"ingot":
			poly.call([0.1, 0.72, 0.24, 0.42, 0.76, 0.42, 0.9, 0.72])
			poly.call([0.24, 0.42, 0.34, 0.3, 0.66, 0.3, 0.76, 0.42], dark)
		"crystal", "dawn_shard":
			poly.call([0.5, 0.1, 0.72, 0.4, 0.5, 0.9, 0.28, 0.4])
			poly.call([0.5, 0.1, 0.72, 0.4, 0.5, 0.9], dark)
		"flask":
			poly.call([0.42, 0.15, 0.58, 0.15, 0.58, 0.4, 0.8, 0.78, 0.7, 0.88, 0.3, 0.88, 0.2, 0.78, 0.42, 0.4], dark)
			poly.call([0.33, 0.58, 0.67, 0.58, 0.78, 0.78, 0.7, 0.86, 0.3, 0.86, 0.22, 0.78])
			line.call([0.36, 0.15, 0.64, 0.15])
		"sword":
			poly.call([0.86, 0.14, 0.84, 0.3, 0.42, 0.68, 0.32, 0.58, 0.7, 0.16])
			line.call([0.22, 0.52, 0.48, 0.78], dark, 1.3)
			line.call([0.34, 0.66, 0.16, 0.84], dark, 1.3)
		"bow":
			arc.call(0.3, 0.5, 0.42, -72, 72)
			line.call([0.43, 0.1, 0.43, 0.9], dark, 0.6)
			line.call([0.2, 0.5, 0.88, 0.5], c, 0.7)
			poly.call([0.94, 0.5, 0.8, 0.42, 0.8, 0.58])
		"staff":
			line.call([0.2, 0.9, 0.62, 0.36], dark, 1.3)
			dot.call(0.68, 0.28, 0.17)
			dot.call(0.68, 0.28, 0.07, Color.WHITE)
		"armor_0":  # Travelling clothes: a hooded cloak over a belted tunic.
			poly.call([0.5, 0.08, 0.66, 0.18, 0.7, 0.36, 0.88, 0.9, 0.12, 0.9, 0.3, 0.36, 0.34, 0.18], dark)
			dot.call(0.5, 0.27, 0.085, Color(0, 0, 0, 0.55))
			poly.call([0.41, 0.42, 0.59, 0.42, 0.65, 0.88, 0.35, 0.88])
			line.call([0.37, 0.63, 0.63, 0.63], dark, 1.1)
		"armor_1":  # Leather jerkin: laced V-neck, padded shoulders.
			poly.call([0.24, 0.22, 0.4, 0.16, 0.5, 0.36, 0.6, 0.16, 0.76, 0.22, 0.74, 0.88, 0.26, 0.88])
			poly.call([0.12, 0.34, 0.2, 0.2, 0.38, 0.16, 0.32, 0.36], dark)
			poly.call([0.88, 0.34, 0.8, 0.2, 0.62, 0.16, 0.68, 0.36], dark)
			for i in 3:
				var y := 0.44 + i * 0.13
				line.call([0.44, y, 0.56, y + 0.08], dark, 0.8)
				line.call([0.56, y, 0.44, y + 0.08], dark, 0.8)
		"armor_2":  # Chainmail shirt: short sleeves, rows of rings.
			poly.call([0.22, 0.2, 0.4, 0.14, 0.6, 0.14, 0.78, 0.2, 0.94, 0.5, 0.78, 0.55, 0.75, 0.9, 0.25, 0.9, 0.22, 0.55, 0.06, 0.5])
			dot.call(0.5, 0.15, 0.08, dark)
			for row in 6:
				for col in 5:
					var x := 0.32 + col * 0.09 + (0.045 if row % 2 == 1 else 0.0)
					if x < 0.72:
						dot.call(x, 0.3 + row * 0.1, 0.024, dark)
		"armor_3":  # Plate of the dusk: ridged breastplate, round pauldrons.
			poly.call([0.3, 0.22, 0.7, 0.22, 0.77, 0.5, 0.66, 0.88, 0.34, 0.88, 0.23, 0.5])
			poly.call([0.06, 0.44, 0.1, 0.26, 0.3, 0.18, 0.37, 0.34, 0.22, 0.46], dark)
			poly.call([0.94, 0.44, 0.9, 0.26, 0.7, 0.18, 0.63, 0.34, 0.78, 0.46], dark)
			line.call([0.5, 0.25, 0.5, 0.85], dark)
			line.call([0.3, 0.66, 0.7, 0.66], dark)
			arc.call(0.5, 0.42, 0.08, 100, 260, dark, 0.9)  # A sinking moon.
		"armor_4":  # Breastplate of the first guardian: broad pauldrons, a crown on the chest.
			poly.call([0.27, 0.2, 0.73, 0.2, 0.8, 0.5, 0.68, 0.9, 0.32, 0.9, 0.2, 0.5])
			poly.call([0.04, 0.46, 0.08, 0.24, 0.3, 0.14, 0.38, 0.34, 0.2, 0.5], dark)
			poly.call([0.96, 0.46, 0.92, 0.24, 0.7, 0.14, 0.62, 0.34, 0.8, 0.5], dark)
			poly.call([0.37, 0.54, 0.39, 0.36, 0.45, 0.45, 0.5, 0.32, 0.55, 0.45, 0.61, 0.36, 0.63, 0.54], dark)
			line.call([0.3, 0.72, 0.7, 0.72], dark)
		"helm":  # Rounded helm with a nasal and cheek guards.
			poly.call([0.2, 0.62, 0.21, 0.36, 0.32, 0.19, 0.5, 0.12, 0.68, 0.19, 0.79, 0.36, 0.8, 0.62])
			poly.call([0.2, 0.56, 0.4, 0.56, 0.38, 0.88, 0.24, 0.82], dark)
			poly.call([0.8, 0.56, 0.6, 0.56, 0.62, 0.88, 0.76, 0.82], dark)
			poly.call([0.46, 0.3, 0.54, 0.3, 0.54, 0.72, 0.46, 0.72], dark)
			line.call([0.22, 0.44, 0.78, 0.44], dark)
		"hands":  # Gauntlet: cuff, back of the hand, fingers, thumb.
			poly.call([0.28, 0.7, 0.72, 0.7, 0.75, 0.92, 0.25, 0.92], dark)
			poly.call([0.3, 0.72, 0.3, 0.42, 0.7, 0.42, 0.7, 0.72])
			for i in 4:
				var x := 0.35 + i * 0.1
				line.call([x, 0.44, x, 0.16 + absf(i - 1.5) * 0.05], c, 1.2)
			line.call([0.31, 0.62, 0.14, 0.42], c, 1.3)
		"legs":  # Trousers and boots.
			poly.call([0.26, 0.12, 0.74, 0.12, 0.8, 0.9, 0.56, 0.9, 0.5, 0.42, 0.44, 0.9, 0.2, 0.9])
			line.call([0.26, 0.21, 0.74, 0.21], dark, 1.2)
			line.call([0.24, 0.8, 0.44, 0.8], dark, 0.8)
			line.call([0.56, 0.8, 0.76, 0.8], dark, 0.8)
			poly.call([0.24, 0.68, 0.44, 0.68, 0.44, 0.94, 0.1, 0.94, 0.1, 0.84, 0.22, 0.8], dark)
			poly.call([0.56, 0.68, 0.76, 0.68, 0.78, 0.8, 0.9, 0.84, 0.9, 0.94, 0.56, 0.94], dark)
		"waraxe":  # Bearded battle axe with a spike behind.
			line.call([0.2, 0.9, 0.66, 0.14], dark, 1.4)
			poly.call([0.54, 0.3, 0.68, 0.12, 0.9, 0.22, 0.94, 0.58, 0.74, 0.64, 0.62, 0.46])
			poly.call([0.5, 0.36, 0.34, 0.3, 0.44, 0.44], dark)
		"greatsword":  # A long two-handed blade.
			poly.call([0.94, 0.04, 0.92, 0.14, 0.38, 0.68, 0.32, 0.62, 0.84, 0.06])
			line.call([0.16, 0.54, 0.46, 0.84], dark, 1.4)
			line.call([0.31, 0.69, 0.12, 0.88], dark, 1.5)
			dot.call(0.1, 0.9, 0.05, dark)
		"armor", "shield":
			poly.call([0.18, 0.18, 0.5, 0.1, 0.82, 0.18, 0.8, 0.55, 0.5, 0.9, 0.2, 0.55])
			poly.call([0.5, 0.1, 0.82, 0.18, 0.8, 0.55, 0.5, 0.9], dark)
		"axe":
			line.call([0.25, 0.88, 0.62, 0.2], dark, 1.4)
			poly.call([0.5, 0.2, 0.68, 0.12, 0.9, 0.34, 0.82, 0.56, 0.56, 0.4])
		"pick":
			line.call([0.28, 0.9, 0.6, 0.28], dark, 1.4)
			line.call([0.2, 0.3, 0.45, 0.17, 0.7, 0.24, 0.9, 0.5], c, 1.4)
		"hammer":
			line.call([0.3, 0.9, 0.55, 0.4], dark, 1.4)
			poly.call([0.3, 0.3, 0.42, 0.14, 0.86, 0.36, 0.74, 0.52])
		"charge":
			for i in 3:
				line.call([0.2 + i * 0.22, 0.25, 0.42 + i * 0.22, 0.5, 0.2 + i * 0.22, 0.75], c if i == 2 else dark)
		"whirl":
			arc.call(0.5, 0.5, 0.36, 0, 150)
			arc.call(0.5, 0.5, 0.36, 180, 330)
			arc.call(0.5, 0.5, 0.18, 60, 300, dark)
		"shout":
			poly.call([0.14, 0.4, 0.36, 0.4, 0.5, 0.24, 0.5, 0.76, 0.36, 0.6, 0.14, 0.6])
			arc.call(0.5, 0.5, 0.2, -45, 45)
			arc.call(0.5, 0.5, 0.36, -45, 45, dark)
		"slam":
			line.call([0.5, 0.1, 0.5, 0.55], c, 1.4)
			line.call([0.34, 0.4, 0.5, 0.58, 0.66, 0.4])
			line.call([0.1, 0.85, 0.3, 0.68, 0.45, 0.82, 0.6, 0.68, 0.75, 0.82, 0.9, 0.7], dark)
		"arrow":
			line.call([0.16, 0.84, 0.74, 0.26], dark, 1.2)
			poly.call([0.9, 0.1, 0.82, 0.38, 0.62, 0.18])
			line.call([0.1, 0.72, 0.28, 0.72, 0.28, 0.9], c)
		"multishot":
			for a: float in [-0.35, 0.0, 0.35]:
				line.call([0.5, 0.9, 0.5 + a, 0.16], c if a == 0.0 else dark)
				dot.call(0.5 + a, 0.16, 0.07)
		"flame":
			poly.call([0.5, 0.08, 0.72, 0.36, 0.78, 0.64, 0.64, 0.88, 0.36, 0.88, 0.22, 0.64, 0.34, 0.42, 0.44, 0.5])
			poly.call([0.5, 0.52, 0.62, 0.7, 0.56, 0.86, 0.44, 0.86, 0.38, 0.7], dark)
		"dash":
			line.call([0.46, 0.22, 0.2, 0.5, 0.46, 0.78])
			line.call([0.76, 0.22, 0.5, 0.5, 0.76, 0.78], dark)
		"trap":
			arc.call(0.5, 0.62, 0.34, 180, 360)
			for i in 4:
				var x := 0.26 + i * 0.16
				poly.call([x - 0.06, 0.66, x + 0.06, 0.66, x, 0.42])
			line.call([0.12, 0.7, 0.88, 0.7], dark)
		"frost":
			for i in 3:
				var d := Vector2.from_angle(i * PI / 3.0) * 0.38
				line.call([0.5 - d.x, 0.5 - d.y, 0.5 + d.x, 0.5 + d.y])
			dot.call(0.5, 0.5, 0.1, dark)
		"bolt":
			poly.call([0.6, 0.08, 0.24, 0.56, 0.46, 0.56, 0.36, 0.92, 0.78, 0.4, 0.54, 0.4])
		"heal":
			poly.call([0.4, 0.15, 0.6, 0.15, 0.6, 0.85, 0.4, 0.85])
			poly.call([0.15, 0.4, 0.85, 0.4, 0.85, 0.6, 0.15, 0.6])
		"meteor":
			dot.call(0.36, 0.64, 0.22)
			line.call([0.5, 0.42, 0.86, 0.1], dark)
			line.call([0.6, 0.56, 0.9, 0.3], dark)
			line.call([0.4, 0.34, 0.62, 0.12], dark)
		"floor":
			poly.call([0.5, 0.3, 0.92, 0.54, 0.5, 0.78, 0.08, 0.54])
		"wall":
			poly.call([0.16, 0.2, 0.84, 0.2, 0.84, 0.84, 0.16, 0.84], dark)
			for i in 3:
				line.call([0.16, 0.31 + i * 0.21, 0.84, 0.31 + i * 0.21], c, 1.6)
		"gate":
			poly.call([0.08, 0.14, 0.92, 0.14, 0.92, 0.88, 0.08, 0.88])
			line.call([0.5, 0.14, 0.5, 0.88], dark)
			for y: float in [0.3, 0.72]:
				line.call([0.08, y, 0.35, y], dark)
				line.call([0.65, y, 0.92, y], dark)
		"door":
			poly.call([0.14, 0.16, 0.86, 0.16, 0.86, 0.88, 0.14, 0.88], dark)
			poly.call([0.28, 0.3, 0.72, 0.3, 0.72, 0.88, 0.28, 0.88])
			dot.call(0.63, 0.6, 0.05, dark)
		"gable":
			poly.call([0.06,0.78, 0.92,0.22, 0.92,0.78])
			line.call([0.55,0.51, 0.55,0.78], dark)
		"half_wall":
			poly.call([0.1,0.36, 0.9,0.36, 0.9,0.8, 0.1,0.8])
			for x: float in [0.2,0.8]:
				line.call([x,0.36,x,0.8], dark)
		"battlement":
			poly.call([0.1,0.84, 0.1,0.2, 0.3,0.2, 0.3,0.46, 0.4,0.46, 0.4,0.2, 0.6,0.2, 0.6,0.46, 0.7,0.46, 0.7,0.2, 0.9,0.2, 0.9,0.84])
		"flat_roof", "roof", "spire":
			if icon == "spire":
				poly.call([0.06,0.69, 0.5,0.14, 0.94,0.69, 0.94,0.8, 0.06,0.8])
			else:
				var high := 0.21 if icon == "roof" else 0.61
				poly.call([0.08,0.61, 0.92,high, 0.92,high+0.16, 0.08,0.77])
		"ladder":
			for x: float in [0.3, 0.7]:
				line.call([x,0.1,x,0.9], c, 1.5)
			for i in 4:
				line.call([0.3,0.2+i*0.2,0.7,0.2+i*0.2])
		"pillar":
			line.call([0.5,0.9,0.5,0.1], c, 2.0)
			line.call([0.12,0.14,0.5,0.5,0.88,0.14])
		"stairs":
			poly.call([0.1, 0.86, 0.1, 0.68, 0.36, 0.68, 0.36, 0.48, 0.62, 0.48, 0.62, 0.28, 0.9, 0.28, 0.9, 0.86])
		"spikes":
			for i in 3:
				var x := 0.2 + i * 0.3
				poly.call([x - 0.1, 0.8, x + 0.1, 0.8, x + 0.04, 0.18])
			line.call([0.08, 0.72, 0.92, 0.72], dark)
		"torch":
			line.call([0.5, 0.9, 0.5, 0.45], dark, 1.5)
			poly.call([0.5, 0.08, 0.66, 0.34, 0.5, 0.5, 0.34, 0.34])
		"chest":
			poly.call([0.12, 0.42, 0.88, 0.42, 0.88, 0.82, 0.12, 0.82])
			poly.call([0.18, 0.2, 0.82, 0.2, 0.88, 0.4, 0.12, 0.4], dark)
			dot.call(0.5, 0.5, 0.06, dark)
		"kiln":
			poly.call([0.1,0.89, 0.13,0.44, 0.32,0.25, 0.32,0.08, 0.68,0.08, 0.68,0.25, 0.87,0.44, 0.9,0.89])
			dot.call(0.5, 0.64, 0.21, dark)
			poly.call([0.36,0.78, 0.53,0.45, 0.64,0.78], Color("ffac4a"))
		"loom":
			for x in [0.15,0.85]:
				line.call([x,0.08, x,0.93], c, 1.5)
			for y in [0.22,0.76]:
				line.call([0.05,y, 0.95,y], dark, 1.5)
			for i in 5:
				var x := 0.3 + i * 0.1
				line.call([x,0.2, x,0.85], c, 0.65)
		"workbench":
			poly.call([0.08, 0.36, 0.92, 0.36, 0.92, 0.5, 0.08, 0.5])
			line.call([0.2, 0.5, 0.2, 0.86], dark, 1.3)
			line.call([0.8, 0.5, 0.8, 0.86], dark, 1.3)
		"forge":
			poly.call([0.12, 0.34, 0.9, 0.34, 0.66, 0.5, 0.6, 0.66, 0.72, 0.84, 0.3, 0.84, 0.42, 0.66, 0.36, 0.5])
		"turret":
			poly.call([0.36, 0.5, 0.64, 0.5, 0.74, 0.9, 0.26, 0.9], dark)
			poly.call([0.5, 0.06, 0.66, 0.26, 0.5, 0.46, 0.34, 0.26])
		"heart":
			poly.call([0.5, 0.06, 0.74, 0.38, 0.5, 0.7, 0.26, 0.38])
			poly.call([0.5, 0.06, 0.74, 0.38, 0.5, 0.7], dark)
			line.call([0.22, 0.86, 0.78, 0.86], dark, 1.4)
		"lock":
			arc.call(0.5, 0.42, 0.2, 180, 360, dark, 1.3)
			poly.call([0.22, 0.44, 0.78, 0.44, 0.78, 0.86, 0.22, 0.86])
			dot.call(0.5, 0.62, 0.07, dark)
		"skull":
			dot.call(0.5, 0.42, 0.34)
			poly.call([0.32, 0.6, 0.68, 0.6, 0.66, 0.9, 0.34, 0.9])
			dot.call(0.37, 0.45, 0.09, dark)
			dot.call(0.63, 0.45, 0.09, dark)
			line.call([0.5, 0.72, 0.5, 0.9], dark, 0.7)
		"blood":
			poly.call([0.5, 0.06, 0.74, 0.52, 0.26, 0.52])
			dot.call(0.5, 0.62, 0.27)
			arc.call(0.5, 0.62, 0.16, 20, 110, dark)
		"target":
			arc.call(0.5, 0.5, 0.3, 0, 360)
			dot.call(0.5, 0.5, 0.09)
			for i in 4:
				var d := Vector2.from_angle(i * PI / 2.0)
				line.call([0.5 + d.x * 0.22, 0.5 + d.y * 0.22, 0.5 + d.x * 0.44, 0.5 + d.y * 0.44], dark)
		"pierce":
			line.call([0.06, 0.5, 0.8, 0.5])
			poly.call([0.96, 0.5, 0.78, 0.38, 0.78, 0.62])
			arc.call(0.3, 0.5, 0.2, -70, 70, dark)
			arc.call(0.48, 0.5, 0.2, -70, 70, dark)
		"blizzard":
			for p: Array in [[0.3, 0.32, 0.2], [0.7, 0.42, 0.16], [0.44, 0.74, 0.18]]:
				for i in 3:
					var d: Vector2 = Vector2.from_angle(i * PI / 3.0) * float(p[2])
					line.call([p[0] - d.x, p[1] - d.y, p[0] + d.x, p[1] + d.y], c, 0.7)
			line.call([0.68, 0.86, 0.92, 0.68], dark)
			line.call([0.06, 0.6, 0.24, 0.5], dark)
		"icetomb":
			poly.call([0.5, 0.06, 0.8, 0.26, 0.8, 0.74, 0.5, 0.94, 0.2, 0.74, 0.2, 0.26], dark)
			dot.call(0.5, 0.38, 0.11)
			poly.call([0.36, 0.76, 0.4, 0.52, 0.6, 0.52, 0.64, 0.76])
			line.call([0.5, 0.06, 0.8, 0.26, 0.8, 0.74, 0.5, 0.94, 0.2, 0.74, 0.2, 0.26, 0.5, 0.06], c, 0.6)
		"barrier":
			arc.call(0.5, 0.62, 0.4, 180, 360)
			arc.call(0.5, 0.62, 0.26, 180, 360, dark)
			line.call([0.08, 0.66, 0.92, 0.66])
			dot.call(0.5, 0.56, 0.08)
		"slit":
			poly.call([0.16, 0.18, 0.84, 0.18, 0.84, 0.36, 0.16, 0.36])
			poly.call([0.16, 0.5, 0.84, 0.5, 0.84, 0.86, 0.16, 0.86])
			poly.call([0.16, 0.36, 0.28, 0.36, 0.28, 0.5, 0.16, 0.5], dark)
			poly.call([0.72, 0.36, 0.84, 0.36, 0.84, 0.5, 0.72, 0.5], dark)
		"tar":
			poly.call([0.06, 0.66, 0.3, 0.48, 0.74, 0.5, 0.94, 0.68, 0.7, 0.86, 0.26, 0.84], dark)
			dot.call(0.38, 0.62, 0.1)
			dot.call(0.62, 0.7, 0.07)
			dot.call(0.5, 0.28, 0.06)
		"bell":
			poly.call([0.42, 0.14, 0.58, 0.14, 0.7, 0.34, 0.74, 0.62, 0.86, 0.74, 0.14, 0.74, 0.26, 0.62, 0.3, 0.34])
			dot.call(0.5, 0.82, 0.09, dark)
		"ballista":
			line.call([0.5, 0.06, 0.5, 0.92], c, 1.3)
			line.call([0.1, 0.5, 0.26, 0.3, 0.5, 0.26, 0.74, 0.3, 0.9, 0.5], c, 1.3)
			line.call([0.1, 0.5, 0.5, 0.66, 0.9, 0.5], dark, 0.7)
		"bomb":
			dot.call(0.44, 0.62, 0.28)
			line.call([0.6, 0.42, 0.74, 0.26], dark, 1.3)
			dot.call(0.8, 0.2, 0.09, dark)
		"hook":
			line.call([0.5, 0.06, 0.5, 0.6], dark, 1.2)
			arc.call(0.5, 0.6, 0.28, 0, 180, c, 1.3)
			poly.call([0.14, 0.64, 0.3, 0.64, 0.22, 0.46])
			poly.call([0.7, 0.64, 0.86, 0.64, 0.78, 0.46])
		"recall":
			arc.call(0.5, 0.5, 0.36, -60, 210)
			poly.call([0.1, 0.4, 0.34, 0.36, 0.2, 0.18])
			dot.call(0.5, 0.5, 0.13, dark)
		"feather":
			poly.call([0.2, 0.82, 0.24, 0.5, 0.48, 0.2, 0.84, 0.1, 0.8, 0.42, 0.56, 0.68])
			line.call([0.12, 0.92, 0.7, 0.26], dark)
		"shrine":
			poly.call([0.14, 0.72, 0.86, 0.72, 0.86, 0.88, 0.14, 0.88], dark)
			poly.call([0.28, 0.72, 0.28, 0.36, 0.5, 0.1, 0.72, 0.36, 0.72, 0.72], dark)
			poly.call([0.45, 0.32, 0.55, 0.32, 0.55, 0.62, 0.45, 0.62])
			poly.call([0.35, 0.42, 0.65, 0.42, 0.65, 0.52, 0.35, 0.52])
		"portal":
			arc.call(0.5, 0.5, 0.38, 0, 360)
			arc.call(0.5, 0.5, 0.24, 20, 200, dark)
			arc.call(0.5, 0.5, 0.24, 220, 340, dark)
			dot.call(0.5, 0.5, 0.09)
		_:
			dot.call(0.5, 0.5, 0.3)
