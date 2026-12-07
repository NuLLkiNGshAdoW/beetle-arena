extends CanvasLayer

const Sfx = preload("res://scripts/sfx.gd")
const SaveData = preload("res://scripts/save_data.gd")

signal upgrade_chosen(id: String)
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal back_requested   # кнопка «Назад» на Android
signal focus_lost       # приложение свернули

var _hp_bar: ProgressBar
var _hp_label: Label
var _xp_bar: ProgressBar
var _time_label: Label
var _level_label: Label
var _kills_label: Label
var _pause_btn: Button
var _flash_rect: ColorRect
var _flash_tween: Tween

var _levelup_root: Control
var _levelup_title: Label
var _levelup_buttons: Array[Button] = []
var _choices: Array = []

var _pause_root: Control
var _gameover_root: Control
var _gameover_stats: Label
var _gameover_best: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS  # кнопки работают на паузе

	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Красная вспышка при уроне лежит под остальным интерфейсом
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1.0, 0.1, 0.1, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_rect)
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_top_bar(root)
	_build_pause_button(root)
	_build_levelup(root)
	_build_pause_menu(root)
	_build_gameover(root)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			back_requested.emit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			focus_lost.emit()


# ---------- Построение UI ----------

func _build_top_bar(root: Control) -> void:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	_hp_bar = _make_bar(Color("e5484d"), 36.0)
	vbox.add_child(_hp_bar)
	_hp_label = _make_label("", 24)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_bar.add_child(_hp_label)
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_xp_bar = _make_bar(Color("3de0ff"), 16.0)
	vbox.add_child(_xp_bar)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(row)

	_time_label = _make_label("Время 00:00", 30)
	_time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_time_label)

	_level_label = _make_label("Ур. 1", 30)
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_level_label)

	_kills_label = _make_label("Убито: 0", 30)
	_kills_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_kills_label)


func _build_pause_button(root: Control) -> void:
	_pause_btn = _make_button("II", Vector2(100, 100), 28)
	_pause_btn.modulate.a = 0.75
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	root.add_child(_pause_btn)
	_pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left -= 20.0
	_pause_btn.offset_right -= 20.0
	_pause_btn.offset_top += 150.0
	_pause_btn.offset_bottom += 150.0


func _build_levelup(root: Control) -> void:
	_levelup_root = _make_overlay(root)
	var box := _make_center_box(_levelup_root, 24)

	_levelup_title = _make_label("", 52)
	_levelup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_levelup_title)

	for i in 3:
		var b := _make_button("", Vector2(580, 130), 32)
		b.pressed.connect(_on_choice_pressed.bind(i))
		box.add_child(b)
		_levelup_buttons.append(b)


func _build_pause_menu(root: Control) -> void:
	_pause_root = _make_overlay(root)
	var box := _make_center_box(_pause_root, 28)

	var title := _make_label("ПАУЗА", 72)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var resume := _make_button("Продолжить", Vector2(460, 120), 42)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	box.add_child(resume)

	var restart := _make_button("Заново", Vector2(460, 100), 36)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	box.add_child(restart)

	var menu := _make_button("В меню", Vector2(460, 100), 36)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	box.add_child(menu)


func _build_gameover(root: Control) -> void:
	_gameover_root = _make_overlay(root)
	var box := _make_center_box(_gameover_root, 28)

	var title := _make_label("GAME OVER", 76)
	title.add_theme_color_override("font_color", Color("ff5a5a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_gameover_stats = _make_label("", 38)
	_gameover_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_gameover_stats)

	_gameover_best = _make_label("", 28)
	_gameover_best.add_theme_color_override("font_color", Color("ffd23d"))
	_gameover_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_gameover_best)

	var again := _make_button("Заново", Vector2(460, 120), 44)
	again.pressed.connect(func() -> void: restart_pressed.emit())
	box.add_child(again)

	var menu := _make_button("В меню", Vector2(460, 100), 36)
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	box.add_child(menu)


func _make_overlay(parent: Control) -> Control:
	var c := Control.new()
	c.visible = false
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _make_center_box(overlay: Control, separation: int) -> VBoxContainer:
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	center.add_child(box)
	return box


func _make_button(text: String, min_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


func _make_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _make_bar(fill_color: Color, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, height)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(8)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_color
	fg.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


# ---------- Публичное API ----------

func set_hp(cur: int, maxv: int) -> void:
	_hp_bar.max_value = maxv
	_hp_bar.value = cur
	_hp_label.text = "HP %d / %d" % [cur, maxv]


func set_xp(cur: int, need: int, lvl: int) -> void:
	_xp_bar.max_value = need
	_xp_bar.value = cur
	_level_label.text = "Ур. %d" % lvl


func set_kills(n: int) -> void:
	_kills_label.text = "Убито: %d" % n


func set_time(t: float) -> void:
	_time_label.text = "Время " + SaveData.fmt_time(t)


func is_point_on_button(pos: Vector2) -> bool:
	return _pause_btn.get_global_rect().has_point(pos)


func flash_damage() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_rect.color.a = 0.35
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, 0.35)


func show_pause(on: bool) -> void:
	_pause_root.visible = on


func show_levelup(lvl: int, choices: Array) -> void:
	_choices = choices
	_levelup_title.text = "УРОВЕНЬ %d!\nВыбери улучшение" % lvl
	for i in _levelup_buttons.size():
		var b := _levelup_buttons[i]
		if i < choices.size():
			b.visible = true
			b.text = "%s\n%s" % [choices[i]["title"], choices[i]["desc"]]
		else:
			b.visible = false
	_levelup_root.visible = true


func hide_levelup() -> void:
	_levelup_root.visible = false


func show_game_over(time_alive: float, kills: int, lvl: int, records: Dictionary) -> void:
	var t_mark := "  (рекорд!)" if records.get("time", false) else ""
	var k_mark := "  (рекорд!)" if records.get("kills", false) else ""
	var l_mark := "  (рекорд!)" if records.get("level", false) else ""
	_gameover_stats.text = "Время: %s%s\nУбито жуков: %d%s\nУровень: %d%s" % [
		SaveData.fmt_time(time_alive), t_mark, kills, k_mark, lvl, l_mark]
	_gameover_best.text = "Лучшее: %s  |  %d убито  |  ур. %d" % [
		SaveData.fmt_time(SaveData.best_time), SaveData.best_kills, SaveData.best_level]
	_gameover_root.visible = true


func _on_choice_pressed(i: int) -> void:
	if i < _choices.size():
		upgrade_chosen.emit(_choices[i]["id"])
