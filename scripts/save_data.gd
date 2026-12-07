extends RefCounted

const LEGACY_PATH := "user://save.cfg"
const META_PATH := "user://meta.cfg"
const META_BACKUP_PATH := "user://meta.cfg.backup"

static var loaded := false
static var best_time := 0.0
static var best_kills := 0
static var best_level := 1
static var best_score := 0
static var games := 0
static var total_kills := 0
static var sound_on := true
static var vibration_on := true
static var difficulty := "normal"
static var quality := "medium"
static var language := "ru"
static var active_slot := 1
static var selected_class := "scout"
static var coins := 0
static var upgrade_levels := {
	"max_hp": 0,
	"start_damage": 0,
	"start_speed": 0,
	"start_magnet": 0,
}
static var coins_earned := 0
static var achievements := {
	"survive_5m": false,
	"kill_100": false,
	"boss_slayer": false,
	"first_purchase": false,
	"collector": false,
}
static var challenge_date := 0
static var challenge_progress := 0
static var challenge_completed := false

const CLASS_IDS := ["scout", "rhino", "gunner"]
const SAVE_THROTTLE_MS := 1500
static var _dirty := false
static var _last_save_ms := 0

const ACHIEVEMENT_REWARD := {
	"survive_5m": 100,
	"kill_100": 80,
	"boss_slayer": 150,
	"first_purchase": 25,
	"collector": 200,
}


static func _slot_path(slot: int) -> String:
	var safe_slot := maxi(1, mini(3, slot))
	return "user://slot_%d.cfg" % safe_slot


static func _slot_backup_path(slot: int) -> String:
	var safe_slot := maxi(1, mini(3, slot))
	return "user://slot_%d.cfg.backup" % safe_slot


static func set_active_slot(slot: int) -> bool:
	var safe_slot := maxi(1, mini(3, slot))
	if safe_slot == active_slot:
		return true
	save()
	active_slot = safe_slot
	reset_runtime_values()
	load_slot(safe_slot)
	save()
	return true


static func reset_runtime_values() -> void:
	best_time = 0.0
	best_kills = 0
	best_level = 1
	best_score = 0
	games = 0
	total_kills = 0
	selected_class = "scout"
	coins = 0
	coins_earned = 0
	for id in upgrade_levels.keys():
		upgrade_levels[id] = 0
	for id in achievements.keys():
		achievements[id] = false
	challenge_date = 0
	challenge_progress = 0
	challenge_completed = false


static func load_slot(slot: int) -> void:
	reset_runtime_values()
	var cfg := ConfigFile.new()
	var err := cfg.load(_slot_path(slot))
	if err != OK or not _is_valid_save(cfg):
		_restore_backup(slot)
		cfg = ConfigFile.new()
		err = cfg.load(_slot_path(slot))
		if err == OK and not _is_valid_save(cfg):
			err = FAILED
	if err == OK:
		_apply_progress(cfg)
	else:
		save(false)


static func reset_slot(slot: int) -> void:
	var target := maxi(1, mini(3, slot))
	var target_path := _slot_path(target)
	_copy_file(target_path, _slot_backup_path(target))
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "active_slot", target)
	cfg.save(target_path)
	if target == active_slot:
		reset_runtime_values()
		save(false)


static func ensure() -> void:
	if loaded:
		return
	loaded = true

	var meta := ConfigFile.new()
	var meta_loaded := meta.load(META_PATH) == OK
	if not meta_loaded and FileAccess.file_exists(META_BACKUP_PATH):
		meta = ConfigFile.new()
		meta_loaded = meta.load(META_BACKUP_PATH) == OK

	var needs_save := false
	if meta_loaded:
		active_slot = maxi(1, mini(3, int(meta.get_value("profile", "active_slot", 1))))
		_apply_settings(meta)
	else:
		active_slot = _detect_active_slot()
		var settings_cfg := ConfigFile.new()
		if settings_cfg.load(LEGACY_PATH) == OK:
			_apply_settings(settings_cfg)
		elif settings_cfg.load(_slot_path(active_slot)) == OK:
			_apply_settings(settings_cfg)
		needs_save = true

	var cfg := ConfigFile.new()
	var err := cfg.load(_slot_path(active_slot))
	if err == OK and not _is_valid_save(cfg):
		err = FAILED
	var migrated_legacy := false
	if err != OK and active_slot == 1:
		err = cfg.load(LEGACY_PATH)
		if err == OK and not _is_valid_save(cfg):
			err = FAILED
		migrated_legacy = err == OK
	if err != OK:
		_restore_backup()
		cfg = ConfigFile.new()
		err = cfg.load(_slot_path(active_slot))
		if err == OK and not _is_valid_save(cfg):
			err = FAILED
	if err == OK:
		_apply_progress(cfg)
	if needs_save or migrated_legacy:
		save()


