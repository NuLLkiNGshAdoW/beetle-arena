extends SceneTree

const MainScene = preload("res://main.tscn")
const Enemy = preload("res://scripts/enemy.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const TestResult = preload("res://tests/test_result.gd")
const SaveData = preload("res://scripts/save_data.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _contains_upgrade(upgrades: Array[Dictionary], id: String) -> bool:
	for upgrade in upgrades:
		if str(upgrade.get("id", "")) == id:
			return true
	return false


func _spawn_test_enemy(main, position: Vector2, hp: int = 200):
	var enemy = main.spawner.spawn_enemy(Enemy.Kind.NORMAL)
	enemy.global_position = position
	enemy.max_hp = hp
	enemy.hp = hp
	enemy.armor_reduction = 0.0
	return enemy


func _run() -> void:
	SaveData.ensure()
	SaveData.games = 1
	SaveData.sound_on = false
	var picker = Upgrades.new()
	var available: Array[Dictionary] = picker.get_available_upgrades({})
	var combat_ability_ids: Array[String] = [
		"chain_lightning",
		"toxic_spores",
		"explosive_rounds",
		"battle_drone",
		"frost_rounds",
		"vampiric_rounds",
		"executioner",
		"shockwave",
		"reinforced_shell",
		"homing_rounds",
		"quantum_crystals",
		"thorns",
		"second_wind",
	]
	for ability_id in combat_ability_ids:
		_check(_contains_upgrade(available, ability_id), "%s was not offered" % ability_id)
		_check(ability_id in SaveData.BUILD_UPGRADE_IDS, "%s cannot be saved in a build" % ability_id)
	_check(
		SaveData.save_build_blueprint(["frost_rounds", "shockwave", "homing_rounds", "second_wind"])
			and SaveData.get_selected_build_blueprint()
				== ["frost_rounds", "shockwave", "homing_rounds", "second_wind"],
		"new combat upgrades were not saved in the selected build"
	)
	var capped_state := {}
	for ability_id in combat_ability_ids:
		capped_state[ability_id] = 3
	available = picker.get_available_upgrades(capped_state)
	for ability_id in combat_ability_ids:
		_check(not _contains_upgrade(available, ability_id), "%s exceeded its level cap" % ability_id)
	available = picker.get_available_upgrades({"second_wind": 1, "second_wind_used": true})
	_check(not _contains_upgrade(available, "second_wind"), "spent second wind was offered again")
	picker.free()

	var main = MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	main.spawner.is_running = false
	var visual_choices: Array[Dictionary] = [
		{"id": "homing_rounds", "title": "Homing rounds", "desc": "Aim for nearby enemies"},
	]
	main.hud.show_upgrade_choices(visual_choices)
	_check(
		not main.hud._upgrade_buttons.is_empty()
			and main.hud._upgrade_buttons[0].icon != null,
		"combat upgrade card did not display its custom sprite"
	)
	main.hud._upgrade_overlay.visible = false
	paused = false

	for ability_id in combat_ability_ids:
		main.player.apply_upgrade(ability_id)
	_check(
		main.player.chain_lightning == 1
			and main.player.toxic_spores == 1
			and main.player.explosive_rounds == 1
			and main.player.battle_drone == 1
			and main.player.frost_rounds == 1
			and main.player.vampiric_rounds == 1
			and main.player.executioner == 1
			and main.player.shockwave == 1
			and main.player.reinforced_shell == 1
			and main.player.homing_rounds == 1
			and main.player.quantum_crystals == 1
			and main.player.thorns == 1
			and main.player.second_wind == 1,
		"combat ability upgrades did not apply"
	)

	var homing_enemy = _spawn_test_enemy(main, Vector2(220.0, 100.0))
	main.player.homing_rounds = 2
	main._spawn_bullet(Vector2.ZERO, Vector2.UP, 10, 0, 0, false, false, 4.0)
	var homing_bullet = main.bullets_root.get_child(main.bullets_root.get_child_count() - 1)
	homing_bullet._process(0.1)
	_check(homing_bullet.velocity.x > 0.0, "homing rounds did not turn toward a target")

	main.xp = 0
	main.player.quantum_crystals = 2
	main._on_gem_collected(10)
	_check(main.xp == 12, "quantum crystals did not increase collected experience")

	var thorn_enemy = _spawn_test_enemy(main, Vector2(50.0, 0.0))
	var thorn_enemy_hp: int = thorn_enemy.hp
	main.player.thorns = 2
	main.player.reinforced_shell = 0
	main.player.hp = 100
	main.player._invuln_timer = 0.0
	main.player.take_damage(10)
	_check(thorn_enemy.hp == thorn_enemy_hp - 2, "thorned shell did not retaliate against nearby enemies")

	main.player.hp = 1
	main.player.second_wind = 1
	main.player._invuln_timer = 0.0
	var expected_second_wind_hp := int(round(float(main.player.max_hp) * 0.32))
	main.player.take_damage(10)
	_check(
		main.player.hp == expected_second_wind_hp
			and not main.game_over
			and main.player.second_wind_used,
		"second wind did not prevent death once (hp=%d, game_over=%s, used=%s)"
				% [main.player.hp, str(main.game_over), str(main.player.second_wind_used)]
	)

	var slow_enemy = _spawn_test_enemy(main, Vector2(260.0, 0.0))
	main.player.frost_rounds = 2
	main._on_bullet_enemy_hit(slow_enemy, 1, slow_enemy.global_position, 0)
	_check(is_equal_approx(slow_enemy._slow_multiplier, 0.76), "cryo rounds did not slow an enemy")
	_check(slow_enemy._slow_sprite != null, "slow status sprite did not load")

	var vampire_enemy = _spawn_test_enemy(main, Vector2(260.0, 80.0))
	main.player.hp = 80
	main.player.vampiric_rounds = 2
	main._vampiric_hit_timer = 0.0
	main._on_bullet_enemy_hit(vampire_enemy, 1, vampire_enemy.global_position, 0)
	_check(main.player.hp == 82, "vampiric rounds did not restore health")

	var execute_enemy = _spawn_test_enemy(main, Vector2(260.0, 160.0), 100)
	execute_enemy.hp = 30
	main.player.executioner = 2
	main._on_bullet_enemy_hit(execute_enemy, 10, execute_enemy.global_position, 0)
	_check(
		execute_enemy.hp == 15,
		"executioner did not boost damage to a weakened enemy (hp=%d)" % execute_enemy.hp
	)

	var shockwave_enemy = _spawn_test_enemy(main, Vector2(100.0, 0.0))
	var shockwave_hp: int = shockwave_enemy.hp
	main.player.shockwave = 1
	main._shockwave_timer = 0.01
	main._update_auto_abilities(0.02)
	_check(shockwave_enemy.hp < shockwave_hp, "shockwave did not damage nearby enemies")
	_check(shockwave_enemy._stun_timer > 0.0, "shockwave did not knock back nearby enemies")

	main.player.hp = 100
	main.player.reinforced_shell = 2
	main.player._invuln_timer = 0.0
	main.player.take_damage(50)
	_check(main.player.hp == 58, "reinforced shell did not reduce incoming damage")

	var poison_enemy = _spawn_test_enemy(main, Vector2(260.0, 0.0))
	main.player.toxic_spores = 2
	main._on_bullet_enemy_hit(poison_enemy, 10, poison_enemy.global_position, 0)
	_check(poison_enemy._poison_duration > 0.0, "toxic rounds did not apply poison")
	_check(poison_enemy._poison_sprite != null, "poison status sprite did not load")
	var poisoned_hp: int = poison_enemy.hp
	poison_enemy._poison_tick_timer = 0.01
	poison_enemy._physics_process(0.02)
	_check(poison_enemy.hp == poisoned_hp - 6, "poison did not deal its periodic damage")

	var primary = _spawn_test_enemy(main, Vector2(420.0, 0.0))
	var nearby = _spawn_test_enemy(main, Vector2(500.0, 0.0))
	main.player.explosive_rounds = 2
	main._on_bullet_enemy_hit(primary, 20, primary.global_position, 0)
	_check(primary.hp == 180, "explosive round did not deal direct damage")
	_check(nearby.hp < nearby.max_hp, "explosive round did not damage a nearby enemy")

	homing_enemy.queue_free()
	thorn_enemy.queue_free()
	slow_enemy.queue_free()
	vampire_enemy.queue_free()
	execute_enemy.queue_free()
	shockwave_enemy.queue_free()
	poison_enemy.queue_free()
	primary.queue_free()
	nearby.queue_free()
	await process_frame
	var chain_targets: Array = [
		_spawn_test_enemy(main, Vector2(300.0, 100.0)),
		_spawn_test_enemy(main, Vector2(420.0, 100.0)),
		_spawn_test_enemy(main, Vector2(540.0, 100.0)),
	]
	main.player.chain_lightning = 2
	main.player.bullet_damage = 30
	main._cast_chain_lightning()
	for target in chain_targets:
		_check(target.hp < target.max_hp, "chain lightning did not reach all chain targets")

	var target_count_before: int = main.bullets_root.get_child_count()
	main.player.battle_drone = 2
	main._fire_battle_drones()
	_check(
		main.bullets_root.get_child_count() == target_count_before + 2,
		"battle drones did not fire one shot each"
	)

	main.set_process(false)
	main.spawner.is_running = false
	current_scene = null
	main.free()
	await process_frame
	await process_frame
	TestResult.finish(self, _failures, "ALL_COMBAT_ABILITY_TESTS_OK", "COMBAT_ABILITY_TESTS_FAILED")
