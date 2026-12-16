extends Node3D
## Both views share the same flexing limbs. All distances are in the grip's frame.
const REST := Vector3(-0.041, 0.103, 0.0)
const BRACE := 0.174
const DRAW := 0.45
const LENGTH := 0.78
const SEGMENTS := 6
var limbs: Array[Node3D] = []
var strings: Array[Node3D] = []
var arrow := Node3D.new()
var shaft := Grey.flat_unique(Color("c89c64"))
var nock := Vector3.ZERO
var lower := Vector3.ZERO
var flash := 0.0
var _recurve := false


func build(green := false) -> void:
	const Kit = preload("res://scripts/player/work_tool.gd")
	_recurve = green
	Kit.build(self, "bow", green)
	var cord := Grey.flat(Color("ded2af") if green else Color("cda76d"))
	for side in 2:
		for j in SEGMENTS:
			limbs.append(Kit.build(self, "limb%d" % j, green))
		strings.append(Grey.cyl(self, 0.00165, 0.00165, 1.0, Vector3.ZERO, cord, 5))
	add_child(arrow)
	fletch(arrow, shaft, green)
	shaft.emission_enabled = true
	shaft.emission = Color.WHITE
	pose(0.0, false, 0.0)


static func fletch(parent: Node3D, wood: Material, green := false) -> void:
	var rod := Grey.cyl(parent, 0.007, 0.007, LENGTH - 0.055, Vector3.FORWARD * 0.36, wood, 7)
	rod.rotation.x = -PI * 0.5
	var tip := Grey.cyl(parent, 0.0, 0.023, 0.069, Vector3.FORWARD * (LENGTH - 0.034), Grey.flat(Color("c4d5e0") if green else Color("706875")), 4)
	tip.rotation.x = -PI * 0.5
	for i in 3:
		var vane := Grey.box(parent, Vector3(0.003, 0.017, 0.08), Vector3.ZERO, Grey.flat(Color("9a4832")))
		vane.rotation.z = i * TAU / 3.0
		vane.position = vane.basis.y * 0.013 + Vector3.FORWARD * 0.079


func _link(part: Node3D, a: Vector3, b: Vector3, overlap := 0.0) -> void:
	part.position = (a + b) * 0.5
	part.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())).scaled_local(Vector3(1, a.distance_to(b) + overlap, 1))


func _point(side: float, u: float, draw: float) -> Vector3:
	var curve := u * u
	var bend := 0.045 * sin(PI * pow(u, 3)) if _recurve else side * 0.019 * sin(u * TAU)
	return Vector3(0, side * (0.079 + 0.54 * u - 0.063 * draw * curve), curve * (BRACE + 0.117 * draw) + bend)


func pose(draw: float, loaded: bool, delta: float, anchor := Vector3.ZERO, reload_offset := Vector3.ZERO, seated := 1.0) -> void:
	flash = maxf(0.0, flash - delta)
	shaft.emission_energy_multiplier = 1.65 * smoothstep(0.0, 0.13, flash)
	nock = REST + Vector3.BACK * (BRACE + DRAW * draw)
	if anchor != Vector3.ZERO:
		nock = anchor
	elif not loaded:
		nock.x = 0.0
	for i in 2:
		var side := 2.0 * i - 1.0
		var prev := _point(side, 0, draw)
		for j in SEGMENTS:
			var tip := _point(side, float(j + 1) / SEGMENTS, draw)
			_link(limbs[i * SEGMENTS + j], prev, tip, 0.006)
			prev = tip
		_link(strings[i], prev, Vector3(nock.x * seated, nock.y, nock.z))
		if i == 0:
			lower = prev
	arrow.visible = loaded
	arrow.position = nock + reload_offset
	var direction := REST - nock
	arrow.basis = Basis.looking_at(direction, Vector3.UP) if loaded and direction.z < -0.01 else Basis.IDENTITY


func finger_point() -> Vector3:
	# Leave the thumb and the fletching on opposite sides of the nock.
	return nock + (lower - nock).normalized() * 0.064
