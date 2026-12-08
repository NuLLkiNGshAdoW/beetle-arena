extends SceneTree

const MainScene = preload("res://main.tscn")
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


func _run() -> void:
	SaveData.ensure()
	SaveData.games = 0
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	_check(main.hud._tutorial_overlay.visible and paused, "first run did not show the onboarding tutorial")
	main.hud._on_tutorial_start_pressed()
	_check(not paused and not main.hud._tutorial_overlay.visible, "tutorial did not resume the first run")

	main.hud._on_pause_button_pressed()
	_check(paused and main.hud._pause_overlay.visible, "pause button did not pause the run")
	main.hud._on_pause_button_pressed()
	_check(not paused and not main.hud._pause_overlay.visible, "pause button did not resume the run")

	main.pending_levelups = 1
	main._show_levelup()
	_check(main._choosing and paused, "level-up did not pause for a choice")
	var original_upgrade_ids: Array[String] = []
	for id in main._pending_upgrade_titles.keys():
		original_upgrade_ids.append(str(id))
	var upgrade_buttons: Array[Button] = main.hud._upgrade_buttons
	_check(not upgrade_buttons.is_empty(), "level-up did not offer any upgrades")
	main.hud._process(0.3)
	_check(not main.hud._reroll_button.disabled, "free reroll was not offered")
	main.hud.upgrade_reroll_requested.emit()
	_check(main._upgrade_reroll_used, "reroll did not consume the run's free reroll")
	_check(main.pending_levelups == 1 and main._choosing and paused, "reroll consumed the pending level-up")
	var rerolled_upgrade_ids: Array[String] = []
	for id in main._pending_upgrade_titles.keys():
		rerolled_upgrade_ids.append(str(id))
	var repeated_upgrade_found := false
	for id in rerolled_upgrade_ids:
		repeated_upgrade_found = repeated_upgrade_found or id in original_upgrade_ids
	_check(not repeated_upgrade_found, "reroll repeated one of the previous choices")
	main.hud._upgrade_input_lock = 0.0
	main.hud._reroll_button.disabled = false
	main.hud.upgrade_reroll_requested.emit()
	_check(
		main._pending_upgrade_titles.keys().size() == rerolled_upgrade_ids.size()
			and not main.hud._reroll_available,
		"reroll was available more than once"
	)
	main.hud._upgrade_input_lock = 0.0
	if not upgrade_buttons.is_empty():
		main.hud._upgrade_buttons[0].disabled = false
		main.hud._upgrade_buttons[0].pressed.emit()
		_check(main.pending_levelups == 0, "chosen upgrade did not consume the pending level-up")
		_check(not main._choosing and not paused, "choosing an upgrade did not resume the run")
		_check(main._run_build_names.size() == 1, "selected upgrade was not added to the run build")
		_check(main._run_build_ids.size() == 1, "selected upgrade ID was not recorded")
		main._on_build_save_requested()
		_check(
			SaveData.get_selected_build_blueprint() == main._run_build_ids
				and SaveData.use_build_blueprint,
			"run build could not be saved as an active blueprint"
		)

	main.time_alive = 75.0
	main.kills = 10
	main.level = 3
	main.score = 500
	main._on_player_died(Vector2.ZERO, 0)
	_check(main.game_over and not main.spawner.is_running, "death did not stop the run")
	await create_timer(1.0).timeout
	_check(main.hud._gameover_overlay.visible and paused, "death did not show the game-over screen")
	_check(
		SaveData.get_arena_record(main.arena.map_id)
			== {"time": 75.0, "kills": 10, "score": 500},
		"game-over did not record stats for the selected arena"
	)

	main.hud.restart_pressed.emit()
	await process_frame
	await process_frame
	_check(current_scene != null and current_scene.name == "Main", "restart did not reload the game scene")
	if current_scene == null:
		TestResult.finish(self, _failures, "ALL_GAME_FLOW_TESTS_OK", "GAME_FLOW_TESTS_FAILED")
		return
	_check(
		not current_scene.hud._tutorial_overlay.visible,
		"onboarding tutorial repeated after the first run"
	)

	var restarted_main := current_scene
	restarted_main.hud.menu_pressed.emit()
	await process_frame
	await process_frame
	_check(
		current_scene != null and current_scene.scene_file_path == "res://menu.tscn",
		"menu action did not return to the main menu"
	)

	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await process_frame
		await process_frame
	TestResult.finish(self, _failures, "ALL_GAME_FLOW_TESTS_OK", "GAME_FLOW_TESTS_FAILED")
