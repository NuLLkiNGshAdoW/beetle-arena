extends Control

const Sfx = preload("res://scripts/sfx.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")
const PlayerClasses = preload("res://scripts/player_classes.gd")

const GAME_SCENE := "res://main.tscn"

var _main_panel: Control
var _records_panel: Control
var _settings_panel: Control
var _shop_panel: Control
var _achievements_panel: Control
var _classes_panel: Control
var _achievements_label: Label
var _records_label: Label
var _sound_btn: Button
var _vib_btn: Button
var _coins_label: Label
var _shop_buttons: Dictionary = {}
var _difficulty_label: Label
var _difficulty_buttons: Dictionary = {}
var _quality_label: Label
var _quality_buttons: Dictionary = {}
var _profiles_panel: Control
var _profiles_label: Label
var _profile_buttons: Dictionary = {}
var _reset_profile_buttons: Dictionary = {}
var _reset_pending_slot := 0
var _language_label: Label
var _language_buttons: Dictionary = {}
var _challenge_label: Label
var _class_main_button: Button
var _class_label: Label
var _class_buttons: Dictionary = {}


func _ready() -> void:
	SaveData.ensure()
	SaveData.apply_quality()
	Engine.time_scale = 1.0
	get_tree().paused = false
	add_child(Sfx.new())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_menu()
	_show_main()


func _build_menu() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0a0c14")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_main_panel = _make_center_panel()
	var main_box := _main_panel.get_child(0).get_child(0) as VBoxContainer
	main_box.add_theme_constant_override("separation", 24)

	var title := _make_label("BEETLE\nARENA", 96)
	title.add_theme_color_override("font_color", Color("6bbf3a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_box.add_child(title)

	var subtitle := _make_label(Localization.text("subtitle", SaveData.language), 30)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_box.add_child(subtitle)

	_challenge_label = _make_label("", 28)
	_challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_box.add_child(_challenge_label)

	_class_main_button = _make_button("", Vector2(480, 84), 32)
	_class_main_button.pressed.connect(_show_classes)
	main_box.add_child(_class_main_button)

	var play := _make_button(Localization.text("play", SaveData.language), Vector2(480, 130), 54)
	play.pressed.connect(_on_play)
	main_box.add_child(play)

	var records := _make_button(Localization.text("records", SaveData.language), Vector2(480, 100), 38)
	records.pressed.connect(_show_records)
	main_box.add_child(records)

	var shop := _make_button(Localization.text("shop", SaveData.language), Vector2(480, 100), 38)
	shop.pressed.connect(_show_shop)
	main_box.add_child(shop)

	var achievements := _make_button(Localization.text("achievements", SaveData.language), Vector2(480, 100), 38)
	achievements.pressed.connect(_show_achievements)
	main_box.add_child(achievements)

	var settings := _make_button(Localization.text("settings", SaveData.language), Vector2(480, 100), 38)
	settings.pressed.connect(_show_settings)
	main_box.add_child(settings)

	var profiles := _make_button(Localization.text("profiles", SaveData.language), Vector2(480, 100), 38)
	profiles.pressed.connect(_show_profiles)
	main_box.add_child(profiles)

	_records_panel = _make_center_panel()
	var records_box := _records_panel.get_child(0).get_child(0) as VBoxContainer
	records_box.add_theme_constant_override("separation", 30)
	var records_title := _make_label(Localization.text("records_title", SaveData.language), 64)
	records_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_box.add_child(records_title)
	_records_label = _make_label("", 38)
	_records_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_box.add_child(_records_label)
	var records_back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 100), 38)
	records_back.pressed.connect(_show_main)
	records_box.add_child(records_back)

	_settings_panel = _make_center_panel()
	var settings_box := _settings_panel.get_child(0).get_child(0) as VBoxContainer
	settings_box.add_theme_constant_override("separation", 30)
	var settings_title := _make_label(Localization.text("settings_title", SaveData.language), 64)
	settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(settings_title)
	_sound_btn = _make_button("", Vector2(480, 100), 38)
	_sound_btn.pressed.connect(_toggle_sound)
	settings_box.add_child(_sound_btn)
	_vib_btn = _make_button("", Vector2(480, 100), 38)
	_vib_btn.pressed.connect(_toggle_vibration)
	settings_box.add_child(_vib_btn)

	_difficulty_label = _make_label("", 32)
	_difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(_difficulty_label)
	for item in [
		{"id": "easy", "title": Localization.text("easy", SaveData.language)},
		{"id": "normal", "title": Localization.text("normal", SaveData.language)},
		{"id": "hard", "title": Localization.text("hard", SaveData.language)},
	]:
		var difficulty_id := str(item["id"])
		var difficulty_button := _make_button(str(item["title"]), Vector2(480, 82), 34)
		difficulty_button.pressed.connect(_set_difficulty.bind(difficulty_id))
		settings_box.add_child(difficulty_button)
		_difficulty_buttons[difficulty_id] = difficulty_button

	_quality_label = _make_label("", 32)
	_quality_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(_quality_label)
	for item in [
		{"id": "low", "title": "%s: %s" % [Localization.text("quality", SaveData.language), Localization.text("low", SaveData.language)]},
		{"id": "medium", "title": "%s: %s" % [Localization.text("quality", SaveData.language), Localization.text("medium", SaveData.language)]},
		{"id": "high", "title": "%s: %s" % [Localization.text("quality", SaveData.language), Localization.text("high", SaveData.language)]},
	]:
		var quality_id := str(item["id"])
		var quality_button := _make_button(str(item["title"]), Vector2(480, 82), 34)
		quality_button.pressed.connect(_set_quality.bind(quality_id))
		settings_box.add_child(quality_button)
		_quality_buttons[quality_id] = quality_button

	_language_label = _make_label("", 32)
	_language_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(_language_label)
	for item in [
		{"id": "ru", "title": "Русский"},
		{"id": "en", "title": "English"},
	]:
		var language_id := str(item["id"])
		var language_button := _make_button(str(item["title"]), Vector2(480, 82), 34)
		language_button.pressed.connect(_set_language.bind(language_id))
		settings_box.add_child(language_button)
		_language_buttons[language_id] = language_button

	var settings_back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 100), 38)
	settings_back.pressed.connect(_show_main)
	settings_box.add_child(settings_back)

	_build_shop()
	_build_achievements()
	_build_profiles()
	_build_classes()


