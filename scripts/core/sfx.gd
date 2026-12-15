extends Node
## Autoload. Every sound and the music. Clips were generated with ElevenLabs; levels and start offsets live in CLIPS.

## id -> [start offset s, length s (0 = whole clip), gain dB]. Offsets skip the silence at the start of a clip.
const CLIPS := {
	"ghoul_fall": [0.0, 0.0, -8.0], "spitter_fall": [0.0, 0.0, -6.0], "stalker_fall": [0.0, 0.0, -7.0],
	"brute_fall": [0.0, 0.0, -5.0], "boss_fall": [0.0, 0.0, -1.0], "bone_release": [0.0, 0.0, -4.0],
	"awaken": [0.3, 0.0, 10.0], "bag": [0.2, 0.0, 6.0], "bash": [0.17, 0.0, -2.0], "block": [0.2, 0.0, -3.0],
	"bolt": [0.2, 0.0, 1.0], "boss": [0.0, 0.0, -2.0], "bow": [0.6, 0.0, -2.0], "bow_draw": [1.0, 0.0, 3.0],
	"brute": [0.0, 0.0, -4.0], "chain": [0.55, 0.0, 3.0], "chop": [0.0, 0.0, -5.0], "click": [0.08, 0.0, -14.0],
	"collapse": [0.5, 0.0, -4.0], "dash": [0.4, 0.0, -5.0], "dawn": [0.0, 0.0, -7.0], "defeat": [0.0, 0.0, -2.0],
	"die": [0.0, 0.0, -7.0], "down": [1.35, 0.0, -5.0], "explosion": [0.2, 0.0, 4.0], "fireball": [0.0, 0.0, -7.0],
	"gate": [0.55, 0.0, 5.0], "ghoul": [0.0, 0.0, -7.0], "hammer": [0.16, 0.0, -6.0], "heal": [0.25, 0.0, 9.0],
	"hit": [0.22, 0.0, -7.0], "horn": [0.0, 0.0, -7.0], "hurt": [0.04, 0.0, 8.0], "mine": [0.0, 0.0, -6.0],
	"nova": [0.35, 0.0, -4.0], "pickup": [0.6, 0.0, 12.0], "potion": [0.2, 0.0, 1.0], "rustle": [0.2, 1.2, 13.0],
	"slam": [0.12, 0.0, 0.0], "spitter": [0.0, 0.0, -4.0], "stalker": [0.0, 0.0, -6.0], "step": [0.46, 0.3, 2.0],
	"swing": [0.0, 0.0, -9.0], "trap": [0.28, 0.0, -5.0], "tree_fall": [1.2, 0.0, -4.0], "warcry": [0.15, 0.0, 4.0],
}
const LOOPS := {"amb_day": 18.0, "amb_night": 10.0, "torch": 8.0, "heart": -6.0}
const MUSIC := {"menu": 0.0, "day": -3.0, "night": -8.0, "boss": -7.0}
const THROTTLE_MS := 45  ## The same sound twice within this time plays once (volleys, collapses).

var current_music := ""
var current_amb := ""
var _streams := {}
var _last := {}
var _music: AudioStreamPlayer
var _amb: AudioStreamPlayer


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Sfx"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	apply_volumes()
	Settings.changed.connect(apply_volumes)
	get_tree().node_added.connect(_on_node)


func apply_volumes() -> void:
	for pair: Array in [["Master", Settings.vol_master], ["Music", Settings.vol_music], ["Sfx", Settings.vol_sfx]]:
		var i := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pair[1], 0.0001)))
		AudioServer.set_bus_mute(i, pair[1] <= 0.0)


## Every button in the game clicks.
func _on_node(n: Node) -> void:
	if n is BaseButton:
		n.pressed.connect(play.bind("click"))


func _stream(path: String, loop := false) -> AudioStream:
	if not _streams.has(path):
		var s: AudioStream = load("res://audio/%s.mp3" % path)
		if loop:
			s.set("loop", true)
		_streams[path] = s
	return _streams[path]


func _throttled(id: String) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < THROTTLE_MS:
		return true
	_last[id] = now
	return false


## Player is AudioStreamPlayer or AudioStreamPlayer3D, which share this API but no base class.
func _start(p: Node, id: String, vol: float, pitch: float) -> void:
	var c: Array = CLIPS[id]
	p.stream = _stream("sfx/" + id)
	p.volume_db = float(c[2]) + vol
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.bus = "Sfx"
	p.finished.connect(p.queue_free)
	p.play(c[0])
	if c[1] > 0.0:
		var t := p.create_tween()
		t.tween_interval(c[1])
		t.tween_callback(p.queue_free)


