extends CanvasLayer

const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")
const GlassStyle = preload("res://scripts/glass_style.gd")
const UPGRADE_ICON_ATLAS_PATH := "res://assets/sprites/upgrade_ability_icons.svg"
const UPGRADE_ICON_CELLS := {
	"chain_lightning": Vector2i(0, 0),
	"toxic_spores": Vector2i(1, 0),
	"explosive_rounds": Vector2i(2, 0),
	"battle_drone": Vector2i(3, 0),
	"frost_rounds": Vector2i(0, 1),
	"vampiric_rounds": Vector2i(1, 1),
	"executioner": Vector2i(2, 1),
	"shockwave": Vector2i(3, 1),
	"reinforced_shell": Vector2i(0, 2),
	"homing_rounds": Vector2i(1, 2),
	"quantum_crystals": Vector2i(2, 2),
	"thorns": Vector2i(3, 2),
	"second_wind": Vector2i(0, 3),
}

signal upgrade_chosen(id: String)
signal upgrade_reroll_requested
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal build_save_requested

var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _score_label: Label
var _timer_label: Label
var _combo_label: Label
var _overload_label: Label
var _boss_panel: PanelContainer
var _boss_icon: TextureRect
var _boss_name_label: Label
var _boss_hp_bar: ProgressBar

var _pause_button: Button
var _pause_overlay: Control
var _upgrade_overlay: Control
var _upgrade_box: VBoxContainer
var _gameover_overlay: Control
var _tutorial_overlay: Control
var _gameover_stats: Label
var _save_build_button: Button
var _toast_box: VBoxContainer

var _was_manually_paused: bool = false
var _upgrade_input_lock: float = 0.0
var _upgrade_buttons: Array[Button] = []
var _reroll_button: Button
var _reroll_available := false
var _upgrade_icon_atlas: Texture2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_upgrade_icon_atlas = _load_upgrade_icon_atlas()
	_build_ui()


func _load_upgrade_icon_atlas() -> Texture2D:
	var atlas_file := FileAccess.open(UPGRADE_ICON_ATLAS_PATH, FileAccess.READ)
	if atlas_file == null:
		push_error("Could not open upgrade icon SVG: %s" % UPGRADE_ICON_ATLAS_PATH)
		return null
	var atlas_image := Image.new()
	var load_error := atlas_image.load_svg_from_string(atlas_file.get_as_text())
	atlas_file.close()
	if load_error != OK:
		push_error("Could not parse upgrade icon SVG: %s" % UPGRADE_ICON_ATLAS_PATH)
		return null
	return ImageTexture.create_from_image(atlas_image)


