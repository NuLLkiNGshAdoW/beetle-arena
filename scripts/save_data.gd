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
static var selected_arena := "moss_garden"
static var unlocked_classes: Array[String] = ["scout"]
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
static var expedition_stage := 0
static var expedition_progress := 0
static var expedition_completed := false
static var arena_records: Dictionary = {}
static var build_blueprints: Array = [[], [], []]
static var selected_build_slot := 0
static var use_build_blueprint := false

const CLASS_IDS := ["scout", "rhino", "gunner"]
const ARENA_IDS := ["moss_garden", "crystal_caves", "magma_forge", "frozen_lab", "hive_ruins"]
const BUILD_UPGRADE_IDS := [
	"fire_rate", "move_speed", "bullet_damage", "heal", "multishot", "pierce",
	"magnet", "ricochet", "shield", "regen", "orbitals", "crit_chance",
	"chain_lightning", "toxic_spores", "explosive_rounds", "battle_drone",
	"frost_rounds", "vampiric_rounds", "executioner", "shockwave", "reinforced_shell",
	"homing_rounds", "quantum_crystals", "thorns", "second_wind",
	"synergy_storm_volley", "synergy_heavy_lance", "synergy_vital_aegis",
	"synergy_star_crit", "synergy_harvest", "synergy_deadeye",
]
const MAX_BUILD_BLUEPRINT_SIZE := 24
const BUILD_BLUEPRINT_SLOTS := 3
const CLASS_UNLOCK_COSTS := {
	"gunner": 250,
	"rhino": 400,
}
const DAILY_CHALLENGES: Array[Dictionary] = [
	{"type": "kill", "target": 30, "reward": 75},
	{"type": "survive", "target": 120, "reward": 80},
	{"type": "coins", "target": 60, "reward": 90},
	{"type": "boss", "target": 1, "reward": 120},
]
const EXPEDITION_STAGES: Array[Dictionary] = [
	{"type": "kill", "target": 25, "reward": 40},
	{"type": "coins", "target": 200, "reward": 60},
	{"type": "boss", "target": 1, "reward": 100},
]
const SAVE_THROTTLE_MS := 1500
static var _dirty := false
static var _last_save_ms := 0
static var _challenge_time_accum := 0.0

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
	unlocked_classes.clear()
	unlocked_classes.append("scout")
	coins = 0
	coins_earned = 0
	for id in upgrade_levels.keys():
		upgrade_levels[id] = 0
	for id in achievements.keys():
		achievements[id] = false
	challenge_date = 0
	challenge_progress = 0
	challenge_completed = false
	expedition_stage = 0
	expedition_progress = 0
	expedition_completed = false
	arena_records = _default_arena_records()
	build_blueprints = [[], [], []]
	selected_build_slot = 0
	use_build_blueprint = false


static func _default_arena_records() -> Dictionary:
	var records: Dictionary = {}
	for arena_id in ARENA_IDS:
		records[arena_id] = {"time": 0.0, "kills": 0, "score": 0}
	return records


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
	selected_arena = _normalize_arena(str(cfg.get_value("settings", "arena", "moss_garden")))


static func _normalize_arena(arena_id: String) -> String:
	return arena_id if arena_id in ARENA_IDS else "moss_garden"


static func _is_valid_save(cfg: ConfigFile) -> bool:
	return cfg.has_section("profile") or cfg.has_section("records") or cfg.has_section("meta")


