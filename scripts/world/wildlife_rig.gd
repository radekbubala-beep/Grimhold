extends Skeleton3D
## Poses are transforms from bind space. Independent bones let us plant the
## feet while the chest rises, and counter-rotate the muzzle when grazing.
const Shape := preload("res://scripts/world/wildlife_mesh.gd")
var boar := false
var clock := 0.0
var stride := 0.0
var _feed := 0.0
var _alert := 0.0
var _motion := 0.0
var _pace := 0.0


func build(is_boar: bool, phase: float) -> void:
	boar = is_boar
	clock = phase
	stride = phase
	var skin := Skin.new()
	for i in Shape.BONES:
		add_bone("joint%d" % i)
		skin.add_bind(i, Transform3D.IDENTITY)
	var surface := MeshInstance3D.new()
	surface.mesh = Shape.model(boar)
	surface.skin = skin
	surface.skeleton = NodePath("..")
	surface.custom_aabb = AABB(Vector3(-1.25, -0.2, -0.7), Vector3(3.0, 2.85, 1.4))
	add_child(surface)


func _pivot(point: Vector3, rot: Basis) -> Transform3D:
	return Transform3D(rot, point - rot * point)


func animate(delta: float, speed: float, feeding: bool, alert: bool) -> void:
	clock += delta
	var t := clock
	_feed = move_toward(_feed, float(feeding), delta * (3.4 if alert else 0.96))
	_alert = move_toward(_alert, float(alert), delta * 4.5)
	var dip := smoothstep(0.0, 1.0, _feed)
	_motion = move_toward(_motion, minf(speed * 2.0, 1.0), delta * 6.0)
	_pace = move_toward(_pace, smoothstep(1.0, 4.2, speed), delta * 3.3)
	var span := lerpf(0.61 if boar else 0.86, 1.48 if boar else 2.45, _pace)
	stride = fposmod(stride + speed * delta / span, 1.0)
	var bounce := -cos(stride * 2.0 * TAU) * _motion * (0.012 + _pace * 0.032)
	var lift := bounce + 0.007 * sin(t * 2.9) - 0.048 * dip
	var body := Transform3D(Basis(Vector3.BACK, -dip * 0.044 + bounce * 0.48), Vector3.UP * lift)
	set_bone_pose(Shape.BODY, body)
	var nod := 0.035 * sin(t * 1.95) + dip * (0.032 * sin(t * 5.2) + 0.022 * sin(t * 8.9))
	var scan := (0.11 * sin(t * 1.26) + 0.075 * sin(t * 0.58)) * (1.0 - _motion)
	var neck := body
	if not boar:
		var angle := -2.02 * dip - _pace * 0.36 + nod + 0.09 * _alert
		neck *= _pivot(Vector3(0.39, 1.0, 0), Basis(Vector3.UP, scan) * Basis(Vector3.BACK, angle))
	set_bone_pose(Shape.NECK, neck)
	var head_point := Vector3(0.43, 0.68, 0) if boar else Vector3(0.70, 1.54, 0)
	var tilt := (-0.535 * dip if boar else 1.27 * dip + 0.24 * _pace) + nod + 0.105 * _alert
	var skull := neck * _pivot(head_point, Basis(Vector3.UP, scan) * Basis(Vector3.BACK, tilt))
	set_bone_pose(Shape.HEAD, skull)
	for i in 2:
		var s := -1 if i == 0 else 1
		var ear := Vector3(0.551, 0.814, 0.142 * s) if boar else Vector3(0.66, 1.585, 0.079 * s)
		var flick := pow(maxf(0.0, sin(t * 2.67 + i * 0.97)), 24.0) * sin(t * 19.0)
		set_bone_pose(Shape.LEFT_EAR + i, skull * _pivot(ear, Basis(Vector3.UP, s * (0.42 * flick - 0.25 * _pace))))
	var tail := Vector3(-0.53, 0.79, 0) if boar else Vector3(-0.59, 1.14, 0)
	var swish := 0.32 * sin(t * 4.1) * (0.6 + 0.4 * cos(t * 1.7))
	set_bone_pose(Shape.TAIL, body * _pivot(tail, Basis(Vector3.RIGHT, swish) * Basis(Vector3.BACK, -0.82 * _pace)))
	for i in 4:
		_step(i, body, span)


func _step(i: int, body: Transform3D, span: float) -> void:
	var fore := i < 2
	var phase := fposmod(stride + 0.5 * (i % 2) + (0.0 if fore else lerpf(0.26, 0.5, _pace)), 1.0)
	var contact := lerpf(0.59, 0.31, _pace)
	var swing := maxf(0.0, (phase - contact) / (1.0 - contact))
	var arc := sin(swing * PI) * _motion
	var travel := smoothstep(0.0, 1.0, swing) if swing > 0 else 1.0 - phase / contact
	var a := Shape.hip(boar, i)
	var b := Shape.knee(boar, i)
	var c := Shape.ankle(boar, i)
	var hip := body * a
	var foot := c + Vector3((travel - 0.5) * span * contact * _motion, arc * (0.082 + 0.103 * _pace), 0)
	# Solve the two bone chain in the sagittal plane, bending the hocks backwards.
	var axis := foot - hip
	var length := axis.length()
	var along := (length * length + a.distance_squared_to(b) - b.distance_squared_to(c)) / (2.0 * length)
	var offset := sqrt(maxf(0.0, a.distance_squared_to(b) - along * along))
	var joint := hip + axis.normalized() * along + Vector3(-axis.y, axis.x, 0).normalized() * offset * (1 if fore else -1)
	var bone := Shape.LEGS + 3 * i
	_link(bone, a, b, hip, joint)
	_link(bone + 1, b, c, joint, foot)
	set_bone_pose(bone + 2, Transform3D(Basis.IDENTITY, foot - c) * _pivot(c, Basis(Vector3.BACK, -arc * 0.44)))


func _link(bone: int, a: Vector3, b: Vector3, start: Vector3, end: Vector3) -> void:
	var rot := Basis(Quaternion((b - a).normalized(), (end - start).normalized()))
	set_bone_pose(bone, Transform3D(rot, start - rot * a))
