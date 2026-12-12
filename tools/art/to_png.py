"""blender -b -P tools/art/to_png.py -- in.webp out.png : converts an image with Blender (no Pillow needed)."""
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
img = bpy.data.images.load(a[0])
img.file_format = "PNG"
img.filepath_raw = a[1]
img.save()