static func _apply_progress(cfg: ConfigFile) -> void:
	best_time = float(cfg.get_value("records", "best_time", 0.0))
	best_kills = int(cfg.get_value("records", "best_kills", 0))
	best_level = int(cfg.get_value("records", "best_level", 1))
	best_score = maxi(0, int(cfg.get_value("records", "best_score", 0)))
	games = int(cfg.get_value("records", "games", 0))
	total_kills = int(cfg.get_value("records", "total_kills", 0))
	_load_unlocked_classes(cfg)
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
	expedition_stage = clampi(
		int(cfg.get_value("expedition", "stage", 0)),
		0,
		EXPEDITION_STAGES.size()
	)
	expedition_progress = maxi(0, int(cfg.get_value("expedition", "progress", 0)))
	expedition_completed = bool(
		cfg.get_value("expedition", "completed", expedition_stage >= EXPEDITION_STAGES.size())
	)
	if expedition_stage >= EXPEDITION_STAGES.size():
		expedition_completed = true
		expedition_progress = 0
	build_blueprints = [[], [], []]
	var saved_builds = cfg.get_value("meta", "build_blueprints", [])
	if saved_builds is Array:
		for i in mini(saved_builds.size(), BUILD_BLUEPRINT_SLOTS):
			var saved_ids = saved_builds[i]
			if saved_ids is Array:
				build_blueprints[i] = _normalize_build_ids(saved_ids)
	selected_build_slot = clampi(
		int(cfg.get_value("meta", "selected_build_slot", 0)),
		0,
		BUILD_BLUEPRINT_SLOTS - 1
	)
	if _all_build_blueprints_empty():
		var legacy_build = cfg.get_value("meta", "build_blueprint", [])
		if legacy_build is Array:
			build_blueprints[0] = _normalize_build_ids(legacy_build)
			selected_build_slot = 0
	use_build_blueprint = (
		not get_selected_build_blueprint().is_empty()
		and bool(cfg.get_value("meta", "use_build_blueprint", false))
	)
	arena_records = _default_arena_records()
	var saved_arena_records = cfg.get_value("records", "arena_records", {})
	if saved_arena_records is Dictionary:
		for arena_id in ARENA_IDS:
			var saved_record = saved_arena_records.get(arena_id, {})
			if not saved_record is Dictionary:
				continue
			arena_records[arena_id] = {
				"time": maxf(0.0, float(saved_record.get("time", 0.0))),
				"kills": maxi(0, int(saved_record.get("kills", 0))),
				"score": maxi(0, int(saved_record.get("score", 0))),
			}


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
	cfg.set_value("records", "arena_records", arena_records)
	cfg.set_value("meta", "coins", coins)
	cfg.set_value("meta", "class", selected_class)
	cfg.set_value("meta", "unlocked_classes", unlocked_classes)
	cfg.set_value("meta", "upgrades", upgrade_levels)
	cfg.set_value("meta", "coins_earned", coins_earned)
	cfg.set_value("meta", "achievements", achievements)
	cfg.set_value("meta", "build_blueprints", build_blueprints)
	cfg.set_value("meta", "selected_build_slot", selected_build_slot)
	cfg.set_value("meta", "use_build_blueprint", use_build_blueprint)
	cfg.set_value("challenge", "date", challenge_date)
	cfg.set_value("challenge", "progress", challenge_progress)
	cfg.set_value("challenge", "completed", challenge_completed)
	cfg.set_value("expedition", "stage", expedition_stage)
	cfg.set_value("expedition", "progress", expedition_progress)
	cfg.set_value("expedition", "completed", expedition_completed)


static func _save_meta() -> void:
	_copy_file(META_PATH, META_BACKUP_PATH)
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "active_slot", active_slot)
	cfg.set_value("settings", "sound_on", sound_on)
	cfg.set_value("settings", "vibration_on", vibration_on)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "language", language)
	cfg.set_value("settings", "arena", selected_arena)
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


static func record_run(
	time: float,
	kills: int,
	level: int,
	score: int = 0,
	arena_id: String = ""
) -> Dictionary:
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
	if arena_id in ARENA_IDS:
		var arena_record: Dictionary = arena_records.get(arena_id, {})
		arena_record["time"] = maxf(float(arena_record.get("time", 0.0)), time)
		arena_record["kills"] = maxi(int(arena_record.get("kills", 0)), kills)
		arena_record["score"] = maxi(int(arena_record.get("score", 0)), score)
		arena_records[arena_id] = arena_record
	save()
	return result