func _process(delta: float) -> void:
	if _upgrade_input_lock > 0.0:
		_upgrade_input_lock = maxf(0.0, _upgrade_input_lock - delta)
		if _upgrade_input_lock <= 0.0:
			for btn in _upgrade_buttons:
				if is_instance_valid(btn):
					btn.disabled = false
			if is_instance_valid(_reroll_button):
				_reroll_button.disabled = not _reroll_available

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top_panel := Panel.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 12.0
	top_panel.offset_right = -12.0
	top_panel.offset_bottom = 170.0
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_theme_stylebox_override("panel", GlassStyle.button_style("hud"))
	root.add_child(top_panel)

	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_box.offset_left = -260.0
	_toast_box.offset_right = 260.0
	_toast_box.offset_top = 150.0
	_toast_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)

	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.offset_bottom = 150.0
	top_margin.add_theme_constant_override("margin_left", 18)
	top_margin.add_theme_constant_override("margin_right", 18)
	top_margin.add_theme_constant_override("margin_top", 16)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_margin)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_vbox)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	top_vbox.add_child(row1)

	_score_label = Label.new()
	_score_label.text = Localization.text("score", SaveData.language) + ": 0"
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_label.add_theme_font_size_override("font_size", 24)
	_score_label.add_theme_color_override("font_color", Color("f0f3f7"))
	_score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_score_label.add_theme_constant_override("outline_size", 4)
	row1.add_child(_score_label)

	_timer_label = Label.new()
	_timer_label.text = "00:00"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_label.add_theme_font_size_override("font_size", 24)
	_timer_label.add_theme_color_override("font_color", Color("f0f3f7"))
	_timer_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_timer_label.add_theme_constant_override("outline_size", 4)
	row1.add_child(_timer_label)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.custom_minimum_size = Vector2(96, 96)
	_pause_button.add_theme_font_size_override("font_size", 30)
	_style_glass_button(_pause_button)
	_pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_button.pressed.connect(_on_pause_button_pressed)
	row1.add_child(_pause_button)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(0, 24)
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", _make_hud_bar_style(Color("202633")))
	_hp_bar.add_theme_stylebox_override("fill", _make_hud_bar_style(Color("72bd46")))
	top_vbox.add_child(_hp_bar)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 14)
	_xp_bar.max_value = 100
	_xp_bar.value = 0
	_xp_bar.show_percentage = false
	_xp_bar.add_theme_stylebox_override("background", _make_hud_bar_style(Color("202633")))
	_xp_bar.add_theme_stylebox_override("fill", _make_hud_bar_style(Color("4fc7d5")))
	top_vbox.add_child(_xp_bar)

	_combo_label = Label.new()
	_combo_label.text = ""
	_combo_label.visible = false
	top_vbox.add_child(_combo_label)

	_overload_label = Label.new()
	_overload_label.text = ""
	_overload_label.visible = false
	_overload_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
	_overload_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overload_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_vbox.add_child(_overload_label)

	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	top_vbox.add_child(_boss_panel)

	var boss_vbox := VBoxContainer.new()
	_boss_panel.add_child(boss_vbox)

	var boss_header := HBoxContainer.new()
	boss_header.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_header.add_theme_constant_override("separation", 8)
	boss_vbox.add_child(boss_header)

	_boss_icon = TextureRect.new()
	_boss_icon.custom_minimum_size = Vector2(44.0, 44.0)
	_boss_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_icon.visible = false
	boss_header.add_child(_boss_icon)

	_boss_name_label = Label.new()
	_boss_name_label.text = Localization.text("boss", SaveData.language)
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_header.add_child(_boss_name_label)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 18)
	_boss_hp_bar.show_percentage = false
	boss_vbox.add_child(_boss_hp_bar)

	_upgrade_overlay = _create_modal_backdrop(root)
	var up_center := CenterContainer.new()
	up_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_overlay.add_child(up_center)

	var up_panel := PanelContainer.new()
	var viewport_size := get_viewport().get_visible_rect().size
	up_panel.custom_minimum_size = Vector2(
		minf(620.0, viewport_size.x - 40.0),
		minf(440.0, viewport_size.y * 0.62)
	)
	up_panel.add_theme_stylebox_override("panel", GlassStyle.button_style("hud"))
	up_center.add_child(up_panel)

	var up_margin := MarginContainer.new()
	up_margin.add_theme_constant_override("margin_left", 24)
	up_margin.add_theme_constant_override("margin_right", 24)
	up_margin.add_theme_constant_override("margin_top", 24)
	up_margin.add_theme_constant_override("margin_bottom", 24)
	up_panel.add_child(up_margin)

	_upgrade_box = VBoxContainer.new()
	_upgrade_box.add_theme_constant_override("separation", 14)
	up_margin.add_child(_upgrade_box)

	_pause_overlay = _create_modal_backdrop(root)
	var p_center := CenterContainer.new()
	p_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(p_center)

	var pause_panel := PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", GlassStyle.button_style("hud"))
	p_center.add_child(pause_panel)

	var p_vbox := VBoxContainer.new()
	p_vbox.custom_minimum_size = Vector2(minf(420.0, get_viewport().get_visible_rect().size.x - 40.0), 0)
	p_vbox.add_theme_constant_override("separation", 16)
	pause_panel.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = Localization.text("pause", SaveData.language)
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_vbox.add_child(p_title)

	var btn_resume := Button.new()
	btn_resume.text = Localization.text("resume", SaveData.language)
	btn_resume.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(btn_resume, true)
	btn_resume.pressed.connect(_on_resume_button_pressed)
	p_vbox.add_child(btn_resume)

	var btn_restart_p := Button.new()
	btn_restart_p.text = Localization.text("restart", SaveData.language)
	btn_restart_p.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(btn_restart_p)
	btn_restart_p.pressed.connect(func() -> void:
		get_tree().paused = false
		restart_pressed.emit()
	)
	p_vbox.add_child(btn_restart_p)

	var btn_menu_p := Button.new()
	btn_menu_p.text = Localization.text("menu", SaveData.language)
	btn_menu_p.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(btn_menu_p)
	btn_menu_p.pressed.connect(func() -> void:
		get_tree().paused = false
		menu_pressed.emit()
	)
	p_vbox.add_child(btn_menu_p)

	_gameover_overlay = _create_modal_backdrop(root)
	var g_center := CenterContainer.new()
	g_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.add_child(g_center)

	var gameover_panel := PanelContainer.new()
	gameover_panel.add_theme_stylebox_override("panel", GlassStyle.button_style("hud"))
	g_center.add_child(gameover_panel)

	var g_vbox := VBoxContainer.new()
	g_vbox.custom_minimum_size = Vector2(minf(460.0, get_viewport().get_visible_rect().size.x - 40.0), 0)
	g_vbox.add_theme_constant_override("separation", 16)
	gameover_panel.add_child(g_vbox)

	var g_title := Label.new()
	g_title.text = Localization.text("game_over", SaveData.language)
	g_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g_vbox.add_child(g_title)

	_gameover_stats = Label.new()
	_gameover_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g_vbox.add_child(_gameover_stats)

	_save_build_button = Button.new()
	_save_build_button.text = Localization.text("build_save_slot", SaveData.language) % 1
	_save_build_button.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(_save_build_button)
	_save_build_button.pressed.connect(func() -> void: build_save_requested.emit())
	g_vbox.add_child(_save_build_button)

	var btn_restart_g := Button.new()
	btn_restart_g.text = Localization.text("replay", SaveData.language)
	btn_restart_g.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(btn_restart_g, true)
	btn_restart_g.pressed.connect(func() -> void:
		get_tree().paused = false
		restart_pressed.emit()
	)
	g_vbox.add_child(btn_restart_g)

	var btn_menu_g := Button.new()
	btn_menu_g.text = Localization.text("menu", SaveData.language)
	btn_menu_g.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(btn_menu_g)
	btn_menu_g.pressed.connect(func() -> void:
		get_tree().paused = false
		menu_pressed.emit()
	)
	g_vbox.add_child(btn_menu_g)

	_tutorial_overlay = _create_modal_backdrop(root)
	var tutorial_center := CenterContainer.new()
	tutorial_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tutorial_overlay.add_child(tutorial_center)

	var tutorial_panel := PanelContainer.new()
	tutorial_panel.custom_minimum_size = Vector2(
		minf(560.0, get_viewport().get_visible_rect().size.x - 40.0),
		0
	)
	tutorial_panel.add_theme_stylebox_override("panel", GlassStyle.button_style("hud"))
	tutorial_center.add_child(tutorial_panel)

	var tutorial_box := VBoxContainer.new()
	tutorial_box.add_theme_constant_override("separation", 20)
	tutorial_panel.add_child(tutorial_box)

	var tutorial_title := Label.new()
	tutorial_title.text = Localization.text("first_run_title", SaveData.language)
	tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_title.add_theme_font_size_override("font_size", 32)
	tutorial_box.add_child(tutorial_title)

	var tutorial_body := Label.new()
	tutorial_body.text = Localization.text("first_run_body", SaveData.language)
	tutorial_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_body.add_theme_font_size_override("font_size", 22)
	tutorial_box.add_child(tutorial_body)

	var tutorial_start := Button.new()
	tutorial_start.text = Localization.text("tutorial_start", SaveData.language)
	tutorial_start.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(tutorial_start, true)
	tutorial_start.pressed.connect(_on_tutorial_start_pressed)
	tutorial_box.add_child(tutorial_start)

