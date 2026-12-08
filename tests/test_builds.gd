extends SceneTree

const MainScene = preload("res://main.tscn")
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


func _run() -> void:
	SaveData.ensure()
	SaveData.sound_on = false
	var picker = Upgrades.new()
	var harvest_state := {"magnet_radius": 200.0, "regen": 1}
	var harvest_upgrades: Array[Dictionary] = picker.get_available_upgrades(harvest_state)
	_check(
		_contains_upgrade(harvest_upgrades, "synergy_harvest"),
		"magnet and regeneration did not unlock Living Harvest"
	)
	harvest_state["synergy_harvest"] = true
	harvest_upgrades = picker.get_available_upgrades(harvest_state)
	_check(
		not _contains_upgrade(harvest_upgrades, "synergy_harvest"),
		"Living Harvest was offered more than once"
	)

	var deadeye_state := {"crit_chance": 2, "bullet_damage": 27}
	var deadeye_upgrades: Array[Dictionary] = picker.get_available_upgrades(deadeye_state)
	_check(
		_contains_upgrade(deadeye_upgrades, "synergy_deadeye"),
		"critical chance and damage did not unlock Hunter's Focus"
	)
	var focused_choices: Array[Dictionary] = picker.pick_choices(
		{},
		3,
		[],
		["fire_rate", "multishot"]
	)
	_check(
		_contains_upgrade(focused_choices, "fire_rate")
			and _contains_upgrade(focused_choices, "multishot"),
		"build blueprint upgrades were not prioritized in the draft"
	)
	picker.free()

	var main = MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame

	main.player.synergy_harvest = true
	main.player.hp = 50
	main._on_gem_collected(1)
	_check(main.player.hp == 52, "Living Harvest did not heal on crystal pickup")

	main.player.synergy_deadeye = true
	main.player.crit_chance = 10
	main.player.ability_cooldown_remaining = 5.0
	main._on_player_shoot_requested(Vector2.ZERO, Vector2.RIGHT)
	_check(
		is_equal_approx(main.player.ability_cooldown_remaining, 4.65),
		"Hunter's Focus did not reduce ability cooldown on a critical volley"
	)

	current_scene = null
	main.free()
	await process_frame
	await process_frame
	TestResult.finish(self, _failures, "ALL_BUILD_TESTS_OK", "BUILD_TESTS_FAILED")
