extends Control

const Sfx = preload("res://scripts/sfx.gd")
const SaveData = preload("res://scripts/save_data.gd")

const GAME_SCENE := "res://main.tscn"

var _main_box: Control
var _title: Label
var _records_panel: Control
var _records_label: Label
var _settings_panel: Control
var _sound_btn: Button
var _vib_btn: Button
var _t := 0.0
var _bits: Array = []


func _ready() -> void:
	SaveData.ensure()
	Engine.time_scale = 1.0
	get_tree().paused = false
	add_child(Sfx.new())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var view := get_viewport_rect().size
	for i in 24:
		_bits.append({
			"x": randf() * view.x,
			"y": randf() * view.y,
			"v": randf_range(20.0, 70.0),
			"s": randf_range(6.0, 14.0),
			"c": [Color("3de0ff"), Color("c77dff"), Color("6bbf3a"), Color("e8a33a")][randi() % 4],
		})

	_build_main()
	_build_records()
	_build_settings()
	_show_main()


func _process(delta: float) -> void:
	_t += delta
	var view := get_viewport_rect().size
	for b in _bits:
		b["y"] -= b["v"] * delta
		if b["y"] < -20.0:
			b["y"] = view.y + 20.0
			b["x"] = randf() * view.x
	if _title != null:
		_title.pivot_offset = _title.size / 2.0
		_title.scale = Vector2.ONE * (1.0 + 0.03 * sin(_t * 2.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a0c14"))
	for b in _bits:
		var r: float = b["s"]
		var p := Vector2(b["x"], b["y"])
		var col: Color = b["c"]
		col.a = 0.22
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -r), p + Vector2(r * 0.7, 0), p + Vector2(0, r), p + Vector2(-r * 0.7, 0)]), col)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _records_panel != null and (_records_panel.visible or _settings_panel.visible):
			_show_main()
		else:
			get_tree().quit()


# ---------- Построение ----------

func _build_main() -> void:
	_main_box = _make_center()
	var box := _main_box.get_child(0).get_child(0) as VBoxContainer
	box.add_theme_constant_override("separation", 26)

	_title = _make_label("BEETLE\nARENA", 96)
	_title.add_theme_color_override("font_color", Color("6bbf3a"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)

	var sub := _make_label("Выживай. Стреляй. Расти.", 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 40)
	box.add_child(spacer)

	var play := _make_button("ИГРАТЬ", Vector2(480, 130), 54)
	play.pressed.connect(_on_play)
	box.add_child(play)

	var rec := _make_button("Рекорды", Vector2(480, 100), 38)
	rec.pressed.connect(_show_records)
	box.add_child(rec)

	var settings := _make_button("Настройки", Vector2(480, 100), 38)
	settings.pressed.connect(_show_settings)
	box.add_child(settings)


func _build_records() -> void:
	_records_panel = _make_center()
	var box := _records_panel.get_child(0).get_child(0) as VBoxContainer
	box.add_theme_constant_override("separation", 30)

	var t := _make_label("РЕКОРДЫ", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)

	_records_label = _make_label("", 38)
	_records_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_records_label)

	var back := _make_button("Назад", Vector2(400, 100), 38)
	back.pressed.connect(_show_main)
	box.add_child(back)


func _build_settings() -> void:
	_settings_panel = _make_center()
	var box := _settings_panel.get_child(0).get_child(0) as VBoxContainer
	box.add_theme_constant_override("separation", 30)

	var t := _make_label("НАСТРОЙКИ", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)

	_sound_btn = _make_button("", Vector2(480, 100), 38)
	_sound_btn.pressed.connect(func() -> void:
		SaveData.sound_on = not SaveData.sound_on
		SaveData.save()
		_refresh_settings()
		Sfx.play("click"))
	box.add_child(_sound_btn)

	_vib_btn = _make_button("", Vector2(480, 100), 38)
	_vib_btn.pressed.connect(func() -> void:
		SaveData.vibration_on = not SaveData.vibration_on
		SaveData.save()
		_refresh_settings()
		if SaveData.vibration_on:
			Input.vibrate_handheld(60))
	box.add_child(_vib_btn)

	var back := _make_button("Назад", Vector2(400, 100), 38)
	back.pressed.connect(_show_main)
	box.add_child(back)


# Контейнер: Control (на весь экран) -> CenterContainer -> VBoxContainer
func _make_center() -> Control:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	center.add_child(box)
	return root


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
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


# ---------- Навигация ----------

func _show_main() -> void:
	_main_box.visible = true
	_records_panel.visible = false
	_settings_panel.visible = false


func _show_records() -> void:
	_records_label.text = "Лучшее время: %s\nБольше всего убито: %d\nМакс. уровень: %d\nИгр сыграно: %d\nВсего жуков убито: %d" % [
		SaveData.fmt_time(SaveData.best_time), SaveData.best_kills, SaveData.best_level,
		SaveData.games, SaveData.total_kills]
	_main_box.visible = false
	_records_panel.visible = true


func _show_settings() -> void:
	_refresh_settings()
	_main_box.visible = false
	_settings_panel.visible = true


func _refresh_settings() -> void:
	_sound_btn.text = "Звук: " + ("Вкл" if SaveData.sound_on else "Выкл")
	_vib_btn.text = "Вибрация: " + ("Вкл" if SaveData.vibration_on else "Выкл")


func _on_play() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
