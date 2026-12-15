extends Node
## Autoload. Local options and the account profile (permanent currency, run history).

signal changed

const OPTIONS_PATH := "user://options.cfg"
const PROFILE_PATH := "user://profile.json"
## Developer profiles (debug builds). "test" is an account of its own; "all" owns everything and is never saved.
const TEST_PATH := "user://profile_dev.json"
const PROFILES := {"mine": "Mój", "test": "Testowy", "all": "Wszystko"}

var player_name := "Wędrowiec"
var sensitivity := 0.5
var fov := 80.0
var fullscreen := true
var vol_master := 0.8
var vol_music := 0.6
var vol_sfx := 0.8
var last_ip := "127.0.0.1"
var profile := empty_profile()
var profile_mode := "mine"  ## Always "mine" after starting the game.
var _kept := {}  ## mode -> profile in memory
var _badge: Label


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(OPTIONS_PATH) == OK:
		player_name = str(cfg.get_value("player", "name", player_name))
		last_ip = str(cfg.get_value("player", "ip", last_ip))
		sensitivity = clampf(float(cfg.get_value("input", "sensitivity", sensitivity)), 0.05, 2.0)
		fov = clampf(float(cfg.get_value("video", "fov", fov)), 60.0, 110.0)
		fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
		vol_master = clampf(float(cfg.get_value("audio", "master", vol_master)), 0.0, 1.0)
		vol_music = clampf(float(cfg.get_value("audio", "music", vol_music)), 0.0, 1.0)
		vol_sfx = clampf(float(cfg.get_value("audio", "sfx", vol_sfx)), 0.0, 1.0)
	profile = _load_profile(PROFILE_PATH)
	_apply()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "ip", last_ip)
	cfg.set_value("input", "sensitivity", sensitivity)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("audio", "master", vol_master)
	cfg.set_value("audio", "music", vol_music)
	cfg.set_value("audio", "sfx", vol_sfx)
	cfg.save(OPTIONS_PATH)
	_apply()
	changed.emit()


func _apply() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var now := DisplayServer.window_get_mode()
	if fullscreen != (now == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(want)


## Records a finished run once and returns the currency earned.
func record_run(stats: Dictionary) -> int:
	var earned := Tuning.currency_for(int(stats.nights))
	profile.currency = int(profile.currency) + earned
	profile.best = maxi(int(profile.best), int(stats.nights))
	var runs: Array = profile.runs
	runs.push_front({"nights": stats.nights, "kills": stats.kills, "cls": stats.get("cls", ""),
		"party": stats.get("party", 1), "date": Time.get_date_string_from_system()})
	runs.resize(mini(runs.size(), 50))
	save_profile()
	return earned


func save_profile() -> void:
	if profile_mode == "all":
		return
	var f := FileAccess.open(TEST_PATH if profile_mode == "test" else PROFILE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(profile, "\t"))


static func empty_profile() -> Dictionary:
	return {"currency": 0, "best": 0, "runs": [], "tree": [], "mastery": {}, "perks": {}, "builds": {}}


func _load_profile(path: String) -> Dictionary:
	var out := empty_profile()
	var f := FileAccess.open(path, FileAccess.READ)
	if f:
		var data: Variant = JSON.parse_string(f.get_as_text())
		if data is Dictionary:
			out.merge(data, true)
			for id: Variant in out.tree:
				out.currency = int(out.currency) + int(Progress.RETIRED.get(id, 0))
			out.tree = out.tree.filter(func(id: Variant) -> bool: return Progress.TREE.has(id))
			for cls in Classes.ORDER:
				var level := Progress.level(int(out.mastery.get(cls, 0)))
				out.perks[cls] = Mastery.valid(cls, out.perks.get(cls, []), Mastery.points(level))
	return out


## Debug builds only. Everything that reads or writes `profile` follows the switch.
func use_profile(mode: String) -> void:
	if not OS.is_debug_build() or not PROFILES.has(mode):
		return
	save_profile()
	_kept[profile_mode] = profile
	profile_mode = mode
	if mode == "all":
		profile = empty_profile()
		set_stage(Progress.MASTERY.size(), Progress.TREE.keys(), 0)
	else:
		profile = _kept[mode] if _kept.has(mode) else _load_profile(TEST_PATH)
	_show_badge()


## Developer tools: the whole account at once. `level` applies to every class, its points go to the first subclass.
func set_stage(level: int, tree: Array, ash: int) -> void:
	for cls: String in Classes.ORDER:
		profile.mastery[cls] = Progress.MASTERY[level - 1]
		profile.perks[cls] = Mastery.path_nodes(cls, 0).slice(0, Mastery.points(level))
	profile.builds = {}
	profile.tree = tree.duplicate()
	profile.currency = ash
	save_profile()


func _show_badge() -> void:
	if _badge == null:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_badge = UI.hud_label("", 15, UI.EMBER)
		_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_badge.position.y -= 2
		_badge.position.x = 12
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_badge)
	_badge.visible = profile_mode != "mine"
	_badge.text = "PROFIL TESTOWY" if profile_mode == "test" else "PROFIL: WSZYSTKO (bez zapisu)"


# --- Progression ------------------------------------------------------------------

func mastery(cls: String) -> int:
	return int(profile.mastery.get(cls, 0))


func mastery_level(cls: String) -> int:
	return Progress.level(mastery(cls))


## Returns true when the class reached a new level. The caller saves the profile.
func add_mastery(cls: String, points: int) -> bool:
	var before := mastery_level(cls)
	profile.mastery[cls] = mastery(cls) + points
	return mastery_level(cls) > before


## Mastery tree nodes owned by a class.
func perks(cls: String) -> Array:
	return profile.perks.get(cls, [])


func mastery_points(cls: String) -> int:
	return maxi(0, Mastery.points(mastery_level(cls)) - perks(cls).size())


func buy_perk(cls: String, id: String) -> bool:
	if mastery_points(cls) < 1 or not Mastery.reachable(cls, id, perks(cls)):
		return false
	profile.perks[cls] = perks(cls) + [id]
	save_profile()
	return true


## Free between runs.
func reset_perks(cls: String) -> void:
	var i := Mastery.chosen(cls, perks(cls))
	if i >= 0 and profile.builds.has(cls):
		profile.builds[cls].erase(Mastery.PATHS[cls][i].id)
	profile.perks[cls] = []
	save_profile()


## Free between runs: the other subclass, with its points as they were left. The first time they go to its nodes in order.
func switch_path(cls: String, i: int) -> void:
	var now := perks(cls)
	var from := Mastery.chosen(cls, now)
	if from == i:
		return
	var kept: Dictionary = profile.builds.get_or_add(cls, {})
	if from >= 0:
		kept[Mastery.PATHS[cls][from].id] = now
	var own := Mastery.path_nodes(cls, i)
	var want: Array = kept.get(Mastery.PATHS[cls][i].id, [])
	want = want.filter(func(id: Variant) -> bool: return id in own)
	profile.perks[cls] = Mastery.valid(cls, own if want.is_empty() else want, Mastery.points(mastery_level(cls)))
	save_profile()


func buy_node(id: String) -> bool:
	if not Progress.can_buy(id, profile.tree, int(profile.currency)):
		return false
	profile.currency = int(profile.currency) - int(Progress.TREE[id].cost)
	profile.tree.append(id)
	save_profile()
	return true


## Free between runs (GDD ch. 6).
func refund_tree() -> void:
	for id: String in profile.tree:
		profile.currency = int(profile.currency) + int(Progress.TREE[id].cost)
	profile.tree = []
	save_profile()
