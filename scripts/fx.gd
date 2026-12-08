extends RefCounted
# Статические эффекты: частицы, всплывающие числа, hit-stop, вибрация.
# Все объекты добавляются в текущую сцену (мировые координаты).

const SaveData = preload("res://scripts/save_data.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

static var _stop_until := 0


static func _root() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.current_scene


static func burst(pos: Vector2, color: Color, amount: int = 12, speed: float = 200.0, size: float = 6.0, life: float = 0.45) -> void:
	var root := _root()
	if root == null:
		return
	SaveData.ensure()
	match SaveData.quality:
		"low":
			amount = mini(amount, 6)
			life = minf(life, 0.28)
		"high":
			amount = mini(amount * 2, 32)
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.texture = GameSprites.get_sprite("fx_spark")
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed * 1.2
	p.damping_max = speed * 1.8
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color
	p.z_index = 20
	p.add_to_group("effects")
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = c
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(life + 0.3)
	tw.tween_callback(p.queue_free)


static func damage_number(pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 26) -> void:
	var root := _root()
	if root == null:
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 50
	l.add_to_group("effects")
	root.add_child(l)
	l.global_position = pos + Vector2(randf_range(-14.0, 14.0) - 10.0, -24.0)
	var end_y := l.position.y - 46.0
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", end_y, 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.2)
	tw.chain().tween_callback(l.queue_free)


# Короткая «заморозка» времени. Повторно не срабатывает в течение ~0.2 с.
static func hit_stop(duration: float = 0.04, time_scale: float = 0.05) -> void:
	var now := Time.get_ticks_msec()
	if now < _stop_until:
		return
	_stop_until = now + int(duration * 1000.0) + 200
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	Engine.time_scale = time_scale
	tree.create_timer(duration, true, false, true).timeout.connect(func() -> void:
		Engine.time_scale = 1.0)


static func vibrate(ms: int = 40) -> void:
	SaveData.ensure()
	if SaveData.vibration_on:
		Input.vibrate_handheld(ms)
