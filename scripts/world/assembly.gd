extends RefCounted
## Only the visual changes. The authoritative body, door pivots and production
## queues are live from placement. Restore the original shared meshes at rest.

static var _cache := {}
static var _material: ShaderMaterial


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


## Hard edges duplicate vertices. Weld matching positions for connectivity
## only, retaining the original colours, shading and grain on every face.
static func moving_mesh(source: ArrayMesh) -> ArrayMesh:
	if _cache.has(source):
		return _cache[source]
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parent := PackedInt32Array()
	var weld := {}
	for i in vertices.size():
		parent.append(weld.get_or_add(vertices[i], i))
	for i in range(0, indices.size(), 3):
		var a := _root(parent, indices[i])
		parent[_root(parent, indices[i+1])] = a
		parent[_root(parent, indices[i+2])] = a
	var bounds := {}
	for i in vertices.size():
		var id := _root(parent, i)
		var box: AABB = bounds.get(id, AABB(vertices[i], Vector3.ZERO))
		bounds[id] = box.expand(vertices[i])
	var motion := {}
	var total := source.get_aabb()
	for id in bounds:
		var box: AABB = bounds[id]
		var center := box.get_center()
		var pos := (center - total.position) / total.size
		# Lay floors across the bay. Seat tall posts first, then courses
		# from bottom to top, finishing with braces, rope and pegs.
		var order := 0.1 + 0.66 * pos.y + 0.12 * pos.x
		if total.size.y < 0.4:
			order = 0.04 + 0.90 * pos.x
		elif box.size.y > total.size.y * 0.72:
			order = 0.12 * pos.x
		elif box.size.length() < 0.42:
			order = 0.77 + 0.16 * pos.y + 0.07 * pos.x
		elif absf(pos.z - 0.5) > 0.31 and total.size.z < 0.6:
			order = 0.64 + 0.23 * pos.y
		motion[id] = Vector4(center.x, center.y, center.z, 0.62 * order)
	var data := PackedFloat32Array()
	data.resize(vertices.size() * 4)
	for i in vertices.size():
		var value: Vector4 = motion[_root(parent, i)]
		for k in 4:
			data[4*i+k] = value[k]
	arrays[Mesh.ARRAY_CUSTOM0] = data
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://models/timber/assembly.gdshader")
	mesh.surface_set_material(0, _material)
	mesh.custom_aabb = total.grow(1.0)
	_cache[source] = mesh
	return mesh


static func play(vis: Node3D, part: String) -> void:
	var duration := 1.15 if part == "heart" else Parts.build_seconds(part)
	var tween := vis.create_tween().set_parallel()
	var meshes := vis.find_children("*", "MeshInstance3D", true, false)
	if part == "wall_stone":
		var wall: MeshInstance3D = meshes.pop_back()
		wall.hide()
		var stones := Node3D.new()
		vis.add_child(stones)
		var size := wall.mesh.get_aabb().size
		for row in 5:
			var start := -0.5
			for i in 3 + row % 2:
				var end := minf(0.5, start + (1.0/6.0 if i == 0 and row % 2 else 1.0/3.0))
				var block := Grey.box(stones, size * Vector3(end-start, 0.2, 1), size * Vector3((start+end)*0.5,(row+0.5)*0.2,0), wall.material_override)
				meshes.append(block)
				start = end
		tween.tween_callback(stones.queue_free).set_delay(duration)
		tween.tween_callback(wall.show).set_delay(duration)
	for i in meshes.size():
		var mi: MeshInstance3D = meshes[i]
		if Structure.TIMBER.has(part):
			var rest := mi.mesh
			mi.mesh = moving_mesh(rest)
			mi.set_instance_shader_parameter("assembly", 0.055)
			tween.tween_method(func(t: float) -> void:
				mi.set_instance_shader_parameter("assembly", t), 0.055, 1.0, duration)
			tween.tween_callback(func() -> void:
				mi.set_instance_shader_parameter("assembly", null)
				mi.mesh = rest
			).set_delay(duration)
		else:
			# A temporary parent keeps the heart's own animation running.
			var parent := mi.get_parent()
			var pivot := Node3D.new()
			parent.add_child(pivot)
			mi.reparent(pivot, false)
			var delay := duration * 0.60 * i / maxf(1, meshes.size()-1)
			var side := 1 if i % 2 else -1
			pivot.position = Vector3(0.28 * side, 0.55, 0.14)
			pivot.rotation.z = 0.12 * side
			pivot.hide()
			tween.tween_callback(pivot.show).set_delay(delay)
			tween.tween_property(pivot, "position", Vector3.ZERO, duration * 0.4).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(pivot, "rotation:z", 0.0, duration * 0.3).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_callback(func() -> void:
				mi.reparent(parent, false)
				pivot.queue_free()
			).set_delay(duration)
