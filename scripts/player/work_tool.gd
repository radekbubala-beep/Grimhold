extends RefCounted
## First person shaft, with constant radius at both palm sockets.
static func build(root: Node3D, tool: String) -> void:
	var r := ToolProps.grip(tool)
	var iron := Grey.flat(Color("535861"))
	var edge := Grey.flat(Color("aeb6ba"))
	var leather := Grey.flat(Color("492a20"))
	Grey.cyl(root, r, r, 0.94, Vector3.UP * 0.095, Grey.flat(Color("935632")), 10)
	for y: float in [-0.36, -0.345, -0.16, 0.128, 0.144, 0.16, 0.39, 0.405]:
		Grey.cyl(root, r + 0.003, r + 0.003, 0.014, Vector3.UP * y, leather, 10)
	Grey.cyl(root, 0.035, 0.027, 0.14, Vector3.UP * 0.49, iron)
	if tool == "pick":
		for side: float in [-1.0, 1.0]:
			var cheek := Grey.cyl(root, 0.027, 0.055, 0.19, Vector3(0, 0.50, side * 0.09), iron, 6)
			cheek.rotation.x = side * 1.68
			var tip := Grey.cyl(root, 0.002, 0.027, 0.115, Vector3(0, 0.473, side * 0.234), edge, 6)
			tip.rotation.x = side * 1.89
	else:
		var blade := Grey.cyl(root, 0.114, 0.058, 0.215, Vector3(0, 0.49, -0.077), iron, 8)
		blade.rotation.x = -PI / 2
		blade.scale.x = 0.24
		var bevel := Grey.cyl(root, 0.119, 0.114, 0.042, Vector3(0, 0.49, -0.205), edge, 8)
		bevel.rotation.x = -PI / 2
		bevel.scale.x = 0.20
