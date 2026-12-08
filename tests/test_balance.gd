extends SceneTree

const Balance = preload("res://scripts/balance.gd")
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
	_check(is_equal_approx(Balance.get_enemy_hp_scale(-1.0), 1.0), "negative time HP scale")
	_check(is_equal_approx(Balance.get_enemy_hp_scale(0.0), 1.0), "initial HP scale")
	_check(
		is_equal_approx(Balance.get_enemy_hp_scale(100.0), Balance.MAX_HP_SCALE),
		"HP scale should respect maximum"
	)
	_check(
		is_equal_approx(Balance.get_spawn_interval(0.0), Balance.SPAWN_BASE_INTERVAL),
		"initial spawn interval"
	)
	_check(
		is_equal_approx(Balance.get_spawn_interval(100.0), Balance.SPAWN_MIN_INTERVAL),
		"spawn interval should respect minimum"
	)
	_check(Balance.get_spawn_batch(-1.0) == 1, "initial spawn batch")
	_check(Balance.get_spawn_batch(1.8) == 2, "spawn batch threshold")
	_check(Balance.get_spawn_batch(100.0) == Balance.MAX_SPAWN_BATCH, "spawn batch maximum")
	_check(Balance.get_enemy_coin_reward(Balance.XP_BOSS - 1) == Balance.COIN_NORMAL, "normal coin reward")
	_check(Balance.get_enemy_coin_reward(Balance.XP_BOSS) == Balance.COIN_BOSS, "boss coin reward")

	TestResult.finish(self, _failures, "ALL_BALANCE_TESTS_OK", "BALANCE_TESTS_FAILED")