func _build_shop() -> void:
	_shop_panel = _make_center_panel()
	var shop_box := _shop_panel.get_child(0).get_child(0) as VBoxContainer
	shop_box.add_theme_constant_override("separation", 16)

	var title := _make_label(Localization.text("shop_title", SaveData.language), 58)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_box.add_child(title)

	_coins_label = _make_label("", 36)
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_box.add_child(_coins_label)

	for id in ["max_hp", "start_damage", "start_speed", "start_magnet"]:
		var button := _make_button("", Vector2(520, 94), 28)
		button.pressed.connect(_purchase.bind(id))
		shop_box.add_child(button)
		_shop_buttons[id] = button

	var back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 90), 36)
	back.pressed.connect(_show_main)
	shop_box.add_child(back)


func _build_achievements() -> void:
	_achievements_panel = _make_center_panel()
	var box := _achievements_panel.get_child(0).get_child(0) as VBoxContainer
	box.add_theme_constant_override("separation", 20)

	var title := _make_label(Localization.text("achievements_title", SaveData.language), 58)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_achievements_label = _make_label("", 30)
	_achievements_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_achievements_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_achievements_label.custom_minimum_size = Vector2(620, 280)
	box.add_child(_achievements_label)

	var back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 90), 36)
	back.pressed.connect(_show_main)
	box.add_child(back)


func _build_profiles() -> void:
	_profiles_panel = _make_center_panel()
	var box := _profiles_panel.get_child(0).get_child(0) as VBoxContainer
	box.add_theme_constant_override("separation", 16)

	var title := _make_label(Localization.text("profiles_title", SaveData.language), 58)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_profiles_label = _make_label("", 32)
	_profiles_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_profiles_label)

	for slot in 3:
		var slot_number := slot + 1
		var button := _make_button("", Vector2(520, 82), 30)
		button.pressed.connect(_select_profile.bind(slot_number))
		box.add_child(button)
		_profile_buttons[slot_number] = button
		var reset_button := _make_button(Localization.text("reset_slot", SaveData.language), Vector2(520, 64), 26)
		reset_button.pressed.connect(_request_profile_reset.bind(slot_number))
		box.add_child(reset_button)
		_reset_profile_buttons[slot_number] = reset_button

	var back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 90), 36)
	back.pressed.connect(_show_main)
	box.add_child(back)


func _build_classes() -> void:
	_classes_panel = _make_center_panel()
	var box := _classes_panel.get_child(0).get_child(0) as VBoxContainer
	box.add_theme_constant_override("separation", 16)

	var title := _make_label(Localization.text("class_title", SaveData.language), 58)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_class_label = _make_label(Localization.text("class_hint", SaveData.language), 26)
	_class_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_class_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_label.custom_minimum_size = Vector2(560, 0)
	box.add_child(_class_label)

	for id in SaveData.CLASS_IDS:
		var button := _make_button("", Vector2(560, 132), 30)
		button.pressed.connect(_select_class.bind(id))
		box.add_child(button)
		_class_buttons[id] = button

	var back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 90), 36)
	back.pressed.connect(_show_main)
	box.add_child(back)


