class_name ViewModel
extends Node3D
## First-person hands made of primitives. Pure presentation.

var player: Player
var _right := Node3D.new()
var _left := Node3D.new()
var _arrow: Node3D
var _swing := 1.0  ## 0..1 progress, 1 = idle
var _raise := 0.0  ## 0..1 equip animation
var _tool := "weapon"
var _bob := 0.0


func _ready() -> void:
	add_child(_right)
	add_child(_left)
	_right.scale = Vector3.ONE * 0.8
	_left.scale = Vector3.ONE * 0.8
	show_tool("weapon")


func held() -> String:
	return _tool


func swing() -> void:
	_swing = 0.0


func show_tool(t: String) -> void:
	if t == "weapon" and player.inv.weapon == "":
		t = "fists"
	_tool = t
	_raise = 0.0
	for side: Node3D in [_right, _left]:
		for c in side.get_children():
			c.queue_free()
	_arrow = null
	var wood := Grey.flat(Color("6e5a42"))
	var metal := Grey.flat(Color("aab0b6"))
	match t:
		"axe":
			_stick(wood)
			Grey.box(_right, Vector3(0.04, 0.16, 0.2), Vector3(0, 0.36, -0.1), metal)
		"pick":
			_stick(wood)
			Grey.box(_right, Vector3(0.04, 0.06, 0.5), Vector3(0, 0.38, 0), metal)
		"hammer":
			_stick(wood)
			Grey.box(_right, Vector3(0.12, 0.13, 0.26), Vector3(0, 0.36, 0), Grey.flat(Color("7d7365")))
		"fists":
			for side: Node3D in [_right, _left]:
				Grey.box(side, Vector3(0.1, 0.1, 0.3), Vector3(0, 0, 0.12), Grey.flat(player.info().color.darkened(0.35)))
				Grey.box(side, Vector3(0.12, 0.12, 0.13), Vector3(0, 0, -0.08), Grey.flat(Color("c9a98a")))
		"weapon":
			match player.cls:
				"warrior":
					Grey.box(_right, Vector3(0.05, 0.75, 0.02), Vector3(0, 0.5, 0), metal)
					Grey.box(_right, Vector3(0.22, 0.04, 0.05), Vector3(0, 0.12, 0), wood)
					Grey.cyl(_right, 0.025, 0.025, 0.2, Vector3.ZERO, wood)
					Grey.box(_left, Vector3(0.38, 0.5, 0.05), Vector3.ZERO, Grey.flat(player.info().color.darkened(0.45)))
					Grey.ball(_left, 0.07, Vector3.ZERO, metal)
				"archer":
					for i in 7:
						var a := (i - 3) * 0.3
						var seg := Grey.box(_left, Vector3(0.024, 0.19, 0.03), Vector3(0, sin(a) * 0.62, -cos(a) * 0.3 + 0.3), wood)
						seg.rotation.x = a
					_arrow = Node3D.new()
					_left.add_child(_arrow)
					Grey.box(_arrow, Vector3(0.015, 0.015, 0.75), Vector3(0, 0, 0), Grey.flat(Color("d8ccb0")))
					Grey.box(_arrow, Vector3(0.04, 0.04, 0.06), Vector3(0, 0, -0.38), metal)
				"mage":
					Grey.cyl(_right, 0.02, 0.025, 1.1, Vector3(0, 0.1, 0), wood)
					Grey.ball(_right, 0.075, Vector3(0, 0.7, 0), Grey.flat(player.info().color, 2.5))


func _stick(wood: Material) -> void:
	Grey.cyl(_right, 0.025, 0.03, 0.7, Vector3(0, 0.1, 0), wood)


func _process(delta: float) -> void:
	_swing = minf(1.0, _swing + delta / 0.38)
	_raise = minf(1.0, _raise + delta / 0.22)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_bob += delta * speed * 1.7
	var sway := Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.014, 0) * clampf(speed / 4.0, 0.0, 1.0)
	var s := sin(_swing * PI)  # out and back
	_right.position = Vector3(0.36, -0.36 - (1.0 - _raise) * 0.4, -0.62) + sway + Vector3(-0.22, 0.12, -0.15) * s
	_right.rotation = Vector3(-0.35 - s * 1.35, -0.15, -0.12 + s * 0.5)
	_left.position = Vector3(-0.4, -0.4 - (1.0 - _raise) * 0.4, -0.65) + sway
	_left.rotation = Vector3(0, 0.25, 0)
	if _tool == "fists":
		_right.position = Vector3(0.36, -0.36 - (1.0 - _raise) * 0.4, -0.62) + sway + Vector3(-0.24, 0.14, -0.3) * s
		_right.rotation = Vector3(0.25 - s * 0.2, 0.25, 0)
		_left.rotation = Vector3(0.25, -0.25, 0)
		return
	if player.cls == "warrior":
		_left.position += Vector3(-0.14, -0.1, 0)
	if _tool != "weapon":
		return
	match player.cls:
		"warrior":
			if player.blocking:
				_left.position = Vector3(-0.1, -0.17, -0.5)
				_left.rotation = Vector3(0, 0.0, 0.08)
		"archer":
			var c := player.act.charge
			_left.position = Vector3(-0.22, -0.22 - (1.0 - _raise) * 0.4, -0.7).lerp(Vector3(-0.08, -0.14, -0.62), c) + sway
			_left.rotation = Vector3(0, 0.0, -0.25 + c * 0.15)
			_arrow.visible = _swing > 0.8
			_arrow.position = Vector3(0.02, 0, 0.02 + c * 0.28)
		"mage":
			_right.rotation = Vector3(-0.3 - s * 0.7, -0.1, -0.1)
