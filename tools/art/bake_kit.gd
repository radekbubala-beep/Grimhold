extends SceneTree
## Convert the interleaved triangles from kit.py to shared, indexed ArrayMeshes.
func _init() -> void:
	for file in DirAccess.get_files_at("res://build/kit"):
		if not file.ends_with(".bin") or file == "hammer_iron.bin":
			continue
		var data := FileAccess.get_file_as_bytes("res://build/kit/" + file).to_float32_array()
		var mesh := ArrayMesh.new()
		for metal in [false, true]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var count := 0
			for i in range(0, data.size(), 30):
				if (data[i+9] > 0) != metal:
					continue
				for j in [i, i+20, i+10]:
					st.set_normal(Vector3(data[j+3], data[j+4], data[j+5]))
					st.set_color(Color(data[j+6], data[j+7], data[j+8]))
					st.add_vertex(Vector3(data[j], data[j+1], data[j+2]))
				count += 1
			if count == 0:
				continue
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.roughness = 0.39 if metal else 0.88
			mat.metallic = 0.38 if metal else 0.0
			st.set_material(mat)
			st.index()
			st.commit(mesh)
		var path := "res://models/kit/" + file.get_basename() + ".res"
		if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	quit()