func _make_center_panel() -> Control:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	center.add_child(box)
	return root


func _make_button(text: String, minimum_size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.pressed.connect(func() -> void: Sfx.play("click"))
	return button


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	return label


func _hide_panels() -> void:
	for panel in [_main_panel, _records_panel, _settings_panel, _shop_panel, _achievements_panel, _profiles_panel, _classes_panel]:
		if panel != null:
			panel.visible = false


func _show_main() -> void:
	_hide_panels()
	_main_panel.visible = true
	_refresh_challenge()
	_refresh_class_button()


func _show_records() -> void:
	_refresh_records()
	_hide_panels()
	_records_panel.visible = true


func _show_settings() -> void:
	_refresh_settings()
	_hide_panels()
	_settings_panel.visible = true


func _show_shop() -> void:
	_refresh_shop()
	_hide_panels()
	_shop_panel.visible = true


func _show_achievements() -> void:
	_refresh_achievements()
	_hide_panels()
	_achievements_panel.visible = true


func _show_profiles() -> void:
	_refresh_profiles()
	_hide_panels()
	_profiles_panel.visible = true


func _show_classes() -> void:
	_refresh_classes()
	_hide_panels()
	_classes_panel.visible = true


func _refresh_records() -> void:
	var lines: Array[String] = [
		"%s: %s" % [Localization.text("best_time", SaveData.language), SaveData.fmt_time(SaveData.best_time)],
		"%s: %d" % [Localization.text("most_kills", SaveData.language), SaveData.best_kills],
		"%s: %d" % [Localization.text("max_level", SaveData.language), SaveData.best_level],
		"%s: %d" % [Localization.text("games_played", SaveData.language), SaveData.games],
		"%s: %d" % [Localization.text("total_kills", SaveData.language), SaveData.total_kills],
	]
	_records_label.text = "\n".join(lines)


func _refresh_class_button() -> void:
	if _class_main_button == null:
		return
	var data := PlayerClasses.get_localized(SaveData.selected_class, SaveData.language)
	_class_main_button.text = "%s: %s" % [Localization.text("class", SaveData.language), str(data.get("name", ""))]


func _refresh_classes() -> void:
	for id in _class_buttons.keys():
		var button: Button = _class_buttons[id]
		var data := PlayerClasses.get_localized(str(id), SaveData.language)
		var active_suffix := "  — " + Localization.text("active", SaveData.language) if str(id) == SaveData.selected_class else ""
		button.text = "%s%s\n%s" % [str(data.get("name", "")), active_suffix, str(data.get("desc", ""))]
		button.disabled = str(id) == SaveData.selected_class


func _select_class(class_id: String) -> void:
	if class_id not in SaveData.CLASS_IDS:
		return
	SaveData.selected_class = class_id
	SaveData.save()
	_refresh_classes()
	Sfx.play("click")


func _refresh_challenge() -> void:
	var challenge := SaveData.get_daily_challenge()
	var title := Localization.text("daily_challenge", SaveData.language)
	var completed_text := Localization.text("completed", SaveData.language)
	var target_text := Localization.text("daily_target", SaveData.language)
	if bool(challenge["completed"]):
		_challenge_label.text = "%s\n%s — %s" % [title, target_text, completed_text]
	else:
		_challenge_label.text = "%s\n%s: %d/30  •  %d %s" % [
			title,
			target_text,
			int(challenge["progress"]),
			int(challenge["reward"]),
			Localization.text("coins", SaveData.language),
		]


func _refresh_profiles() -> void:
	var active_text := Localization.text("active_profile", SaveData.language)
	_profiles_label.text = "%s: %d" % [active_text, SaveData.active_slot]
	for slot in 3:
		var slot_number := slot + 1
		var button: Button = _profile_buttons[slot_number]
		var slot_text := Localization.text("slot", SaveData.language)
		var active := "  — " + Localization.text("active", SaveData.language)
		button.text = "%s %d%s" % [slot_text, slot_number, active if slot_number == SaveData.active_slot else ""]
		button.disabled = slot_number == SaveData.active_slot
		var reset_button: Button = _reset_profile_buttons[slot_number]
		reset_button.text = Localization.text("reset_slot", SaveData.language)
		reset_button.disabled = false


func _request_profile_reset(slot: int) -> void:
	if _reset_pending_slot == slot:
		_reset_pending_slot = 0
		SaveData.reset_slot(slot)
		_refresh_profiles()
		Sfx.play("gameover")
		return
	_reset_pending_slot = slot
	var reset_button: Button = _reset_profile_buttons[slot]
	reset_button.text = Localization.text("reset_confirm", SaveData.language)


func _select_profile(slot: int) -> void:
	_reset_pending_slot = 0
	SaveData.set_active_slot(slot)
	_refresh_profiles()


func _refresh_achievements() -> void:
	var lines: Array[String] = []
	for id in ["survive_5m", "kill_100", "boss_slayer", "first_purchase", "collector"]:
		var status := Localization.text("unlocked", SaveData.language) if SaveData.is_achievement_unlocked(id) else Localization.text("locked", SaveData.language)
		lines.append("%s — %s" % [Localization.text("ach_" + id, SaveData.language), status])
	_achievements_label.text = "\n".join(lines)


func _refresh_shop() -> void:
	_coins_label.text = "%s: %d" % [Localization.text("coins", SaveData.language), SaveData.coins]
	for id in ["max_hp", "start_damage", "start_speed", "start_magnet"]:
		var button: Button = _shop_buttons[id]
		var title := Localization.text("up_" + id, SaveData.language)
		button.tooltip_text = Localization.text("up_" + id + "_desc", SaveData.language)
		var level := SaveData.get_upgrade_level(id)
		if level >= 10:
			var maximum_text := Localization.text("maximum", SaveData.language)
			button.text = "%s: %d/10\n%s" % [title, level, maximum_text]
			button.disabled = true
		else:
			var purchase_text := Localization.text("buy_for", SaveData.language)
			button.text = ("%s: %d/10\n" + purchase_text) % [title, level, SaveData.get_upgrade_cost(id)]
			button.disabled = SaveData.coins < SaveData.get_upgrade_cost(id)


func _purchase(id: String) -> void:
	if SaveData.purchase_upgrade(id):
		SaveData.check_achievements({"purchase": true})
		Sfx.play("gem")
	else:
		Sfx.play("click")
	_refresh_shop()


func _refresh_settings() -> void:
	var on_text := Localization.text("on", SaveData.language)
	var off_text := Localization.text("off", SaveData.language)
	_sound_btn.text = "%s: %s" % [Localization.text("sound", SaveData.language), on_text if SaveData.sound_on else off_text]
	_vib_btn.text = "%s: %s" % [Localization.text("vibration", SaveData.language), on_text if SaveData.vibration_on else off_text]
	_difficulty_label.text = Localization.text("difficulty", SaveData.language) + ": " + SaveData.get_difficulty_name()
	for id in _difficulty_buttons.keys():
		var button: Button = _difficulty_buttons[id]
		button.disabled = str(id) == SaveData.difficulty
	_quality_label.text = Localization.text("quality", SaveData.language) + ": " + SaveData.get_quality_name()
	for id in _quality_buttons.keys():
		var button: Button = _quality_buttons[id]
		button.disabled = str(id) == SaveData.quality
	_language_label.text = Localization.text("language", SaveData.language) + ": " + ("Русский" if SaveData.language == "ru" else "English")
	for id in _language_buttons.keys():
		var button: Button = _language_buttons[id]
		button.disabled = str(id) == SaveData.language


func _set_difficulty(id: String) -> void:
	if id not in ["easy", "normal", "hard"]:
		return
	SaveData.difficulty = id
	SaveData.save()
	_refresh_settings()


func _set_quality(id: String) -> void:
	if id not in ["low", "medium", "high"]:
		return
	SaveData.quality = id
	SaveData.save()
	SaveData.apply_quality()
	_refresh_settings()


func _set_language(id: String) -> void:
	if id not in ["ru", "en"]:
		return
	SaveData.language = id
	SaveData.save()
	get_tree().reload_current_scene()


func _toggle_sound() -> void:
	SaveData.sound_on = not SaveData.sound_on
	SaveData.save()
	_refresh_settings()


func _toggle_vibration() -> void:
	SaveData.vibration_on = not SaveData.vibration_on
	SaveData.save()
	_refresh_settings()
	if SaveData.vibration_on:
		Input.vibrate_handheld(60)


func _on_play() -> void:
	SaveData.flush()
	get_tree().change_scene_to_file(GAME_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _records_panel.visible or _settings_panel.visible or _shop_panel.visible or _achievements_panel.visible or _profiles_panel.visible or _classes_panel.visible:
			_show_main()
		else:
			get_tree().quit()
