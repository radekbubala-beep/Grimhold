extends Node
## Autoload. Local options and the account profile (permanent currency, run history).

signal changed

const OPTIONS_PATH := "user://options.cfg"
const PROFILE_PATH := "user://profile.json"

var player_name := "Wędrowiec"
var sensitivity := 0.5
var fov := 80.0
var fullscreen := true
var vol_master := 0.8
var vol_music := 0.6
var vol_sfx := 0.8
var last_ip := "127.0.0.1"
var profile := {"currency": 0, "best": 0, "runs": [], "tree": [], "mastery": {}}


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
	var f := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if f:
		var data: Variant = JSON.parse_string(f.get_as_text())
		if data is Dictionary:
			profile.merge(data, true)
			profile.tree = profile.tree.filter(func(id: Variant) -> bool: return Progress.TREE.has(id))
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
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(profile, "\t"))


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