static func get_arena_record(arena_id: String) -> Dictionary:
	ensure()
	if arena_id not in ARENA_IDS:
		return {"time": 0.0, "kills": 0, "score": 0}
	var record: Dictionary = arena_records.get(arena_id, {})
	return {
		"time": maxf(0.0, float(record.get("time", 0.0))),
		"kills": maxi(0, int(record.get("kills", 0))),
		"score": maxi(0, int(record.get("score", 0))),
	}


static func save_build_blueprint(upgrade_ids: Array[String]) -> bool:
	ensure()
	var safe_ids: Array[String] = []
	for upgrade_id in upgrade_ids:
		if upgrade_id in BUILD_UPGRADE_IDS and safe_ids.size() < MAX_BUILD_BLUEPRINT_SIZE:
			safe_ids.append(upgrade_id)
	if safe_ids.is_empty():
		return false
	build_blueprints[selected_build_slot] = safe_ids
	use_build_blueprint = true
	save()
	return true


static func get_selected_build_blueprint() -> Array[String]:
	ensure()
	var result: Array[String] = []
	if selected_build_slot < 0 or selected_build_slot >= build_blueprints.size():
		return result
	var saved_ids = build_blueprints[selected_build_slot]
	if saved_ids is Array:
		for upgrade_id in saved_ids:
			var safe_id := str(upgrade_id)
			if safe_id in BUILD_UPGRADE_IDS and result.size() < MAX_BUILD_BLUEPRINT_SIZE:
				result.append(safe_id)
	return result


static func cycle_build_blueprint_slot() -> void:
	ensure()
	selected_build_slot = (selected_build_slot + 1) % BUILD_BLUEPRINT_SLOTS
	if get_selected_build_blueprint().is_empty():
		use_build_blueprint = false
	save()


static func _normalize_build_ids(upgrade_ids: Array) -> Array[String]:
	var result: Array[String] = []
	for upgrade_id in upgrade_ids:
		var safe_id := str(upgrade_id)
		if safe_id in BUILD_UPGRADE_IDS and result.size() < MAX_BUILD_BLUEPRINT_SIZE:
			result.append(safe_id)
	return result


static func _all_build_blueprints_empty() -> bool:
	for build in build_blueprints:
		if build is Array and not build.is_empty():
			return false
	return true


static func toggle_build_blueprint() -> bool:
	ensure()
	if get_selected_build_blueprint().is_empty():
		return false
	use_build_blueprint = not use_build_blueprint
	save()
	return true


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
		_challenge_time_accum = 0.0
		save()
	var data := get_challenge_for_date(today)
	return {
		"date": today,
		"type": str(data.get("type", "kill")),
		"target": int(data.get("target", 30)),
		"reward": int(data.get("reward", 75)),
		"progress": mini(challenge_progress, int(data.get("target", 30))),
		"completed": challenge_completed,
	}


static func get_challenge_for_date(seed_value: int) -> Dictionary:
	var count := DAILY_CHALLENGES.size()
	if count <= 0:
		return {"type": "kill", "target": 30, "reward": 75}
	var index := ((seed_value % count) + count) % count
	return DAILY_CHALLENGES[index].duplicate(true)


static func register_challenge_kill() -> bool:
	return _add_challenge_progress(1, "kill")


static func register_challenge_boss() -> bool:
	return _add_challenge_progress(1, "boss")


static func register_challenge_coins(amount: int) -> bool:
	return _add_challenge_progress(amount, "coins")


static func register_challenge_time(delta: float) -> bool:
	ensure()
	var challenge := get_daily_challenge()
	if str(challenge.get("type", "")) != "survive" or bool(challenge["completed"]):
		_challenge_time_accum = 0.0
		return false
	_challenge_time_accum += maxf(0.0, delta)
	var whole := int(floor(_challenge_time_accum))
	if whole <= 0:
		return false
	_challenge_time_accum -= float(whole)
	return _add_challenge_progress(whole, "survive")