static func _apply_settings(cfg: ConfigFile) -> void:
	sound_on = bool(cfg.get_value("settings", "sound_on", true))
	vibration_on = bool(cfg.get_value("settings", "vibration_on", true))
	difficulty = str(cfg.get_value("settings", "difficulty", "normal"))
	if difficulty not in ["easy", "normal", "hard"]:
		difficulty = "normal"
	quality = str(cfg.get_value("settings", "quality", "medium"))
	if quality not in ["low", "medium", "high"]:
		quality = "medium"
	language = str(cfg.get_value("settings", "language", "ru"))
	if language not in ["ru", "en"]:
		language = "ru"


static func _is_valid_save(cfg: ConfigFile) -> bool:
	return cfg.has_section("profile") or cfg.has_section("records") or cfg.has_section("meta")


static func _apply_progress(cfg: ConfigFile) -> void:
	best_time = float(cfg.get_value("records", "best_time", 0.0))
	best_kills = int(cfg.get_value("records", "best_kills", 0))
	best_level = int(cfg.get_value("records", "best_level", 1))
	best_score = maxi(0, int(cfg.get_value("records", "best_score", 0)))
	games = int(cfg.get_value("records", "games", 0))
	total_kills = int(cfg.get_value("records", "total_kills", 0))
	selected_class = _normalize_class(str(cfg.get_value("meta", "class", "scout")))
	coins = maxi(0, int(cfg.get_value("meta", "coins", 0)))
	coins_earned = maxi(0, int(cfg.get_value("meta", "coins_earned", 0)))
	var saved_levels = cfg.get_value("meta", "upgrades", upgrade_levels)
	if saved_levels is Dictionary:
		for id in upgrade_levels.keys():
			upgrade_levels[id] = maxi(0, mini(10, int(saved_levels.get(id, 0))))
	var saved_achievements = cfg.get_value("meta", "achievements", achievements)
	if saved_achievements is Dictionary:
		for id in achievements.keys():
			achievements[id] = bool(saved_achievements.get(id, false))
	challenge_date = int(cfg.get_value("challenge", "date", 0))
	challenge_progress = maxi(0, int(cfg.get_value("challenge", "progress", 0)))
	challenge_completed = bool(cfg.get_value("challenge", "completed", false))


static func save(make_backup: bool = true) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "active_slot", active_slot)
	_write_progress(cfg)
	if make_backup:
		_create_backup()
	var ok := cfg.save(_slot_path(active_slot)) == OK
	_save_meta()
	if ok:
		_dirty = false
		_last_save_ms = Time.get_ticks_msec()


static func _write_progress(cfg: ConfigFile) -> void:
	cfg.set_value("records", "best_time", best_time)
	cfg.set_value("records", "best_kills", best_kills)
	cfg.set_value("records", "best_level", best_level)
	cfg.set_value("records", "best_score", best_score)
	cfg.set_value("records", "games", games)
	cfg.set_value("records", "total_kills", total_kills)
	cfg.set_value("meta", "coins", coins)
	cfg.set_value("meta", "class", selected_class)
	cfg.set_value("meta", "upgrades", upgrade_levels)
	cfg.set_value("meta", "coins_earned", coins_earned)
	cfg.set_value("meta", "achievements", achievements)
	cfg.set_value("challenge", "date", challenge_date)
	cfg.set_value("challenge", "progress", challenge_progress)
	cfg.set_value("challenge", "completed", challenge_completed)


static func _save_meta() -> void:
	_copy_file(META_PATH, META_BACKUP_PATH)
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "active_slot", active_slot)
	cfg.set_value("settings", "sound_on", sound_on)
	cfg.set_value("settings", "vibration_on", vibration_on)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "language", language)
	cfg.save(META_PATH)


static func mark_dirty() -> void:
	_dirty = true


static func tick() -> void:
	if not _dirty:
		return
	var now := Time.get_ticks_msec()
	if now - _last_save_ms < SAVE_THROTTLE_MS:
		return
	save()


static func flush() -> void:
	if _dirty:
		save()


static func _detect_active_slot() -> int:
	var best_slot := 1
	var best_modified := -1
	for slot in range(1, 4):
		var path := _slot_path(slot)
		if not FileAccess.file_exists(path):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		var stored_slot := int(cfg.get_value("profile", "active_slot", slot))
		if stored_slot != slot:
			continue
		var modified := int(FileAccess.get_modified_time(path))
		if modified >= best_modified:
			best_modified = modified
			best_slot = slot
	return best_slot


static func _copy_file(source_path: String, target_path: String) -> void:
	if not FileAccess.file_exists(source_path):
		return
	var source := FileAccess.open(source_path, FileAccess.READ)
	if source == null:
		return
	var target := FileAccess.open(target_path, FileAccess.WRITE)
	if target == null:
		source.close()
		return
	target.store_buffer(source.get_buffer(source.get_length()))
	source.close()
	target.close()


static func _create_backup() -> void:
	_copy_file(_slot_path(active_slot), _slot_backup_path(active_slot))


static func _restore_backup(slot: int = -1) -> void:
	var target := slot if slot >= 1 else active_slot
	_copy_file(_slot_backup_path(target), _slot_path(target))