func _create_modal_backdrop(parent: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.05, 0.06, 0.09, 0.78)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.visible = false
	rect.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(rect)
	return rect

func _style_glass_button(button: Button, accent: bool = false) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", Color("f0f7ff"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("9ba9b8"))
	var normal_style := "accent" if accent else "normal"
	var hover_style := "accent_hover" if accent else "hover"
	var pressed_style := "accent_pressed" if accent else "pressed"
	button.add_theme_stylebox_override("normal", GlassStyle.button_style(normal_style))
	button.add_theme_stylebox_override("hover", GlassStyle.button_style(hover_style))
	button.add_theme_stylebox_override("pressed", GlassStyle.button_style(pressed_style))
	button.add_theme_stylebox_override("disabled", GlassStyle.button_style("disabled"))

func _make_hud_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = color.lightened(0.2)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 3
	return style

func update_hp(current_hp: int, max_hp: int) -> void:
	_hp_bar.max_value = maxi(1, max_hp)
	_hp_bar.value = clampi(current_hp, 0, max_hp)

func update_xp(current_xp: int, next_level_xp: int) -> void:
	_xp_bar.max_value = maxi(1, next_level_xp)
	_xp_bar.value = clampi(current_xp, 0, next_level_xp)

func update_score_and_time(score: int, elapsed_seconds: float) -> void:
	_score_label.text = "%s: %d" % [Localization.text("score", SaveData.language), score]
	var total_sec := int(floor(elapsed_seconds))
	var mins := floori(float(total_sec) / 60.0)
	var secs := total_sec % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]

