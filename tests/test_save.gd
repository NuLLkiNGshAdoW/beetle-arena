extends SceneTree

const SaveData = preload("res://scripts/save_data.gd")

const FILES := [
	"save.cfg", "save.cfg.backup",
	"meta.cfg", "meta.cfg.backup",
	"slot_1.cfg", "slot_1.cfg.backup",
	"slot_2.cfg", "slot_2.cfg.backup",
	"slot_3.cfg", "slot_3.cfg.backup",
]

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _remove_file(file_name: String) -> void:
	var path := "user://" + file_name
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _clean() -> void:
	for file_name in FILES:
		_remove_file(file_name)


func _reset_static() -> void:
	SaveData.loaded = false
	SaveData.sound_on = true
	SaveData.vibration_on = true
	SaveData.difficulty = "normal"
	SaveData.quality = "medium"
	SaveData.language = "ru"
	SaveData.active_slot = 1
	SaveData.reset_runtime_values()


func _cfg(path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	_check(err == OK, "cannot load " + path)
	return cfg


func _run() -> void:
	print("START save tests")
	# 1. Чистый старт создаёт meta и slot_1.
	_clean()
	_reset_static()
	SaveData.ensure()
	_check(FileAccess.file_exists("user://meta.cfg"), "meta.cfg not created")
	_check(FileAccess.file_exists("user://slot_1.cfg"), "slot_1.cfg not created")
	print("PASS fresh start")

	# 2. Настройки глобальные, прогресс — в слоте.
	SaveData.coins = 123
	SaveData.selected_class = "rhino"
	SaveData.language = "en"
	SaveData.difficulty = "hard"
	SaveData.save()
	_check(str(_cfg("user://meta.cfg").get_value("settings", "language", "")) == "en", "language not in meta")
	_check(int(_cfg("user://slot_1.cfg").get_value("meta", "coins", 0)) == 123, "coins not in slot")
	print("PASS global settings + slot progress")

	# 3. Переключение профиля сохраняет настройки и активный слот.
	SaveData.set_active_slot(2)
	_check(SaveData.active_slot == 2, "active slot not switched")
	_check(SaveData.coins == 0, "slot 2 should start empty")
	_check(SaveData.language == "en", "language leaked from profile")
	_check(int(_cfg("user://meta.cfg").get_value("profile", "active_slot", 0)) == 2, "meta active slot")
	SaveData.coins = 50
	SaveData.save()
	print("PASS profile switch")

	# 4. Имитация перезапуска приложения.
	SaveData.loaded = false
	SaveData.ensure()
	_check(SaveData.active_slot == 2, "active slot lost after restart")
	_check(SaveData.coins == 50, "slot 2 progress lost after restart")
	_check(SaveData.language == "en", "global settings lost after restart")
	print("PASS restart keeps active slot")

	# 5. Возврат на первый профиль.
	SaveData.set_active_slot(1)
	_check(SaveData.coins == 123, "slot 1 progress lost")
	_check(SaveData.selected_class == "rhino", "slot 1 class lost")
	print("PASS switch back")

	# 6. Backup хранит предыдущую версию, а не текущую.
	SaveData.coins = 555
	SaveData.save()
	SaveData.coins = 777
	SaveData.save()
	var backup := _cfg("user://slot_1.cfg.backup")
	_check(int(backup.get_value("meta", "coins", 0)) == 555, "backup should keep previous save")
	var main_cfg := _cfg("user://slot_1.cfg")
	_check(int(main_cfg.get_value("meta", "coins", 0)) == 777, "main save should be current")
	print("PASS backup keeps previous state")

	# 7. Повреждённый слот восстанавливается из backup.
	var broken := FileAccess.open("user://slot_1.cfg", FileAccess.WRITE)
	broken.store_string("not a config file")
	broken.close()
	SaveData.loaded = false
	SaveData.coins = 0
	SaveData.ensure()
	_check(SaveData.coins == 555, "corrupted slot not restored from backup")
	print("PASS corrupted slot restore")

	# 8. Миграция старого save.cfg (без meta и слотов).
	_clean()
	_reset_static()
	var legacy := ConfigFile.new()
	legacy.set_value("profile", "active_slot", 1)
	legacy.set_value("settings", "language", "en")
	legacy.set_value("meta", "coins", 77)
	legacy.save("user://save.cfg")
	SaveData.ensure()
	_check(SaveData.active_slot == 1, "legacy active slot")
	_check(SaveData.coins == 77, "legacy progress not migrated")
	_check(SaveData.language == "en", "legacy settings not migrated")
	_check(FileAccess.file_exists("user://slot_1.cfg"), "legacy progress not written to slot")
	_check(FileAccess.file_exists("user://meta.cfg"), "legacy settings not written to meta")
	print("PASS legacy migration")

	# 9. Определение активного слота по старым slot-файлам.
	_clean()
	_reset_static()
	legacy = ConfigFile.new()
	legacy.set_value("profile", "active_slot", 2)
	legacy.set_value("settings", "language", "en")
	legacy.save("user://save.cfg")
	var slot2 := ConfigFile.new()
	slot2.set_value("profile", "active_slot", 2)
	slot2.set_value("meta", "coins", 44)
	slot2.save("user://slot_2.cfg")
	SaveData.ensure()
	_check(SaveData.active_slot == 2, "active slot not detected from slot files")
	_check(SaveData.coins == 44, "detected slot progress not loaded")
	_check(SaveData.language == "en", "settings not migrated during detection")
	print("PASS active slot detection")

	if _failures.is_empty():
		print("ALL_SAVE_TESTS_OK")
	else:
		print("SAVE_TESTS_FAILED count=", _failures.size())
	quit()