static func record_run(time: float, kills: int, level: int, score: int = 0) -> Dictionary:
	ensure()
	var result := {
		"time": time > best_time,
		"kills": kills > best_kills,
		"level": level > best_level,
		"score": score > best_score,
	}
	best_time = maxf(best_time, time)
	best_kills = maxi(best_kills, kills)
	best_level = maxi(best_level, level)
	best_score = maxi(best_score, score)
	games += 1
	total_kills += kills
	save()
	return result


static func fmt_time(time: float) -> String:
	return "%02d:%02d" % [floori(time / 60.0), int(time) % 60]


static func get_daily_seed() -> int:
	var dt := Time.get_date_dict_from_system()
	return int(dt.get("year", 2026)) * 10000 + int(dt.get("month", 1)) * 100 + int(dt.get("day", 1))


static func get_daily_challenge() -> Dictionary:
	ensure()
	var today := get_daily_seed()
	if challenge_date != today:
		challenge_date = today
		challenge_progress = 0
		challenge_completed = false
		save()
	return {
		"date": today,
		"target": 30,
		"reward": 75,
		"progress": mini(challenge_progress, 30),
		"completed": challenge_completed,
	}


static func register_challenge_kill() -> bool:
	ensure()
	var challenge := get_daily_challenge()
	if bool(challenge["completed"]):
		return false
	challenge_progress += 1
	if challenge_progress >= int(challenge["target"]):
		challenge_progress = int(challenge["target"])
		challenge_completed = true
		coins += int(challenge["reward"])
		coins_earned += int(challenge["reward"])
		save()
		return true
	mark_dirty()
	return false


static func get_difficulty_name(id: String = difficulty) -> String:
	match id:
		"easy":
			return "Легкая" if language == "ru" else "Easy"
		"hard":
			return "Хардкор" if language == "ru" else "Hardcore"
	return "Обычная" if language == "ru" else "Normal"


static func get_difficulty_multipliers() -> Dictionary:
	match difficulty:
		"easy":
			return {"hp": 0.90, "damage": 0.85, "spawn": 1.08}
		"hard":
			return {"hp": 1.25, "damage": 1.20, "spawn": 0.85}
	return {"hp": 1.0, "damage": 1.0, "spawn": 1.0}


static func get_quality_name(id: String = quality) -> String:
	match id:
		"low":
			return "Низкое" if language == "ru" else "Low"
		"high":
			return "Высокое" if language == "ru" else "High"
	return "Среднее" if language == "ru" else "Medium"


static func apply_quality() -> void:
	ensure()
	match quality:
		"low":
			Engine.max_fps = 30
		"high":
			Engine.max_fps = 60
		_:
			Engine.max_fps = 45


static func add_coins(amount: int) -> void:
	ensure()
	var gained := maxi(0, amount)
	coins = maxi(0, coins + gained)
	coins_earned += gained
	check_achievements({})
	save()


static func is_achievement_unlocked(id: String) -> bool:
	ensure()
	return bool(achievements.get(id, false))


static func get_unlocked_achievements() -> Dictionary:
	ensure()
	var result := {}
	for id in achievements.keys():
		result[id] = bool(achievements[id])
	return result


static func unlock_achievement(id: String) -> bool:
	ensure()
	if not achievements.has(id) or bool(achievements[id]):
		return false
	achievements[id] = true
	var reward := int(ACHIEVEMENT_REWARD.get(id, 0))
	coins += reward
	coins_earned += reward
	save()
	return true


static func check_achievements(context: Dictionary) -> Array[String]:
	ensure()
	var unlocked: Array[String] = []
	var current_time := float(context.get("time", 0.0))
	var kill_count := int(context.get("kills", total_kills))
	if current_time >= 300.0 and unlock_achievement("survive_5m"):
		unlocked.append("survive_5m")
	if kill_count >= 100 and unlock_achievement("kill_100"):
		unlocked.append("kill_100")
	if bool(context.get("boss", false)) and unlock_achievement("boss_slayer"):
		unlocked.append("boss_slayer")
	if bool(context.get("purchase", false)) and unlock_achievement("first_purchase"):
		unlocked.append("first_purchase")
	if coins_earned >= 500 and unlock_achievement("collector"):
		unlocked.append("collector")
	return unlocked


static func _normalize_class(value: String) -> String:
	return value if value in CLASS_IDS else "scout"


static func get_upgrade_level(id: String) -> int:
	ensure()
	return maxi(0, mini(10, int(upgrade_levels.get(id, 0))))


static func get_upgrade_cost(id: String) -> int:
	var level := get_upgrade_level(id)
	match id:
		"max_hp":
			return mini(300, 40 + level * 35)
		"start_damage":
			return mini(360, 50 + level * 40)
		"start_speed":
			return mini(260, 35 + level * 30)
		"start_magnet":
			return mini(220, 30 + level * 25)
	return 999999


static func purchase_upgrade(id: String) -> bool:
	ensure()
	var level := get_upgrade_level(id)
	if level >= 10:
		return false
	var cost := get_upgrade_cost(id)
	if coins < cost:
		return false
	coins -= cost
	upgrade_levels[id] = level + 1
	save()
	return true