func update_combo(count: int, multiplier: float, timer_ratio: float) -> void:
	if count <= 1:
		_combo_label.visible = false
		return
	_combo_label.visible = true
	var timer_percent := maxi(0, mini(100, int(round(timer_ratio * 100.0))))
	_combo_label.text = "%s x%d  %s x%.1f  %d%%" % [
		Localization.text("combo", SaveData.language),
		count,
		Localization.text("score", SaveData.language),
		multiplier,
		timer_percent,
	]

func update_overload_status(fire_time: float, shield_time: float) -> void:
	var parts: Array[String] = []
	if fire_time > 0.0:
		parts.append("%s %.1f" % [Localization.text("overload_fire", SaveData.language), fire_time])
	if shield_time > 0.0:
		parts.append("%s %.1f" % [Localization.text("overload_shield", SaveData.language), shield_time])
	if parts.is_empty():
		_overload_label.visible = false
		return
	_overload_label.visible = true
	_overload_label.text = "%s: %s" % [
		Localization.text("overload", SaveData.language),
		"  •  ".join(parts),
	]

func show_boss_bar(
	boss_name: String,
	current_hp: int,
	max_hp: int,
	boss_sprite: Texture2D = null
) -> void:
	_boss_panel.visible = true
	_boss_name_label.text = boss_name
	_boss_icon.texture = boss_sprite
	_boss_icon.visible = boss_sprite != null
	_boss_hp_bar.max_value = maxi(1, max_hp)
	_boss_hp_bar.value = clampi(current_hp, 0, max_hp)

func hide_boss_bar() -> void:
	_boss_panel.visible = false

func show_upgrade_choices(choices: Array[Dictionary], reroll_available: bool = true) -> void:
	_was_manually_paused = _pause_overlay.visible
	get_tree().paused = true
	_upgrade_overlay.visible = true
	_upgrade_input_lock = 0.28
	_reroll_available = reroll_available
	_reroll_button = null
	_upgrade_buttons.clear()

	for child in _upgrade_box.get_children():
		child.queue_free()

	var header := Label.new()
	header.text = Localization.text("level_up", SaveData.language)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_box.add_child(header)

	for item in choices:
		var id: String = str(item.get("id", ""))
		var title: String = str(item.get("title", id))
		var desc: String = str(item.get("desc", ""))
		var rarity: Dictionary = item.get("rarity", {}) as Dictionary
		var rarity_title: String = str(rarity.get("title", ""))
		var rarity_id: String = str(rarity.get("id", "common"))

		var btn := Button.new()
		btn.text = "%s%s\n%s" % [
			("[" + rarity_title + "] " if rarity_title != "" else ""),
			title,
			desc,
		]
		btn.icon = _get_upgrade_icon(id)
		if btn.icon != null:
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_constant_override("h_separation", 12)
		btn.custom_minimum_size = Vector2(0, 100)
		_style_glass_button(btn)
		btn.disabled = true
		btn.process_mode = Node.PROCESS_MODE_ALWAYS
		match rarity_id:
			"rare":
				btn.modulate = Color(0.75, 0.88, 1.0, 1.0)
			"legendary":
				btn.modulate = Color(1.0, 0.82, 0.36, 1.0)
		btn.pressed.connect(func() -> void:
			_on_upgrade_selected(id)
		)
		_upgrade_box.add_child(btn)
		_upgrade_buttons.append(btn)

	_reroll_button = Button.new()
	_reroll_button.text = Localization.text(
		"reroll_upgrades" if reroll_available else "reroll_used",
		SaveData.language
	)
	_reroll_button.custom_minimum_size = Vector2(0, 96)
	_style_glass_button(_reroll_button)
	_reroll_button.disabled = true
	_reroll_button.process_mode = Node.PROCESS_MODE_ALWAYS
	_reroll_button.pressed.connect(func() -> void:
		if _reroll_available:
			upgrade_reroll_requested.emit()
	)
	_upgrade_box.add_child(_reroll_button)


