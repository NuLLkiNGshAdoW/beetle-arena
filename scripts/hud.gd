extends CanvasLayer

const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")

signal upgrade_chosen(id: String)
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed

var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _score_label: Label
var _timer_label: Label
var _combo_label: Label
var _overload_label: Label
var _boss_panel: PanelContainer
var _boss_name_label: Label
var _boss_hp_bar: ProgressBar

var _pause_button: Button
var _pause_overlay: Control
var _upgrade_overlay: Control
var _upgrade_box: VBoxContainer
var _gameover_overlay: Control
var _gameover_stats: Label
var _toast_box: VBoxContainer

var _was_manually_paused: bool = false
var _upgrade_input_lock: float = 0.0
var _upgrade_buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _process(delta: float) -> void:
	if _upgrade_input_lock > 0.0:
		_upgrade_input_lock = maxf(0.0, _upgrade_input_lock - delta)
		if _upgrade_input_lock <= 0.0:
			for btn in _upgrade_buttons:
				if is_instance_valid(btn):
					btn.disabled = false

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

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
	top_margin.offset_bottom = 135.0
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
	row1.add_child(_score_label)

	_timer_label = Label.new()
	_timer_label.text = "00:00"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_timer_label)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.custom_minimum_size = Vector2(56, 44)
	_pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_button.pressed.connect(_on_pause_button_pressed)
	row1.add_child(_pause_button)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(0, 20)
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	top_vbox.add_child(_hp_bar)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 12)
	_xp_bar.max_value = 100
	_xp_bar.value = 0
	_xp_bar.show_percentage = false
	top_vbox.add_child(_xp_bar)

	_combo_label = Label.new()
	_combo_label.text = ""
	_combo_label.visible = false
	top_vbox.add_child(_combo_label)

	_overload_label = Label.new()
	_overload_label.text = ""
	_overload_label.visible = false
	_overload_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
	top_vbox.add_child(_overload_label)

	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	top_vbox.add_child(_boss_panel)

	var boss_vbox := VBoxContainer.new()
	_boss_panel.add_child(boss_vbox)

	_boss_name_label = Label.new()
	_boss_name_label.text = Localization.text("boss", SaveData.language)
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_vbox.add_child(_boss_name_label)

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

	var p_vbox := VBoxContainer.new()
	p_vbox.custom_minimum_size = Vector2(minf(420.0, get_viewport().get_visible_rect().size.x - 40.0), 0)
	p_vbox.add_theme_constant_override("separation", 16)
	p_center.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = Localization.text("pause", SaveData.language)
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_vbox.add_child(p_title)

	var btn_resume := Button.new()
	btn_resume.text = Localization.text("resume", SaveData.language)
	btn_resume.custom_minimum_size = Vector2(0, 64)
	btn_resume.pressed.connect(_on_resume_button_pressed)
	p_vbox.add_child(btn_resume)

	var btn_restart_p := Button.new()
	btn_restart_p.text = Localization.text("restart", SaveData.language)
	btn_restart_p.custom_minimum_size = Vector2(0, 64)
	btn_restart_p.pressed.connect(func() -> void:
		get_tree().paused = false
		restart_pressed.emit()
	)
	p_vbox.add_child(btn_restart_p)

	var btn_menu_p := Button.new()
	btn_menu_p.text = Localization.text("menu", SaveData.language)
	btn_menu_p.custom_minimum_size = Vector2(0, 64)
	btn_menu_p.pressed.connect(func() -> void:
		get_tree().paused = false
		menu_pressed.emit()
	)
	p_vbox.add_child(btn_menu_p)

	_gameover_overlay = _create_modal_backdrop(root)
	var g_center := CenterContainer.new()
	g_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.add_child(g_center)

	var g_vbox := VBoxContainer.new()
	g_vbox.custom_minimum_size = Vector2(minf(460.0, get_viewport().get_visible_rect().size.x - 40.0), 0)
	g_vbox.add_theme_constant_override("separation", 16)
	g_center.add_child(g_vbox)

	var g_title := Label.new()
	g_title.text = Localization.text("game_over", SaveData.language)
	g_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g_vbox.add_child(g_title)

	_gameover_stats = Label.new()
	_gameover_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g_vbox.add_child(_gameover_stats)

	var btn_restart_g := Button.new()
	btn_restart_g.text = Localization.text("replay", SaveData.language)
	btn_restart_g.custom_minimum_size = Vector2(0, 68)
	btn_restart_g.pressed.connect(func() -> void:
		get_tree().paused = false
		restart_pressed.emit()
	)
	g_vbox.add_child(btn_restart_g)

	var btn_menu_g := Button.new()
	btn_menu_g.text = Localization.text("menu", SaveData.language)
	btn_menu_g.custom_minimum_size = Vector2(0, 68)
	btn_menu_g.pressed.connect(func() -> void:
		get_tree().paused = false
		menu_pressed.emit()
	)
	g_vbox.add_child(btn_menu_g)

func _create_modal_backdrop(parent: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.05, 0.06, 0.09, 0.78)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.visible = false
	rect.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(rect)
	return rect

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

func show_boss_bar(boss_name: String, current_hp: int, max_hp: int) -> void:
	_boss_panel.visible = true
	_boss_name_label.text = boss_name
	_boss_hp_bar.max_value = maxi(1, max_hp)
	_boss_hp_bar.value = clampi(current_hp, 0, max_hp)

func hide_boss_bar() -> void:
	_boss_panel.visible = false

func show_upgrade_choices(choices: Array[Dictionary]) -> void:
	_was_manually_paused = _pause_overlay.visible
	get_tree().paused = true
	_upgrade_overlay.visible = true
	_upgrade_input_lock = 0.28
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
		btn.custom_minimum_size = Vector2(0, 92)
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
	if _upgrade_overlay.visible or _gameover_overlay.visible:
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

func show_game_over(score: int, kills: int, elapsed_seconds: float, best_score: int) -> void:
	_upgrade_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = true
	get_tree().paused = true

	var total_sec := int(floor(elapsed_seconds))
	_gameover_stats.text = "%s: %d (%s: %d)\n%s: %d\n%s: %02d:%02d" % [
		Localization.text("score", SaveData.language),
		score,
		Localization.text("record", SaveData.language),
		best_score,
		Localization.text("kills", SaveData.language),
		kills,
		Localization.text("time", SaveData.language),
		floori(float(total_sec) / 60.0),
		total_sec % 60
	]


func is_paused() -> bool:
	return _pause_overlay.visible or _upgrade_overlay.visible or _gameover_overlay.visible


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
