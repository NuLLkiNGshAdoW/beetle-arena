extends CharacterBody2D

const Arena = preload("res://scripts/arena.gd")
const Bullet = preload("res://scripts/bullet.gd")
const ShakeCamera = preload("res://scripts/shake_camera.gd")
const Fx = preload("res://scripts/fx.gd")
const Sfx = preload("res://scripts/sfx.gd")

signal hp_changed(current: int, maximum: int)
signal damaged
signal died

var max_hp := 100
var hp := 100
var move_speed := 260.0
var fire_interval := 0.45
var bullet_damage := 1
var attack_range := 430.0
var invuln_duration := 0.8
var projectiles := 1       # сколько пуль за выстрел (веером)
var pierce := 0            # сколько врагов пробивает пуля
var magnet_radius := 110.0 # радиус притягивания кристаллов
var ricochet := 0

var input_vector := Vector2.ZERO
var bullet_container: Node
var camera: Camera2D
var alive := true

var _hurtbox: Area2D
var _aim_angle := -PI / 2.0
var _fire_cd := 0.0
var _invuln := 0.0
var _muzzle := 0.0
var _target: Node2D
var _target_cd := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 0
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 18.0
	col.shape = shape
	add_child(col)

	_hurtbox = Area2D.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = 2
	_hurtbox.monitorable = false
	var hcol := CollisionShape2D.new()
	var hshape := CircleShape2D.new()
	hshape.radius = 16.0
	hcol.shape = hshape
	_hurtbox.add_child(hcol)
	add_child(_hurtbox)

	camera = ShakeCamera.new()
	camera.name = "ShakeCamera"
	add_child(camera)
	camera.make_current()


func _physics_process(delta: float) -> void:
	if not alive:
		return

	# Движение: джойстик, а для теста на ПК ещё и стрелки
	var dir := input_vector
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kb != Vector2.ZERO:
		dir = kb
	velocity = dir * move_speed
	move_and_slide()
	var limit := Arena.HALF - 24.0
	position = position.clamp(Vector2(-limit, -limit), Vector2(limit, limit))

	# Неуязвимость и мигание
	if _invuln > 0.0:
		_invuln -= delta
	modulate.a = 0.45 if (_invuln > 0.0 and int(_invuln * 16.0) % 2 == 0) else 1.0

	_muzzle = move_toward(_muzzle, 0.0, delta)
	_fire_cd -= delta
	_update_shooting(delta)
	_check_contact()
	queue_redraw()


func _update_shooting(delta: float) -> void:
	# Поиск цели не каждый кадр, а ~8 раз в секунду
	_target_cd -= delta
	if _target_cd <= 0.0 or (_target != null and not _target_valid()):
		_target = _find_target()
		_target_cd = 0.12
	if _target == null or not _target_valid():
		return
	var to_target := _target.global_position - global_position
	var want := to_target.angle()
	_aim_angle = lerp_angle(_aim_angle, want, clampf(18.0 * delta, 0.0, 1.0))
	if _fire_cd <= 0.0 and absf(angle_difference(_aim_angle, want)) < 0.4:
		_shoot(to_target.normalized())


func _target_valid() -> bool:
	if not is_instance_valid(_target):
		return false
	if _target.get("dead"):
		return false
	return global_position.distance_squared_to(_target.global_position) <= attack_range * attack_range * 1.2


func _find_target() -> Node2D:
	var best: Node2D = null
	var best_d := attack_range * attack_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == null or e.get("dead"):
			continue
		var d := global_position.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _shoot(dir: Vector2) -> void:
	var parent: Node = bullet_container if bullet_container != null else get_parent()
	var spread := 0.16
	for i in projectiles:
		var a := dir.angle() + (float(i) - (projectiles - 1) * 0.5) * spread
		var b := Bullet.new()
		b.direction = Vector2.from_angle(a)
		b.damage = bullet_damage
		b.pierce = pierce
		b.ricochet = ricochet
		b.position = global_position + dir * 28.0
		parent.add_child(b)
	_fire_cd = fire_interval
	_muzzle = 0.07
	camera.shake(1.5)
	Sfx.play("shoot")


func _check_contact() -> void:
	if _invuln > 0.0:
		return
	for body in _hurtbox.get_overlapping_bodies():
		if body.is_in_group("enemies") and not body.get("dead"):
			take_damage(int(body.get("contact_damage")))
			return


func take_damage(amount: int) -> void:
	if not alive or _invuln > 0.0:
		return
	hp = maxi(0, hp - amount)
	_invuln = invuln_duration
	camera.shake(16.0)
	Fx.burst(global_position, Color("ff6b6b"), 10, 220.0, 6.0, 0.4)
	Fx.damage_number(global_position + Vector2(0.0, -30.0), "-%d" % amount, Color("ff6b6b"), 32)
	Fx.vibrate(60)
	Sfx.play("hurt")
	damaged.emit()
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		alive = false
		modulate.a = 1.0
		queue_redraw()
		died.emit()
	else:
		Fx.hit_stop(0.05)


func heal_percent(p: float) -> void:
	hp = mini(max_hp, hp + int(ceil(max_hp * p)))
	hp_changed.emit(hp, max_hp)


func _draw() -> void:
	if not alive:
		return
	var hit_t := clampf(_invuln / invuln_duration, 0.0, 1.0)
	var body_col := Color("4fc3f7").lerp(Color("ff6b6b"), hit_t * 0.6)
	draw_circle(Vector2.ZERO, 20.0, body_col.darkened(0.35))
	draw_circle(Vector2.ZERO, 16.0, body_col)
	var tip := Vector2.from_angle(_aim_angle) * 32.0
	draw_line(Vector2.ZERO, tip, Color("e8f1f5"), 9.0)
	draw_circle(Vector2.ZERO, 8.0, Color("1b2733"))
	if _muzzle > 0.0:
		draw_circle(tip, 10.0 * (_muzzle / 0.07), Color(1.0, 0.9, 0.5, 0.9))

	# Индикатор здоровья над персонажем
	var w := 56.0
	var ratio := float(hp) / float(max_hp)
	draw_rect(Rect2(-w / 2.0, -38.0, w, 7.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-w / 2.0, -38.0, w * ratio, 7.0), Color("ff4d4d").lerp(Color("5be37d"), ratio))