## Keep the draw voice attached to its owner so a cancelled draw can fade out.
func draw_string(owner: Node) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	owner.add_child(voice)
	_start(voice, "bow_draw", -1.5, 1.0)
	return voice


## Short, deterministic transients on the same volume bus as the recorded effects.
## Synthesize once per cue. The high double harmonic is reserved for full draw.
func accent(id: String) -> void:
	if _throttled(id):
		return
	if not _streams.has(id):
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 24000
		var pcm := PackedByteArray()
		pcm.resize(2 * int(0.24 * wave.mix_rate))
		var rng := RandomNumberGenerator.new()
		rng.seed = 734
		var noise := 0.0
		for i in pcm.size() / 2:
			var t := i / float(wave.mix_rate)
			var a := t * TAU
			var v := 0.0
			noise = lerpf(noise, rng.randf_range(-1, 1), 0.36)
			match id:
				"full":
					v = (sin(1175 * a) + 0.46 * sin(1760 * a)) * exp(-20 * t) * 0.15
				"contact":
					v = (sin((127 - 280 * t) * a) + noise) * exp(-31 * t) * 0.34 + sin(1870 * a) * exp(-24 * t) * 0.07
				"equip":
					v = noise * 0.31 * sin(PI * t / 0.24) * exp(-10 * t)
			pcm.encode_s16(i * 2, int(32767 * v * smoothstep(0.0, 0.003, t) * (1.0 - smoothstep(0.20, 0.24, t))))
		wave.data = pcm
		_streams[id] = wave
	var p := AudioStreamPlayer.new()
	p.stream = _streams[id]
	p.bus = "Sfx"
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Sound without a position: interface and the local player.
func play(id: String, vol := 0.0, pitch := 1.0) -> void:
	if _throttled(id):
		return
	var p := AudioStreamPlayer.new()
	add_child(p)
	_start(p, id, vol, pitch)


## Sound in the world. Silent outside a run.
func at(id: String, pos: Vector3, vol := 0.0, pitch := 1.0, reach := 45.0) -> void:
	if Game.inst == null or _throttled(id):
		return
	var p := _spatial(reach)
	p.position = pos
	Game.inst.add_child(p)
	_start(p, id, vol, pitch)


## Looping sound glued to a node (torches, the artifact).
func attach_loop(parent: Node3D, id: String, vol: float, reach: float) -> void:
	var p := _spatial(reach)
	p.unit_size = 2.5
	p.stream = _stream("sfx/" + id, true)
	p.volume_db = float(LOOPS[id]) + vol
	p.bus = "Sfx"
	p.autoplay = true
	p.position.y = 1.0
	parent.add_child(p)


func _spatial(reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.max_distance = reach
	p.unit_size = 9.0
	p.max_db = 12.0
	return p


# --- Music and ambience -----------------------------------------------------------

func _process(_delta: float) -> void:
	var music := "menu"
	var amb := ""
	var g := Game.inst
	if g:
		match g.phase:
			Game.Phase.NIGHT:
				music = "night"
				amb = "amb_night"
				for e: Enemy in g.raid.all.values():
					if e.kind == "boss":
						music = "boss"
			Game.Phase.OVER:
				music = ""
				amb = "amb_night"
			_:
				music = "day"
				amb = "amb_day"
	if music != current_music:
		current_music = music
		_music = _fade_to(_music, "music/" + music if music != "" else "", "Music", MUSIC.get(music, 0.0))
	if amb != current_amb:
		current_amb = amb
		_amb = _fade_to(_amb, "sfx/" + amb if amb != "" else "", "Sfx", LOOPS.get(amb, 0.0))


func _fade_to(old: AudioStreamPlayer, path: String, bus: String, db: float) -> AudioStreamPlayer:
	if old:
		var out := create_tween()
		out.tween_property(old, "volume_db", -50.0, 2.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		out.tween_callback(old.queue_free)
	if path == "":
		return null
	var p := AudioStreamPlayer.new()
	p.stream = _stream(path, true)
	p.bus = bus
	p.volume_db = -40.0
	add_child(p)
	p.play()
	create_tween().tween_property(p, "volume_db", db, 2.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return p
