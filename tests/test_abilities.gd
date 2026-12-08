extends SceneTree

const MainScene = preload("res://main.tscn")
const Enemy = preload("res://scripts/enemy.gd")
const SaveData = preload("res://scripts/save_data.gd")
const TestResult = preload("res://tests/test_result.gd")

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
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame

	main.player.apply_class_preset("scout")
	main.player.joystick_dir = Vector2.RIGHT
	_check(main.player.activate_class_ability() == "scout", "scout ability did not activate")
	_check(main.player._dash_timer > 0.0, "scout ability did not start a dash")
	_check(main.player.ability_cooldown_remaining == 14.0, "scout ability cooldown is incorrect")
	_check(
		main.player.collision_mask == (1 | 4 | 8),
		"scout dash should pass through enemies without disabling world collision"
	)
	var scout_hp: int = main.player.hp
	main.player.take_damage(10)
	_check(main.player.hp == scout_hp, "scout dash did not grant brief invulnerability")
	_check(main.player.activate_class_ability().is_empty(), "scout ability activated during cooldown")
	_check(main.player.ability_cooldown_remaining == 14.0, "scout ability activated during cooldown")

	main.player.ability_cooldown_remaining = 0.0
	main.player.apply_class_preset("gunner")
	_check(main.player.activate_class_ability() == "gunner", "gunner ability did not activate")
	_check(main.player._overdrive_timer > 5.0, "gunner overdrive did not activate")
	_check(main.player.ability_cooldown_remaining == 20.0, "gunner ability cooldown is incorrect")

	main.player.ability_cooldown_remaining = 0.0
	main.player.apply_class_preset("rhino")
	var enemy = main.spawner.spawn_enemy(Enemy.Kind.TANK)
	enemy.global_position = main.player.global_position + Vector2(100.0, 0.0)
	enemy._start_telegraph(Enemy.TelegraphState.AIMING_ACID, Vector2.LEFT, 1.0)
	var enemy_hp: int = enemy.hp
	_check(main.player.activate_class_ability() == "rhino", "rhino ability did not activate")
	main._apply_rhino_stomp()
	_check(enemy.hp < enemy_hp, "rhino stomp did not damage nearby enemies")
	_check(enemy._stun_timer > 0.0, "rhino stomp did not stun enemies")
	_check(
		enemy._telegraph_state == Enemy.TelegraphState.NONE,
		"rhino stomp did not interrupt a telegraphed attack"
	)
	_check(not main.hud.has_signal("ability_pressed"), "HUD still exposes a separate combat button")

	main.player.ability_cooldown_remaining = 0.0
	SaveData.selected_class = "rhino"
	_check(
		not main._should_auto_activate_class_ability(),
		"rhino should wait until the stomp can catch multiple threats"
	)
	var second_enemy = main.spawner.spawn_enemy(Enemy.Kind.NORMAL)
	second_enemy.global_position = main.player.global_position + Vector2(-120.0, 0.0)
	_check(main._should_auto_activate_class_ability(), "rhino did not prepare a stomp for a group")

	SaveData.selected_class = "scout"
	main.player.apply_class_preset("scout")
	_check(main._should_auto_activate_class_ability(), "scout does not auto-trigger when threatened")

	SaveData.selected_class = "gunner"
	main.player.apply_class_preset("gunner")
	_check(main._should_auto_activate_class_ability(), "gunner does not auto-trigger near enemies")

	current_scene = null
	main.free()
	await process_frame
	TestResult.finish(self, _failures, "ALL_ABILITY_TESTS_OK", "ABILITY_TESTS_FAILED")