func _get_upgrade_icon(upgrade_id: String) -> Texture2D:
	if _upgrade_icon_atlas == null or not UPGRADE_ICON_CELLS.has(upgrade_id):
		return null
	var cell: Vector2i = UPGRADE_ICON_CELLS[upgrade_id]
	var atlas := AtlasTexture.new()
	atlas.atlas = _upgrade_icon_atlas
	atlas.region = Rect2(Vector2(cell) * 64.0, Vector2.ONE * 64.0)
	return atlas


func _on_upgrade_selected(id: String) -> void:
	if _upgrade_input_lock > 0.0:
		return
	_upgrade_overlay.visible = false
	if _was_manually_paused:
		get_tree().paused = true
	else:
		get_tree().paused = false
	upgrade_chosen.emit(id)

func show_pause_menu() -> void:
	_pause_overlay.visible = true
	get_tree().paused = true
	pause_pressed.emit()

func _on_pause_button_pressed() -> void:
	if _upgrade_overlay.visible or _gameover_overlay.visible or _tutorial_overlay.visible:
		return
	if _pause_overlay.visible:
		_on_resume_button_pressed()
	else:
		show_pause_menu()

func _on_resume_button_pressed() -> void:
	_pause_overlay.visible = false
	if not _upgrade_overlay.visible:
		get_tree().paused = false
	resume_pressed.emit()

func show_game_over(
	score: int,
	kills: int,
	elapsed_seconds: float,
	best_score: int,
	level_reached: int,
	coins_earned: int,
	build_summary: String,
	build_save_available: bool = false,
	build_slot: int = 0,
	build_saved: bool = false
) -> void:
	_upgrade_overlay.visible = false
	_pause_overlay.visible = false
	_tutorial_overlay.visible = false
	_gameover_overlay.visible = true
	get_tree().paused = true

	var total_sec := int(floor(elapsed_seconds))
	var challenge := SaveData.get_daily_challenge()
	var challenge_result := Localization.text("daily_result_completed")
	if not bool(challenge["completed"]):
		challenge_result = Localization.text("daily_result_progress") % [
			int(challenge["progress"]),
			int(challenge["target"]),
		]
	var expedition := SaveData.get_expedition()
	var expedition_result := Localization.text("expedition_result_complete")
	if not bool(expedition["completed"]):
		expedition_result = Localization.text("expedition_result_progress") % [
			int(expedition["stage"]),
			int(expedition["total"]),
			int(expedition["progress"]),
			int(expedition["target"]),
		]
	var lines: Array[String] = [
		"%s: %d (%s: %d)" % [
			Localization.text("score", SaveData.language),
			score,
			Localization.text("record", SaveData.language),
			best_score,
		],
		"%s: %d" % [Localization.text("kills", SaveData.language), kills],
		"%s: %d" % [Localization.text("level", SaveData.language), level_reached],
		"%s: %02d:%02d" % [
			Localization.text("time", SaveData.language),
			floori(float(total_sec) / 60.0),
			total_sec % 60,
		],
		"%s: +%d" % [Localization.text("coins_earned_run", SaveData.language), coins_earned],
		"%s: %s" % [Localization.text("run_build", SaveData.language), build_summary],
		challenge_result,
		expedition_result,
	]
	_gameover_stats.text = "\n".join(lines)
	_save_build_button.visible = build_save_available
	set_build_saved(build_saved, build_slot)


func set_build_saved(saved: bool, slot: int = 0) -> void:
	if not is_instance_valid(_save_build_button):
		return
	var key := "build_saved_slot" if saved else "build_save_slot"
	_save_build_button.text = Localization.text(key, SaveData.language) % (slot + 1)
	_save_build_button.disabled = saved

func show_first_run_tutorial() -> void:
	_tutorial_overlay.visible = true
	get_tree().paused = true

func _on_tutorial_start_pressed() -> void:
	_tutorial_overlay.visible = false
	get_tree().paused = false

func is_paused() -> bool:
	return (
		_pause_overlay.visible
		or _upgrade_overlay.visible
		or _gameover_overlay.visible
		or _tutorial_overlay.visible
	)


func show_toast(text: String) -> void:
	if _toast_box == null or text.is_empty():
		return
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	_toast_box.add_child(label)
	var tw := label.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(1.6)
	tw.tween_property(label, "modulate:a", 0.0, 0.4)
	tw.tween_callback(label.queue_free)
