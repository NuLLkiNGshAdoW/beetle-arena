extends SceneTree

const MenuScene = preload("res://menu.tscn")
const MainScene = preload("res://main.tscn")
const TestResult = preload("res://tests/test_result.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _check_touch_targets(node: Node) -> void:
	if node is Button:
		var button := node as Button
		_check(
			button.custom_minimum_size.y >= 96.0,
			"button touch target is too small: %s (%s)" % [button.text, str(button.custom_minimum_size)]
		)
	for child in node.get_children():
		_check_touch_targets(child)


func _check_scroll_bottom(panel: Control, panel_name: String) -> void:
	var scroll := panel.get_child(0) as ScrollContainer
	if scroll == null or scroll.get_child_count() == 0:
		return
	var center := scroll.get_child(0) as CenterContainer
	var card := center.get_child(0) as PanelContainer
	var box := card.get_child(0) as VBoxContainer
	if box.get_child_count() == 0:
		return
	var last_control := box.get_child(box.get_child_count() - 1) as Control
	var scrollbar := scroll.get_v_scroll_bar()
	scroll.scroll_vertical = maxi(0, int(scrollbar.max_value - scrollbar.page))
	await process_frame
	_check(
		scroll.get_global_rect().intersects(last_control.get_global_rect()),
		"%s last control is not reachable at the bottom of its scroll area" % panel_name
	)


func _test_dynamic_joystick(joystick, viewport_size: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.index = 1
	touch.position = Vector2(viewport_size.x * 0.68, viewport_size.y * 0.64)
	joystick._input(touch)
	_check(joystick._active, "floating joystick did not activate at the touch point")
	_check(
		joystick._base_pos.is_equal_approx(touch.position),
		"floating joystick did not appear where the screen was touched"
	)

	var drag := InputEventScreenDrag.new()
	drag.index = touch.index
	drag.position = joystick._base_pos + Vector2(joystick.outer_radius, 0.0)
	joystick._input(drag)
	_check(joystick.get_direction().x > 0.8, "joystick drag did not produce movement")

	touch.pressed = false
	joystick._input(touch)
	_check(not joystick._active and joystick.get_direction() == Vector2.ZERO, "joystick did not hide and reset on release")

	touch.pressed = true
	touch.index = 2
	touch.position = Vector2(viewport_size.x * 0.24, viewport_size.y * 0.62)
	joystick._input(touch)
	_check(
		joystick._active and joystick._base_pos.is_equal_approx(touch.position),
		"joystick did not relocate to the next touch"
	)
	touch.pressed = false
	joystick._input(touch)


func _test_viewport(size: Vector2i, language: String) -> void:
	SaveData.language = language
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)

	var menu := MenuScene.instantiate()
	viewport.add_child(menu)
	await process_frame
	await process_frame
	menu._show_main()
	_check_touch_targets(menu)
	_check(not menu._challenge_label.text.is_empty(), "%s challenge text is empty" % language)
	_check(not menu._expedition_label.text.is_empty(), "%s expedition text is empty" % language)
	_check(not menu._controls_hint.text.is_empty(), "%s movement instructions are empty" % language)
	_check(not menu._arena_main_button.text.is_empty(), "%s arena selection is empty" % language)
	var selected_arena := SaveData.selected_arena
	for arena_id in SaveData.ARENA_IDS:
		SaveData.selected_arena = arena_id
		menu._refresh_arena_button()
		_check(menu._arena_main_button.icon != null, "%s arena has no icon: %s" % [language, arena_id])
	SaveData.selected_arena = selected_arena
	menu._refresh_arena_button()
	_check(
		menu._brand_mascot.texture != null and menu._brand_mascot.get_global_rect().size.x > 0.0,
		"%s menu brand mascot is missing" % language
	)

	menu._show_classes()
	for class_id in menu._class_buttons.keys():
		var button: Button = menu._class_buttons[class_id]
		_check(not button.text.is_empty(), "%s class button has no text" % language)
		_check(button.icon != null, "%s class has no sprite icon: %s" % [language, str(class_id)])

	for panel_data in [
		{"name": "_main_panel", "control": menu._main_panel},
		{"name": "_records_panel", "control": menu._records_panel},
		{"name": "_settings_panel", "control": menu._settings_panel},
		{"name": "_shop_panel", "control": menu._shop_panel},
		{"name": "_achievements_panel", "control": menu._achievements_panel},
		{"name": "_profiles_panel", "control": menu._profiles_panel},
		{"name": "_classes_panel", "control": menu._classes_panel},
	]:
		var panel_name := str(panel_data["name"])
		var panel := panel_data["control"] as Control
		var scroll := panel.get_child(0) as ScrollContainer if panel != null else null
		_check(scroll != null, "%s is not vertically scrollable" % panel_name)
		if scroll != null:
			var scroll_size := scroll.get_global_rect().size
			var visible_size := viewport.get_visible_rect().size
			_check(
				scroll_size.x <= visible_size.x + 1.0,
				"%s exceeds viewport %s; got %s" % [panel_name, str(visible_size), str(scroll_size)]
			)
			_check(
				scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
				"%s allows horizontal scrolling" % panel_name
			)
	menu._show_settings()
	await process_frame
	await _check_scroll_bottom(menu._settings_panel, "settings %s" % str(size))
	var settings_scroll := menu._settings_panel.get_child(0) as ScrollContainer
	if size.y < 1280 and settings_scroll != null:
		var scrollbar := settings_scroll.get_v_scroll_bar()
		_check(
			scrollbar.max_value > scrollbar.page,
			"settings do not scroll on short viewport %s" % str(size)
		)
	menu._show_main()
	await process_frame
	await _check_scroll_bottom(menu._main_panel, "main menu %s" % str(size))
	menu._show_records()
	_check(not menu._arena_records_label.text.is_empty(), "%s arena records are empty" % language)

	menu.free()
	SaveData.games = 1
	var main := MainScene.instantiate()
	viewport.add_child(main)
	await process_frame
	await process_frame
	var selected_class := SaveData.selected_class
	for class_id in SaveData.CLASS_IDS:
		main.player.apply_class_preset(class_id)
		_check(
			main.player._sprite == GameSprites.get_sprite("player_" + class_id),
			"%s player sprite did not update for class %s" % [language, class_id]
		)
	main.player.apply_class_preset(selected_class)
	_check_touch_targets(main.hud)

	var viewport_size := main.get_viewport().get_visible_rect().size
	_check(
		main.joystick.dynamic_mode,
		"movement joystick should float to the current touch position"
	)
	_test_dynamic_joystick(main.joystick, viewport_size)
	main.hud.show_pause_menu()
	_check(
		main.hud._pause_overlay.get_global_rect().size.is_equal_approx(viewport_size),
		"pause overlay does not fill the viewport"
	)
	main.hud._on_resume_button_pressed()

	main.pending_levelups = 1
	main._show_levelup()
	await process_frame
	_check_touch_targets(main.hud)
	_check(
		main.hud._upgrade_overlay.get_global_rect().size.is_equal_approx(viewport_size),
		"upgrade overlay does not fill the viewport"
	)

	main.hud.show_game_over(123456, 123, 361.0, 123456, 7, 42, "Piercing ×2", true)
	await process_frame
	_check_touch_targets(main.hud)
	_check(main.hud._save_build_button.visible, "%s game-over screen hides the build save button" % language)
	_check(
		main.hud._gameover_stats.text.contains("%s: 7" % Localization.text("level", language)),
		"%s game-over recap omits the reached level" % language
	)
	_check(
		main.hud._gameover_stats.text.contains("+42"),
		"%s game-over recap omits run earnings" % language
	)
	_check(
		main.hud._gameover_stats.text.contains("Piercing ×2"),
		"%s game-over recap omits the selected build" % language
	)
	_check(
		main.hud._gameover_overlay.get_global_rect().size.is_equal_approx(viewport_size),
		"game-over overlay does not fill the viewport"
	)
	paused = false
	main.queue_free()
	viewport.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	SaveData.ensure()
	for size in [
		Vector2i(360, 640),
		Vector2i(600, 960),
		Vector2i(720, 1280),
		Vector2i(1024, 1366),
	]:
		for language in ["ru", "en"]:
			await _test_viewport(size, language)
	await process_frame
	TestResult.finish(self, _failures, "ALL_UI_TESTS_OK", "UI_TESTS_FAILED")
