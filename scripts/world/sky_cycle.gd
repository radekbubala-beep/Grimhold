class_name SkyCycle
extends Node3D
## Light, fog and sky colour for the phases of a day.

const LOOKS := {
	"day": {"sky": Color("8b949a"), "amb": Color("a9b3bb"), "amb_e": 0.75, "sun": Color("ffeed2"), "sun_e": 1.15, "fog": 0.006},
	"dusk": {"sky": Color("6b4a3e"), "amb": Color("9a7f78"), "amb_e": 0.55, "sun": Color("ff9350"), "sun_e": 0.9, "fog": 0.010},
	"night": {"sky": Color("0b1019"), "amb": Color("5a6f9c"), "amb_e": 0.45, "sun": Color("8fa6d8"), "sun_e": 0.22, "fog": 0.014},
	"mist": {"sky": Color("1a2126"), "amb": Color("7c8f97"), "amb_e": 0.45, "sun": Color("8fa6d8"), "sun_e": 0.12, "fog": 0.055},
	"blood": {"sky": Color("24070a"), "amb": Color("a3545c"), "amb_e": 0.45, "sun": Color("ff5a4a"), "sun_e": 0.38, "fog": 0.016},
}

var env := Environment.new()
var sun := DirectionalLight3D.new()
var _look := "day"


func _ready() -> void:
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	_blend(1.0)


## frac = elapsed part of the current day (0..1). Ignored at night.
func show_state(is_night: bool, frac: float, event: String, delta: float) -> void:
	if is_night:
		_look = event if LOOKS.has(event) else "night"
		sun.rotation_degrees = Vector3(-62.0, 40.0, 0.0)
	else:
		_look = "dusk" if frac > 0.85 else "day"
		sun.rotation_degrees = Vector3(-lerpf(55.0, 14.0, frac), lerpf(-70.0, 70.0, frac), 0.0)
	_blend(clampf(delta * 0.8, 0.0, 1.0))


func _blend(k: float) -> void:
	var l: Dictionary = LOOKS[_look]
	env.background_color = env.background_color.lerp(l.sky, k)
	env.fog_light_color = env.background_color
	env.fog_density = lerpf(env.fog_density, l.fog, k)
	env.ambient_light_color = env.ambient_light_color.lerp(l.amb, k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, l.amb_e, k)
	sun.light_color = sun.light_color.lerp(l.sun, k)
	sun.light_energy = lerpf(sun.light_energy, l.sun_e, k)
