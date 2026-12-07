extends CharacterBody2D

const Arena = preload("res://scripts/arena.gd")
const EnemyProjectile = preload("res://scripts/enemy_projectile.gd")
const Fx = preload("res://scripts/fx.gd")
const Sfx = preload("res://scripts/sfx.gd")

signal died(pos: Vector2, xp: int)

enum Kind { NORMAL, FAST, TANK, SPITTER, ARMORED }

var kind: Kind = Kind.NORMAL
var target: Node2D
var speed := 85.0
var hp := 3
var max_hp := 3
var radius := 20.0
var contact_damage := 10
var xp_value := 1
var base_color := Color("6bbf3a")
var dead := false
var armor_reduction := 0.0

var _visual: Node2D
var _flash := 0.0
var _pop := 0.0
var _t := 0.0
var _shoot_cd := 1.5
var _strafe := 1.0


# Вызывать ДО add_child
func setup(k: Kind, tgt: Node2D, hp_scale: float) -> void:
	kind = k
	target = tgt
	match kind:
		Kind.NORMAL:
			speed = 85.0
			max_hp = 3
			radius = 20.0
			contact_damage = 10
			xp_value = 1
			base_color = Color("6bbf3a")
		Kind.FAST:
			speed = 175.0
			max_hp = 1
			radius = 12.0
			contact_damage = 6
			xp_value = 2
			base_color = Color("e8a33a")
		Kind.TANK:
			speed = 55.0
			max_hp = 12
			radius = 30.0
			contact_damage = 18
			xp_value = 5
			base_color = Color("8a5cf0")
		Kind.SPITTER:
			speed = 70.0
			max_hp = 2
			radius = 16.0
			contact_damage = 5
			xp_value = 3
			base_color = Color("e05a8a")
		Kind.ARMORED:
			speed = 78.0
			max_hp = 8
			radius = 22.0
			contact_damage = 14
			xp_value = 4
			base_color = Color("7396b8")
			armor_reduction = 0.35
	max_hp = maxi(1, roundi(max_hp * hp_scale))
	hp = max_hp
	speed *= randf_range(0.9, 1.1)


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_t = randf() * TAU
	_strafe = 1.0 if randf() < 0.5 else -1.0
	_shoot_cd = randf_range(0.8, 2.0)

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius * 0.85
	col.shape = shape
	add_child(col)

	_visual = Node2D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_visual.draw.connect(_draw_visual)
	_visual.queue_redraw()


func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(target):
		return
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	var dir := to_target / maxf(dist, 0.001)
	var move_dir := dir
	if kind == Kind.SPITTER:
		move_dir = _spitter_ai(delta, dir, dist)

	velocity = move_dir * speed
	move_and_slide()
	var lim := Arena.HALF - 10.0
	position = position.clamp(Vector2(-lim, -lim), Vector2(lim, lim))
	rotation = lerp_angle(rotation, dir.angle(), clampf(10.0 * delta, 0.0, 1.0))

	_t += delta * 12.0
	_pop = move_toward(_pop, 0.0, delta * 5.0)
	var s := 1.0 + 0.05 * sin(_t) + _pop * 0.35
	_visual.scale = Vector2(s, s)

	if _flash > 0.0:
		_flash = move_toward(_flash, 0.0, delta * 7.0)
		_visual.queue_redraw()


func _spitter_ai(delta: float, dir: Vector2, dist: float) -> Vector2:
	_shoot_cd -= delta
	# Предупреждение: жук подсвечивается перед выстрелом
	if _shoot_cd > 0.0 and _shoot_cd < 0.3:
		_flash = maxf(_flash, 0.5)
	if _shoot_cd <= 0.0:
		if dist < 560.0:
			_spit(dir)
			_shoot_cd = randf_range(1.8, 2.6)
		else:
			_shoot_cd = 0.2
	if dist < 250.0:
		return -dir * 0.9
	if dist < 380.0:
		return dir.orthogonal() * _strafe * 0.6
	return dir


func _spit(dir: Vector2) -> void:
	var p := EnemyProjectile.new()
	p.direction = dir
	p.position = global_position + dir * (radius + 8.0)
	get_tree().current_scene.add_child(p)
	Sfx.play("spit")


func take_damage(amount: int) -> void:
	if dead:
		return
	var final_damage := maxi(1, int(round(float(amount) * (1.0 - armor_reduction))))
	hp -= final_damage
	_flash = 1.0
	_pop = 1.0
	_visual.queue_redraw()
	Fx.damage_number(global_position + Vector2(0.0, -radius), str(final_damage), Color("ffe066"))
	if hp <= 0:
		_die()
	else:
		Fx.burst(global_position, base_color.lightened(0.3), 5, 140.0, 4.0, 0.3)
		Sfx.play("hit")


func _die() -> void:
	dead = true
	remove_from_group("enemies")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	died.emit(global_position, xp_value)
	Fx.burst(global_position, base_color, 22 if kind == Kind.TANK else 14, 230.0, 7.0, 0.5)
	Sfx.play("kill")
	if kind == Kind.TANK:
		Fx.hit_stop(0.06)
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector2.ZERO, 0.12)
	tw.tween_callback(queue_free)


func _draw_visual() -> void:
	var c := base_color.lerp(Color.WHITE, _flash)
	var dark := c.darkened(0.45)
	# Лапки
	for side in [-1.0, 1.0]:
		for i in 3:
			var x := radius * (0.45 - 0.45 * i)
			_visual.draw_line(
				Vector2(x, side * radius * 0.5),
				Vector2(x - radius * 0.35, side * radius * 1.0),
				dark, 3.0)
	# Тело (эллипс)
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * radius * 1.1, sin(a) * radius * 0.85))
	_visual.draw_colored_polygon(pts, c)
	_visual.draw_line(Vector2(-radius * 0.9, 0.0), Vector2(radius * 0.4, 0.0), dark, 2.0)
	if kind == Kind.TANK:
		# Броня: панцирные полосы
		for k in [-0.3, 0.1]:
			_visual.draw_arc(Vector2(radius * k, 0.0), radius * 0.75, -1.2, 1.2, 12, dark, 4.0)
	elif kind == Kind.SPITTER:
		# Кислотный мешок на спине
		_visual.draw_circle(Vector2(-radius * 0.3, 0.0), radius * 0.4, Color("ffd1e0").lerp(Color.WHITE, _flash))
	elif kind == Kind.ARMORED:
		# Панцирные дуги бронированного жука
		_visual.draw_arc(Vector2(-radius * 0.15, 0.0), radius * 0.72, -1.2, 1.2, 12, dark, 4.0)
	# Голова и глаза
	_visual.draw_circle(Vector2(radius * 0.95, 0.0), radius * 0.5, dark)
	_visual.draw_circle(Vector2(radius * 1.15, -radius * 0.25), radius * 0.14, Color.WHITE)
	_visual.draw_circle(Vector2(radius * 1.15, radius * 0.25), radius * 0.14, Color.WHITE)
