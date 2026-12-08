extends Control

const Sfx = preload("res://scripts/sfx.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")
const PlayerClasses = preload("res://scripts/player_classes.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")
const GlassStyle = preload("res://scripts/glass_style.gd")
const MENU_MASCOT_PATH := "res://assets/sprites/nasty_bug_original.svg"

const GAME_SCENE := "res://main.tscn"

var _main_panel: Control
var _records_panel: Control
var _settings_panel: Control
var _shop_panel: Control
var _achievements_panel: Control
var _classes_panel: Control
var _achievements_label: Label
var _records_label: Label
var _arena_records_label: Label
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
var _expedition_label: Label
var _controls_hint: Label
var _class_main_button: Button
var _arena_main_button: Button
var _build_main_button: Button
var _build_focus_button: Button
var _class_label: Label
var _class_buttons: Dictionary = {}
var _class_confirm_unlock := ""
var _brand_mascot: TextureRect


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
	var bg := TextureRect.new()
	bg.texture = GlassStyle.background_texture()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_add_background_glow(
		Vector2(get_viewport().get_visible_rect().size.x * 0.52 - 190.0, get_viewport().get_visible_rect().size.y * 0.32 - 190.0),
		Vector2(380.0, 380.0),
		Color("38e7d0")
	)
	_add_background_glow(
		Vector2(get_viewport().get_visible_rect().size.x * 0.7 - 175.0, get_viewport().get_visible_rect().size.y * 0.78 - 175.0),
		Vector2(350.0, 350.0),
		Color("6678ff")
	)

	_main_panel = _make_center_panel()
	var main_box := _get_panel_box(_main_panel)
	main_box.add_theme_constant_override("separation", 16)

	var mascot_file := FileAccess.open(MENU_MASCOT_PATH, FileAccess.READ)
	if mascot_file == null:
		push_error("Could not open menu mascot SVG: %s" % MENU_MASCOT_PATH)
		return
	var mascot_image := Image.new()
	var mascot_error := mascot_image.load_svg_from_string(mascot_file.get_as_text(), 0.2)
	mascot_file.close()
	if mascot_error != OK:
		push_error("Could not parse menu mascot SVG: %s" % MENU_MASCOT_PATH)
		return
	var mascot_texture := ImageTexture.create_from_image(mascot_image)

	var title_font_size := int(minf(80.0, get_viewport().get_visible_rect().size.x * 0.14))
	var brand_header := HBoxContainer.new()
	brand_header.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_header.add_theme_constant_override("separation", 4)
	main_box.add_child(brand_header)

	var title := _make_label("BEETLE\nARENA", title_font_size)
	title.add_theme_color_override("font_color", Color("b8fff3"))
	title.add_theme_color_override("font_outline_color", Color("174c61"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand_header.add_child(title)

	_brand_mascot = TextureRect.new()
	_brand_mascot.texture = mascot_texture
	_brand_mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_brand_mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var mascot_size := minf(84.0, get_viewport().get_visible_rect().size.x * 0.16)
	_brand_mascot.custom_minimum_size = Vector2(mascot_size, mascot_size)
	_brand_mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_header.add_child(_brand_mascot)

	var subtitle := _make_label(Localization.text("subtitle", SaveData.language), 24)
	subtitle.add_theme_color_override("font_color", Color("d7e9f7"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.custom_minimum_size.x = maxf(0.0, _available_menu_width() - 40.0)
	main_box.add_child(subtitle)

	_controls_hint = _make_label(Localization.text("controls_hint", SaveData.language), 20)
	_controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_hint.custom_minimum_size.x = maxf(0.0, _available_menu_width() - 40.0)
	_controls_hint.add_theme_color_override("font_color", Color("b9c9d8"))
	main_box.add_child(_controls_hint)

	var challenge_card := PanelContainer.new()
	challenge_card.add_theme_stylebox_override("panel", GlassStyle.button_style("panel"))
	main_box.add_child(challenge_card)
	_challenge_label = _make_label("", 22)
	_challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_challenge_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_challenge_label.custom_minimum_size = Vector2(maxf(0.0, _available_menu_width() - 40.0), 0)
	challenge_card.add_child(_challenge_label)

	var expedition_card := PanelContainer.new()
	expedition_card.add_theme_stylebox_override("panel", GlassStyle.button_style("panel"))
	main_box.add_child(expedition_card)
	_expedition_label = _make_label("", 20)
	_expedition_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_expedition_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_expedition_label.custom_minimum_size = Vector2(maxf(0.0, _available_menu_width() - 40.0), 0)
	expedition_card.add_child(_expedition_label)

	_class_main_button = _make_button("", Vector2(_available_menu_width(), 96), 28)
	_class_main_button.pressed.connect(_show_classes)
	main_box.add_child(_class_main_button)

	_arena_main_button = _make_button("", Vector2(_available_menu_width(), 96), 24)
	_arena_main_button.pressed.connect(_cycle_arena)
	main_box.add_child(_arena_main_button)

	_build_main_button = _make_button("", Vector2(_available_menu_width(), 84), 22)
	_build_main_button.pressed.connect(_cycle_build_blueprint_slot)
	main_box.add_child(_build_main_button)
	_build_focus_button = _make_button("", Vector2(_available_menu_width(), 84), 22)
	_build_focus_button.pressed.connect(_toggle_build_blueprint)
	main_box.add_child(_build_focus_button)

	var play_font_size := int(minf(48.0, get_viewport().get_visible_rect().size.x * 0.075))
	var play := _make_button(Localization.text("play", SaveData.language), Vector2(_available_menu_width(), 120), play_font_size, true)
	play.pressed.connect(_on_play)
	main_box.add_child(play)

	var nav_grid := GridContainer.new()
	nav_grid.columns = 2
	nav_grid.add_theme_constant_override("h_separation", 16)
	nav_grid.add_theme_constant_override("v_separation", 12)
	main_box.add_child(nav_grid)
	var tile_width := maxf(120.0, (_available_menu_width() - 16.0) * 0.5)

	var records := _make_button(Localization.text("records", SaveData.language), Vector2(tile_width, 96), 26)
	records.pressed.connect(_show_records)
	nav_grid.add_child(records)

	var shop := _make_button(Localization.text("shop", SaveData.language), Vector2(tile_width, 96), 26)
	shop.pressed.connect(_show_shop)
	nav_grid.add_child(shop)

	var achievements := _make_button(Localization.text("achievements", SaveData.language), Vector2(tile_width, 96), 26)
	achievements.pressed.connect(_show_achievements)
	nav_grid.add_child(achievements)

	var settings := _make_button(Localization.text("settings", SaveData.language), Vector2(tile_width, 96), 26)
	settings.pressed.connect(_show_settings)
	nav_grid.add_child(settings)

	var profiles := _make_button(Localization.text("profiles", SaveData.language), Vector2(_available_menu_width(), 96), 26)
	profiles.pressed.connect(_show_profiles)
	main_box.add_child(profiles)

	_records_panel = _make_center_panel()
	var records_box := _get_panel_box(_records_panel)
	records_box.add_theme_constant_override("separation", 30)
	var records_title := _make_label(
		Localization.text("records_title", SaveData.language),
		_panel_title_font_size(64)
	)
	records_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_box.add_child(records_title)
	_records_label = _make_label("", 38)
	_records_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_box.add_child(_records_label)
	_arena_records_label = _make_label("", 24)
	_arena_records_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arena_records_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arena_records_label.custom_minimum_size.x = minf(640.0, _available_menu_width())
	records_box.add_child(_arena_records_label)
	var records_back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 100), 38)
	records_back.pressed.connect(_show_main)
	records_box.add_child(records_back)

	_settings_panel = _make_center_panel()
	var settings_box := _get_panel_box(_settings_panel)
	settings_box.add_theme_constant_override("separation", 30)
	var settings_title := _make_label(
		Localization.text("settings_title", SaveData.language),
		_panel_title_font_size(64)
	)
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


func _add_background_glow(glow_position: Vector2, glow_size: Vector2, tint: Color) -> void:
	var glow := TextureRect.new()
	glow.texture = GlassStyle.radial_glow_texture()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.position = glow_position
	glow.size = glow_size
	glow.modulate = tint
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)


func _build_shop() -> void:
	_shop_panel = _make_center_panel()
	var shop_box := _get_panel_box(_shop_panel)
	shop_box.add_theme_constant_override("separation", 16)

	var title := _make_label(
		Localization.text("shop_title", SaveData.language),
		_panel_title_font_size(58)
	)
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
	var box := _get_panel_box(_achievements_panel)
	box.add_theme_constant_override("separation", 20)

	var title := _make_label(
		Localization.text("achievements_title", SaveData.language),
		_panel_title_font_size(58)
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_achievements_label = _make_label("", 30)
	_achievements_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_achievements_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_achievements_label.custom_minimum_size = Vector2(minf(620.0, _available_menu_width()), 280)
	box.add_child(_achievements_label)

	var back := _make_button(Localization.text("back", SaveData.language), Vector2(400, 90), 36)
	back.pressed.connect(_show_main)
	box.add_child(back)


func _build_profiles() -> void:
	_profiles_panel = _make_center_panel()
	var box := _get_panel_box(_profiles_panel)
	box.add_theme_constant_override("separation", 16)

	var title := _make_label(
		Localization.text("profiles_title", SaveData.language),
		_panel_title_font_size(58)
	)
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
	var box := _get_panel_box(_classes_panel)
	box.add_theme_constant_override("separation", 16)

	var title := _make_label(
		Localization.text("class_title", SaveData.language),
		_panel_title_font_size(58)
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_class_label = _make_label(Localization.text("class_hint", SaveData.language), 26)
	_class_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_class_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_label.custom_minimum_size = Vector2(minf(560.0, _available_menu_width()), 0)
	box.add_child(_class_label)

	for id in SaveData.CLASS_IDS:
		var button := _make_button("", Vector2(560, 132), 30)
		button.icon = GameSprites.get_sprite_icon("player_" + str(id))
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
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

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var center := CenterContainer.new()
	center.custom_minimum_size.y = get_viewport().get_visible_rect().size.y
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", GlassStyle.button_style("panel"))
	center.add_child(card)

	var box := VBoxContainer.new()
	card.add_child(box)
	return root


func _get_panel_box(panel: Control) -> VBoxContainer:
	var scroll := panel.get_child(0) as ScrollContainer
	var center := scroll.get_child(0) as CenterContainer
	var card := center.get_child(0) as PanelContainer
	return card.get_child(0) as VBoxContainer


func _available_menu_width() -> float:
	return maxf(0.0, get_viewport().get_visible_rect().size.x - 80.0)


func _panel_title_font_size(preferred: int) -> int:
	return int(minf(float(preferred), get_viewport().get_visible_rect().size.x * 0.09))


func _make_button(text: String, minimum_size: Vector2, font_size: int, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(
		minf(minimum_size.x, _available_menu_width()),
		maxf(minimum_size.y, 96.0)
	)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("eaf7ff"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("87909c"))
	var normal_style := "accent" if accent else "normal"
	var hover_style := "accent_hover" if accent else "hover"
	var pressed_style := "accent_pressed" if accent else "pressed"
	button.add_theme_stylebox_override("normal", GlassStyle.button_style(normal_style))
	button.add_theme_stylebox_override("hover", GlassStyle.button_style(hover_style))
	button.add_theme_stylebox_override("pressed", GlassStyle.button_style(pressed_style))
	button.add_theme_stylebox_override("disabled", GlassStyle.button_style("disabled"))
	button.pressed.connect(func() -> void: Sfx.play("click"))
	return button


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_refresh_expedition()
	_refresh_class_button()
	_refresh_arena_button()
	_refresh_build_button()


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
	_class_confirm_unlock = ""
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
	var arena_lines: Array[String] = [Localization.text("arena_records_title", SaveData.language)]
	for arena_id in SaveData.ARENA_IDS:
		var arena_name := Localization.text("arena_" + arena_id, SaveData.language)
		var record := SaveData.get_arena_record(arena_id)
		arena_lines.append(
			Localization.text("arena_record_line", SaveData.language) % [
				arena_name,
				SaveData.fmt_time(float(record["time"])),
				int(record["kills"]),
				int(record["score"]),
			]
		)
	_arena_records_label.text = "\n".join(arena_lines)


func _refresh_class_button() -> void:
	if _class_main_button == null:
		return
	var data := PlayerClasses.get_localized(SaveData.selected_class, SaveData.language)
	_class_main_button.text = "%s: %s" % [Localization.text("class", SaveData.language), str(data.get("name", ""))]
	_class_main_button.icon = GameSprites.get_sprite_icon("player_" + SaveData.selected_class)
	_class_main_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _refresh_arena_button() -> void:
	if _arena_main_button == null:
		return
	var arena_icon_id := "obstacle_moss"
	match SaveData.selected_arena:
		"crystal_caves":
			arena_icon_id = "obstacle_crystal"
		"magma_forge":
			arena_icon_id = "obstacle_magma"
		"frozen_lab":
			arena_icon_id = "obstacle_ice"
		"hive_ruins":
			arena_icon_id = "obstacle_hive"
	_arena_main_button.icon = GameSprites.get_sprite_icon(arena_icon_id)
	_arena_main_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var arena_name := Localization.text("arena_" + SaveData.selected_arena, SaveData.language)
	var arena_description := Localization.text("arena_" + SaveData.selected_arena + "_desc", SaveData.language)
	_arena_main_button.text = "%s: %s\n%s" % [
		Localization.text("arena", SaveData.language),
		arena_name,
		arena_description,
	]


func _refresh_build_button() -> void:
	if _build_main_button == null:
		return
	var build := SaveData.get_selected_build_blueprint()
	var slot_number := SaveData.selected_build_slot + 1
	if build.is_empty():
		_build_main_button.text = Localization.text("build_slot_empty", SaveData.language) % [
			slot_number,
			SaveData.BUILD_BLUEPRINT_SLOTS,
		]
		_build_focus_button.text = Localization.text("build_focus_none", SaveData.language)
		_build_focus_button.disabled = true
	else:
		_build_main_button.text = Localization.text("build_slot_ready", SaveData.language) % [
			slot_number,
			SaveData.BUILD_BLUEPRINT_SLOTS,
			build.size(),
		]
		_build_focus_button.disabled = false
		var key := "build_focus_on" if SaveData.use_build_blueprint else "build_focus_off"
		_build_focus_button.text = Localization.text(key, SaveData.language)
	_build_main_button.disabled = false


func _cycle_build_blueprint_slot() -> void:
	SaveData.cycle_build_blueprint_slot()
	_refresh_build_button()
	Sfx.play("click")


func _toggle_build_blueprint() -> void:
	if SaveData.toggle_build_blueprint():
		_refresh_build_button()
		Sfx.play("click")


func _cycle_arena() -> void:
	var index := SaveData.ARENA_IDS.find(SaveData.selected_arena)
	if index < 0:
		SaveData.selected_arena = SaveData.ARENA_IDS[0]
	else:
		SaveData.selected_arena = SaveData.ARENA_IDS[(index + 1) % SaveData.ARENA_IDS.size()]
	SaveData.save()
	_refresh_arena_button()
	Sfx.play("click")


func _refresh_classes() -> void:
	for id in _class_buttons.keys():
		var button: Button = _class_buttons[id]
		var data := PlayerClasses.get_localized(str(id), SaveData.language)
		var class_title := str(data.get("name", ""))
		var desc := str(data.get("desc", ""))
		var unlocked := SaveData.is_class_unlocked(str(id))
		if not unlocked:
			var cost := SaveData.get_class_unlock_cost(str(id))
			if _class_confirm_unlock == str(id):
				button.text = "%s\n%s" % [class_title, Localization.text("class_unlock_confirm", SaveData.language)]
				button.modulate = Color(1.0, 0.85, 0.4, 1.0)
			else:
				button.text = "%s\n%s" % [
					class_title,
					Localization.text("class_locked", SaveData.language) % cost,
				]
				button.modulate = Color(0.72, 0.72, 0.72, 1.0)
			button.disabled = false
			continue
		var active_suffix := "  — " + Localization.text("active", SaveData.language) if str(id) == SaveData.selected_class else ""
		button.text = "%s%s\n%s" % [class_title, active_suffix, desc]
		button.disabled = str(id) == SaveData.selected_class
		button.modulate = Color.WHITE


func _select_class(class_id: String) -> void:
	if class_id not in SaveData.CLASS_IDS:
		return
	if not SaveData.is_class_unlocked(class_id):
		if _class_confirm_unlock == class_id:
			_class_confirm_unlock = ""
			if SaveData.unlock_class(class_id):
				SaveData.selected_class = class_id
				SaveData.save()
				Sfx.play("gem")
			else:
				Sfx.play("click")
		else:
			_class_confirm_unlock = class_id
			Sfx.play("click")
		_refresh_classes()
		_refresh_class_button()
		return
	_class_confirm_unlock = ""
	SaveData.selected_class = class_id
	SaveData.save()
	_refresh_classes()
	_refresh_class_button()
	Sfx.play("click")


func _refresh_challenge() -> void:
	var challenge := SaveData.get_daily_challenge()
	var title := Localization.text("daily_challenge", SaveData.language)
	var completed_text := Localization.text("completed", SaveData.language)
	var target := int(challenge["target"])
	var challenge_type := str(challenge["type"])
	var description := Localization.text("challenge_" + challenge_type, SaveData.language)
	if description.contains("%d"):
		description = description % target
	if bool(challenge["completed"]):
		_challenge_label.text = "%s\n%s — %s" % [title, description, completed_text]
	else:
		_challenge_label.text = "%s\n%s: %d/%d  •  %d %s" % [
			title,
			description,
			int(challenge["progress"]),
			target,
			int(challenge["reward"]),
			Localization.text("coins", SaveData.language),
		]


func _refresh_expedition() -> void:
	var expedition := SaveData.get_expedition()
	if bool(expedition["completed"]):
		_expedition_label.text = "%s\n%s" % [
			Localization.text("expedition_title", SaveData.language),
			Localization.text("expedition_complete", SaveData.language),
		]
		return

	var objective_type := str(expedition["type"])
	var objective := Localization.text("expedition_goal_" + objective_type, SaveData.language)
	if objective.contains("%d"):
		objective = objective % int(expedition["target"])
	_expedition_label.text = "%s\n%s • %s\n%s\n%s" % [
		Localization.text("expedition_title", SaveData.language),
		Localization.text("expedition_stage", SaveData.language) % [
			int(expedition["stage"]),
			int(expedition["total"]),
		],
		objective,
		Localization.text("expedition_progress", SaveData.language) % [
			int(expedition["progress"]),
			int(expedition["target"]),
		],
		Localization.text("expedition_reward", SaveData.language) % int(expedition["reward"]),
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
