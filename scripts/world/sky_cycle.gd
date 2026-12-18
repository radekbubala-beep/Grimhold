class_name SkyCycle
extends Node3D
## One shadow caster for the valley. The clock stops at dawn during setup.

const DAWN := {
	"zenith": Color("1e334f"), "horizon": Color("b09ca1"),
	"cloud_base": Color("434e68"), "cloud_rim": Color("f6c2a2"),
	"fill": Color("6986a2"), "key": Color("ffc08c"), "power": 1.24,
	"haze": Color("68889a"), "depth": 95.0, "air": 0.011, "low": 0.060,
}
const DAY := {
	"zenith": Color("153d60"), "horizon": Color("95b3be"),
	"cloud_base": Color("536778"), "cloud_rim": Color("fff1d2"),
	"fill": Color("748ba3"), "key": Color("ffedce"), "power": 1.78,
	"haze": Color("718da2"), "depth": 131.0, "air": 0.009, "low": 0.014,
}
const DUSK := {
	"zenith": Color("252643"), "horizon": Color("ca7960"),
	"cloud_base": Color("48324a"), "cloud_rim": Color("ffb37d"),
	"fill": Color("797393"), "key": Color("ffab65"), "power": 1.8,
	"haze": Color("936b6c"), "depth": 100.0, "air": 0.010, "low": 0.027,
}
const NIGHT := {
	"zenith": Color("080f20"), "horizon": Color("354f67"),
	"cloud_base": Color("111c31"), "cloud_rim": Color("506982"),
	"fill": Color("55698a"), "key": Color("9abff5"), "power": 0.53,
	"haze": Color("2d4863"), "depth": 88.0, "air": 0.006, "low": 0.038,
}
const MIST := {
	"zenith": Color("0d1e2c"), "horizon": Color("557476"),
	"cloud_base": Color("223e49"), "cloud_rim": Color("689599"),
	"fill": Color("4a666f"), "key": Color("96c8ce"), "power": 0.24,
	"haze": Color("527175"), "depth": 36.0, "air": 0.028, "low": 0.10,
}
const BLOOD := {
	"zenith": Color("1d101f"), "horizon": Color("883735"),
	"cloud_base": Color("341628"), "cloud_rim": Color("ac5046"),
	"fill": Color("694f61"), "key": Color("ff6852"), "power": 0.64,
	"haze": Color("733039"), "depth": 79.0, "air": 0.009, "low": 0.045,
}
const MOON := Vector3(-24.0, 11.0, 0.0)

static var _noise: ImageTexture

var env := Environment.new()
var sun := DirectionalLight3D.new()
var _vault := ShaderMaterial.new()
var _banks := ShaderMaterial.new()
var _canopy := FogMaterial.new()
var _day := 0.0
var _night := -1.0
var _event := NIGHT


func _ready() -> void:
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	# Reflections only use the broad sky gradient. Clouds and discs run at screen resolution.
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.sky_material = _vault
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	env.tonemap_exposure = 1.16
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 5.0
	env.fog_depth_curve = 1.18
	env.fog_density = 0.66
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 1.3
	sun.light_volumetric_fog_energy = 0.50
	add_child(sun)
	_atmosphere()
	_apply(0.0)


func _atmosphere() -> void:
	_vault.shader = preload("res://scripts/world/valley_sky.gdshader")
	_vault.set_shader_parameter("lunar", Basis.from_euler(MOON * (PI / 180.0)).z)
	_banks.shader = preload("res://scripts/world/valley_mist.gdshader")
	if DisplayServer.get_name() == "headless":
		return
	if not _noise:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.013
		noise.fractal_octaves = 6
		var tile := noise.get_seamless_image(512, 512)
		tile.generate_mipmaps()
		_noise = ImageTexture.create_from_image(tile)
	_vault.set_shader_parameter("weather", _noise)
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	# Only the first few rows of trees need shadowed light scattering.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 18.0
	env.volumetric_fog_detail_spread = 1.35
	env.volumetric_fog_anisotropy = 0.50
	env.volumetric_fog_ambient_inject = 0.18
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_amount = 0.78
	_banks.set_shader_parameter("weather", _noise)
	var mist := FogVolume.new()
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist.size = Vector3(2 * Tuning.MAP_HALF, 5, 2 * Tuning.MAP_HALF)
	mist.material = _banks
	add_child(mist)


## One shared scatter material. The shadow map follows the gaps even as trees fall.
func add_grove_mist(groves: Array[Vector3]) -> void:
	if not env.volumetric_fog_enabled:
		return
	_canopy.edge_fade = 0.4
	for grove in groves:
		var air := FogVolume.new()
		air.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		air.size = Vector3(grove.z * 2.4, 6, grove.z * 2.4)
		air.position = Vector3(grove.x, 3.2, grove.y)
		air.material = _canopy
		add_child(air)


## frac is elapsed daylight. Keep the last daylight position while the raid begins.
func show_state(is_night: bool, frac: float, event: String, delta: float) -> void:
	var target := 1.0 if is_night else 0.0
	var night := target if _night < 0.0 else move_toward(_night, target, delta / 4.0)
	var day := _day if is_night else clampf(frac, 0.0, 1.0)
	var look := _event
	if is_night:
		look = MIST if event == "mist" else (BLOOD if event == "blood" else NIGHT)
	if day == _day and night == _night and is_same(look, _event):
		return
	_day = day
	_night = night
	_event = look
	_apply(smoothstep(0.0, 1.0, night))


func _apply(night: float) -> void:
	var edge := DAWN if _day < 0.5 else DUSK
	var seconds := _day * float(Tuning.TEMPOS[0].day)
	var blend := smoothstep(0.0, 60.0, seconds) * (1.0 - smoothstep(810.0, 900.0, seconds))
	var look := {}
	for field: String in DAY:
		var value: Variant = lerp(edge[field], DAY[field], blend)
		look[field] = value if field == "power" else lerp(value, _event[field], night)

	# Change the shadow direction only when the direct light has faded out.
	var elevation := 10.0 + 39.0 * sin(PI * _day)
	# Compass north is -Z. The sun rises at +X and passes through the southern sky.
	var orbit := Vector3(-elevation, lerpf(68.0, -69.0, _day), 0.0)
	sun.rotation_degrees = MOON if night >= 0.5 else orbit
	sun.light_color = look.key
	var sunlight := float(look.power) * (1.0 - smoothstep(0.0, 0.5, night))
	var moonlight := float(_event.power) * smoothstep(0.5, 1.0, night)
	sun.light_energy = sunlight + moonlight
	env.ambient_light_color = look.fill
	env.fog_light_color = look.haze
	# Keep near haze and night events while separating distant layers in daylight.
	env.fog_depth_end = look.depth * lerpf(3.2, 1.0, night)
	env.fog_depth_curve = lerpf(0.65, 1.18, night)
	env.volumetric_fog_density = look.air
	_canopy.density = lerpf(0.042, 0.012, night)
	_banks.set_shader_parameter("density", look.low)
	_banks.set_shader_parameter("tint", look.haze)
	for field in ["zenith", "horizon", "cloud_base", "cloud_rim"]:
		_vault.set_shader_parameter(field, look[field])
	_vault.set_shader_parameter("solar", Basis.from_euler(orbit * (PI / 180.0)).z)
	_vault.set_shader_parameter("moon_tint", _event.key)
	_vault.set_shader_parameter("night", night)
