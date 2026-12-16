extends Node3D
## A small, faceted focus. Keep its glow per staff so another mage cannot light ours.
const ICE := Color("78b6ff")
const EMBER := Color("ff8c43")
var gem := Grey.flat_unique(ICE, 1.0)
var motes: Array[Node3D] = []
var clock := 0.0
var energy := 0.0


func build(green := false) -> void:
	position.y = 0.728
	if not green:
		scale = Vector3(0.61, 0.68, 0.56)
	Grey.cyl(self, 0.0, 0.053, 0.09, Vector3.UP * 0.045, gem, 5)
	Grey.cyl(self, 0.053, 0.0, 0.067, Vector3.DOWN * 0.0335, gem, 5)
	for i in (6 if green else 2):
		var mote := Grey.cyl(self, 0.0, 0.012, 0.041, Vector3.ZERO, gem, 4)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		motes.append(mote)
	pulse(0.0, 1.0, false)


func pulse(delta: float, phase: float, fire: bool) -> void:
	clock += delta
	var refill := smoothstep(0.38, 0.98, phase)
	var surge := 1.0 - smoothstep(0.0, 0.32, phase)
	energy = 0.14 + 0.38 * refill + 0.85 * surge + 0.07 * sin(clock * 3.8)
	var tint := ICE.lerp(EMBER, 1.0 - refill if fire else 0.0)
	gem.albedo_color = tint
	gem.emission = tint
	gem.emission_energy_multiplier = 0.32 + energy * 1.9
	for i in motes.size():
		var u := fposmod(clock * 0.83 + i / 6.0, 1.0)
		var a := clock * 3.7 + i * 2.4 + surge * 1.7
		var r := (0.057 + 0.094 * (1.0 - u)) * (1.0 + surge * 0.42)
		var m := motes[i]
		m.position = Vector3(cos(a) * r, (u - 0.45) * 0.17, sin(a) * r)
		m.rotation = Vector3(0, -a, 0.65)
		m.scale = Vector3.ONE * maxf(0.001, sin(PI * u) * energy * 1.56)
