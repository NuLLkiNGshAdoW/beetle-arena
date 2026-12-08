extends SceneTree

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
	SaveData.loaded = false
	SaveData.reset_runtime_values()
	SaveData.ensure()

	SaveData.coins = SaveData.get_class_unlock_cost("gunner") - 1
	var insufficient_funds := SaveData.coins
	_check(not SaveData.unlock_class("gunner"), "class unlocked without enough coins")
	_check(SaveData.coins == insufficient_funds, "failed purchase spent coins")
	SaveData.coins += 1
	_check(SaveData.unlock_class("gunner"), "class not unlocked with exact cost")
	_check(SaveData.coins == 0, "successful purchase did not deduct exact cost")
	_check(not SaveData.unlock_class("gunner"), "class purchased more than once")
	SaveData.selected_class = "gunner"
	SaveData.save()
	SaveData.loaded = false
	SaveData.ensure()
	_check(SaveData.is_class_unlocked("gunner"), "class unlock not persisted")
	_check(SaveData.selected_class == "gunner", "selected class not persisted")

	var expected_types := ["kill", "survive", "coins", "boss"]
	for index in expected_types.size():
		var challenge := SaveData.get_challenge_for_date(index)
		_check(
			str(challenge.get("type", "")) == expected_types[index],
			"daily challenge rotation at index %d" % index
		)

	var daily := SaveData.get_daily_challenge()
	var challenge_type := str(daily["type"])
	var target := int(daily["target"])
	var reward := int(daily["reward"])
	SaveData.challenge_progress = target - 1
	SaveData.challenge_completed = false
	SaveData.coins = 0
	SaveData.coins_earned = 0
	SaveData._challenge_time_accum = 0.0

	var completed := false
	match challenge_type:
		"kill":
			completed = SaveData.register_challenge_kill()
		"survive":
			completed = SaveData.register_challenge_time(1.0)
		"coins":
			completed = SaveData.register_challenge_coins(1)
		"boss":
			completed = SaveData.register_challenge_boss()
		_:
			_check(false, "unknown daily challenge type: " + challenge_type)

	_check(completed, "daily challenge did not complete")
	_check(SaveData.challenge_completed, "daily completion was not persisted in memory")
	_check(SaveData.challenge_progress == target, "daily progress did not reach target")
	_check(SaveData.coins == reward, "daily reward not granted")

	var duplicate_completion := false
	match challenge_type:
		"kill":
			duplicate_completion = SaveData.register_challenge_kill()
		"survive":
			duplicate_completion = SaveData.register_challenge_time(1.0)
		"coins":
			duplicate_completion = SaveData.register_challenge_coins(1)
		"boss":
			duplicate_completion = SaveData.register_challenge_boss()
	_check(not duplicate_completion, "completed daily challenge granted a second reward")
	_check(SaveData.coins == reward, "duplicate completion changed coin balance")

	SaveData.expedition_stage = 0
	SaveData.expedition_progress = 0
	SaveData.expedition_completed = false
	SaveData.coins = 0
	SaveData.coins_earned = 0
	for _kill in 24:
		_check(not SaveData.register_expedition_kill(), "expedition finished before its kill target")
	_check(
		int(SaveData.get_expedition()["progress"]) == 24,
		"expedition kill progress did not persist across events"
	)
	_check(SaveData.register_expedition_kill(), "expedition kill stage did not complete")
	_check(SaveData.expedition_stage == 1, "expedition did not advance to the coin stage")
	_check(SaveData.coins == 40, "expedition kill reward was not granted")
	_check(not SaveData.register_expedition_coins(199), "expedition coin stage finished early")
	_check(SaveData.register_expedition_coins(1), "expedition coin stage did not complete")
	_check(SaveData.expedition_stage == 2, "expedition did not advance to the boss stage")
	_check(SaveData.register_expedition_boss(), "expedition boss stage did not complete")
	_check(SaveData.expedition_completed, "expedition did not mark the final stage complete")
	_check(SaveData.coins == 200, "expedition milestone rewards were incorrect")
	_check(not SaveData.register_expedition_boss(), "completed expedition granted another reward")
	_check(SaveData.coins == 200, "completed expedition changed the coin balance")
	SaveData.loaded = false
	SaveData.ensure()
	_check(SaveData.expedition_completed, "expedition completion did not persist")
	_check(SaveData.expedition_stage == SaveData.EXPEDITION_STAGES.size(), "saved expedition stage is incorrect")

	TestResult.finish(self, _failures, "ALL_PROGRESSION_TESTS_OK", "PROGRESSION_TESTS_FAILED")
