extends SceneTree

const MainScene = preload("res://main.tscn")
const Arena = preload("res://scripts/arena.gd")
const TestResult = preload("res://tests/test_result.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _run() -> void:
	SaveData.ensure()
	SaveData.games = 1
	SaveData.sound_on = false
	var main = MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame

	# 1. Компас создаётся и получает игрока с камерой.
	_check(main.target_compass != null, "target compass missing")
	_check(main.get_node_or_null("CompassLayer/TargetCompass") != null, "compass layer not in scene")
	_check(main.target_compass.player_node == main.player, "compass player not connected")

	# 2. Зона перегрузки спавнится в пределах арены.
	main._spawn_overload_zone()
	var zones := get_nodes_in_group("overload_zones")
	_check(zones.size() == 1, "overload zone not spawned")
	var zone = zones[0]
	_check(zone.buff_type in ["fire_boost", "shield"], "unexpected overload buff " + str(zone.buff_type))
	var half := float(Arena.HALF)
	_check(
		absf(zone.global_position.x) <= half and absf(zone.global_position.y) <= half,
		"overload zone outside arena"
	)

	# 3. Зарядка зоны выдаёт бафф и удаляет зону.
	var buff_type: String = zone.buff_type
	zone._player_inside = true
	zone._charge_progress = zone.charge_required
	await process_frame
	await process_frame
	await process_frame
	_check(not is_instance_valid(zone), "overload zone not freed after charge")
	if buff_type == "fire_boost":
		_check(main.player.overload_fire_timer > 0.0, "fire overload not applied")
	else:
		_check(main.player.overload_shield_timer > 0.0, "shield overload not applied")
		_check(main.player._overload_shield_hp > 0, "shield overload hp not applied")

	# 4. Прямое применение баффов и поглощение урона щитом.
	main.player.apply_overload_buff("fire_boost", 3.0)
	_check(main.player.overload_fire_timer >= 2.9, "fire overload duration")
	main.player.apply_overload_buff("shield", 3.0)
	_check(main.player.overload_shield_timer >= 2.9, "shield overload duration")
	var hp_before: int = main.player.hp
	main.player._invuln_timer = 0.0
	main.player.take_damage(10)
	_check(main.player.hp == hp_before, "overload shield did not absorb damage")

	# 5. Полоса босса видна сразу после спавна, а не после первого урона.
	var boss = main.spawner.spawn_boss()
	await process_frame
	await process_frame
	_check(boss != null and is_instance_valid(boss), "boss not spawned")
	_check(main.hud._boss_panel.visible, "boss bar hidden on spawn")
	if boss != null and is_instance_valid(boss):
		var boss_title := Localization.text("boss_guardian", SaveData.language)
		_check(boss.get_boss_role_key() == "boss_guardian", "boss role was not assigned")
		_check(main.hud._boss_name_label.text == boss_title, "boss role was not shown in the HUD")
		_check(
			main.hud._boss_icon.visible and main.hud._boss_icon.texture == boss.get_boss_sprite(),
			"boss role portrait was not shown in the HUD"
		)
		boss.boss_phase = 2
		main._on_boss_damaged(boss.hp, boss.max_hp, 0, boss)
		_check(
			main.hud._boss_name_label.text.contains(Localization.text("boss_phase", SaveData.language) % 2),
			"boss phase was not shown in the HUD"
		)

	for pooled_bullet in main._bullet_pool:
		if is_instance_valid(pooled_bullet):
			pooled_bullet.free()
	main._bullet_pool.clear()
	current_scene = null
	main.free()
	await process_frame
	await process_frame

	TestResult.finish(self, _failures, "ALL_OVERLOAD_TESTS_OK", "OVERLOAD_TESTS_FAILED")
