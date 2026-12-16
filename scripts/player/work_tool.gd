extends RefCounted
## Both the hand rigs and animated bow use the same local-space meshes.
const PATH := "res://models/kit/%s_%s.res"
static var _meshes := {}


static func has_mesh(tool: String) -> bool:
	return ResourceLoader.exists(PATH % [tool, "raw"])


static func build(root: Node3D, tool: String, green := false) -> MeshInstance3D:
	var path := PATH % [tool, "iron" if green and tool != "hammer" else "raw"]
	if not _meshes.has(path):
		_meshes[path] = load(path)
	var part := MeshInstance3D.new()
	part.mesh = _meshes[path]
	root.add_child(part)
	return part
