"""blender -b -P tools/art/sheet.py -- <dir> <view> <out.png>
Contact sheet: rows Blender / Tripo, columns lowpoly / heroic / grim, on a dark backdrop (no Pillow needed)."""
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
d, view, out = a[0], a[1], a[2]
rows = [["%s_%s" % (s, view) for s in ("lowpoly", "heroic", "grim")],
	["tripo_%s_%s" % (s, view) for s in ("lowpoly", "heroic", "grim")]]
tiles = []
for row in rows:
	line = []
	for name in row:
		img = bpy.data.images.load("%s/%s.png" % (d, name))
		w, h = img.size
		px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::2, ::2]
		# Vertical gradient backdrop, lighter in the middle where the model stands.
		hh, ww = px.shape[:2]
		y = np.linspace(0, 1, hh)[:, None, None]
		bg = np.concatenate([0.03 + 0.05 * y, 0.035 + 0.055 * y, 0.05 + 0.07 * y, np.ones_like(y)], axis=2) * np.ones((1, ww, 1))
		al = px[:, :, 3:4]
		line.append(px * al + bg * (1 - al) if False else np.concatenate([px[:, :, :3] + bg[:, :, :3] * (1 - al), np.ones_like(al)], axis=2))
	tiles.append(np.concatenate(line, axis=1))
sheet = np.concatenate(tiles, axis=0)
gap = 6
h, w = sheet.shape[:2]
th, tw = h // 2, w // 3
for i in (1, 2):
	sheet[:, i * tw - gap // 2:i * tw + gap // 2] = (0.6, 0.35, 0.15, 1)
sheet[th - gap // 2:th + gap // 2] = (0.6, 0.35, 0.15, 1)
o = bpy.data.images.new("sheet", w, h)
o.pixels[:] = sheet.ravel()
o.filepath_raw = out
o.file_format = "PNG"
o.save()