static func _add_challenge_progress(amount: int, expected_type: String) -> bool:
	if amount <= 0:
		return false
	ensure()
	var challenge := get_daily_challenge()
	if str(challenge.get("type", "")) != expected_type or bool(challenge["completed"]):
		return false
	var target := int(challenge.get("target", 1))
	challenge_progress = mini(target, challenge_progress + amount)
	if challenge_progress >= target:
		challenge_completed = true
		coins += int(challenge.get("reward", 0))
		coins_earned += int(challenge.get("reward", 0))
		save()
		return true
	mark_dirty()
	return false


static func get_expedition() -> Dictionary:
	ensure()
	if expedition_completed or expedition_stage >= EXPEDITION_STAGES.size():
		return {
			"stage": EXPEDITION_STAGES.size(),
			"total": EXPEDITION_STAGES.size(),
			"type": "complete",
			"target": 0,
			"progress": 0,
			"reward": 0,
			"completed": true,
		}
	var data: Dictionary = EXPEDITION_STAGES[expedition_stage]
	var target := int(data.get("target", 1))
	return {
		"stage": expedition_stage + 1,
		"total": EXPEDITION_STAGES.size(),
		"type": str(data.get("type", "kill")),
		"target": target,
		"progress": mini(expedition_progress, target),
		"reward": int(data.get("reward", 0)),
		"completed": false,
	}


static func register_expedition_kill() -> bool:
	return _add_expedition_progress(1, "kill")


static func register_expedition_coins(amount: int) -> bool:
	return _add_expedition_progress(amount, "coins")


static func register_expedition_boss() -> bool:
	return _add_expedition_progress(1, "boss")


static func _add_expedition_progress(amount: int, expected_type: String) -> bool:
	if amount <= 0:
		return false
	ensure()
	var expedition := get_expedition()
	if str(expedition["type"]) != expected_type or bool(expedition["completed"]):
		return false
	var target := int(expedition["target"])
	expedition_progress = mini(target, expedition_progress + amount)
	if expedition_progress >= target:
		coins += int(expedition["reward"])
		coins_earned += int(expedition["reward"])
		expedition_stage += 1
		expedition_progress = 0
		expedition_completed = expedition_stage >= EXPEDITION_STAGES.size()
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


static func _load_unlocked_classes(cfg: ConfigFile) -> void:
	var saved: Variant = null
	if cfg.has_section_key("meta", "unlocked_classes"):
		saved = cfg.get_value("meta", "unlocked_classes")
	unlocked_classes.clear()
	if saved is Array:
		unlocked_classes.append("scout")
		for value in saved:
			var id := str(value)
			if id in CLASS_IDS and id not in unlocked_classes:
				unlocked_classes.append(id)
		return
	# Старые сохранения не должны отбирать уже доступные классы.
	if games > 0 or total_kills > 0:
		for id in CLASS_IDS:
			unlocked_classes.append(id)
	else:
		unlocked_classes.append("scout")


static func is_class_unlocked(class_id: String) -> bool:
	ensure()
	return class_id in unlocked_classes


static func get_class_unlock_cost(class_id: String) -> int:
	return int(CLASS_UNLOCK_COSTS.get(class_id, 0))


static func unlock_class(class_id: String) -> bool:
	ensure()
	if class_id not in CLASS_IDS or class_id in unlocked_classes:
		return false
	var cost := get_class_unlock_cost(class_id)
	if cost <= 0 or coins < cost:
		return false
	coins -= cost
	unlocked_classes.append(class_id)
	save()
	return true


static func _normalize_class(value: String) -> String:
	if value in CLASS_IDS and value in unlocked_classes:
		return value
	return "scout"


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
