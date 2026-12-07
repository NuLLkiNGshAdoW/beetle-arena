extends RefCounted
# Статический помощник: рекорды и настройки в user://save.cfg
# Использование: const SaveData = preload("res://scripts/save_data.gd")

const PATH := "user://save.cfg"

static var loaded := false
static var best_time := 0.0
static var best_kills := 0
static var best_level := 1
static var games := 0
static var total_kills := 0
static var sound_on := true
static var vibration_on := true


static func ensure() -> void:
	if loaded:
		return
	loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	best_time = float(cfg.get_value("records", "best_time", 0.0))
	best_kills = int(cfg.get_value("records", "best_kills", 0))
	best_level = int(cfg.get_value("records", "best_level", 1))
	games = int(cfg.get_value("records", "games", 0))
	total_kills = int(cfg.get_value("records", "total_kills", 0))
	sound_on = bool(cfg.get_value("settings", "sound_on", true))
	vibration_on = bool(cfg.get_value("settings", "vibration_on", true))


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("records", "best_time", best_time)
	cfg.set_value("records", "best_kills", best_kills)
	cfg.set_value("records", "best_level", best_level)
	cfg.set_value("records", "games", games)
	cfg.set_value("records", "total_kills", total_kills)
	cfg.set_value("settings", "sound_on", sound_on)
	cfg.set_value("settings", "vibration_on", vibration_on)
	cfg.save(PATH)


# Возвращает, какие рекорды побиты: {"time": bool, "kills": bool, "level": bool}
static func record_run(time: float, kills: int, level: int) -> Dictionary:
	ensure()
	var res := {
		"time": time > best_time,
		"kills": kills > best_kills,
		"level": level > best_level,
	}
	best_time = maxf(best_time, time)
	best_kills = maxi(best_kills, kills)
	best_level = maxi(best_level, level)
	games += 1
	total_kills += kills
	save()
	return res


static func fmt_time(t: float) -> String:
	return "%02d:%02d" % [floori(t / 60.0), int(t) % 60]
