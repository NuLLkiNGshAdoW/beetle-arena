extends Area2D

const Arena = preload("res://scripts/arena.gd")

var direction := Vector2.RIGHT
var damage := 1
var speed := 780.0
var pierce := 0  # сколько ещё врагов пуля может пробить

var _life := 1.2
var _spent := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitorable = false
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 7.0
	col.shape = shape
	add_child(col)
	body_entered.connect(_on_body_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_life -= delta
	if _life <= 0.0 or absf(position.x) > Arena.HALF + 100.0 or absf(position.y) > Arena.HALF + 100.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if body.is_in_group("enemies") and not body.get("dead"):
		body.take_damage(damage)
		if pierce > 0:
			pierce -= 1
		else:
			_spent = true
			queue_free()


func _draw() -> void:
	# Рисуем в локальных координатах: пуля повёрнута по направлению полёта
	draw_line(Vector2.ZERO, Vector2(-18.0, 0.0), Color(1.0, 0.9, 0.4, 0.5), 5.0)
	draw_circle(Vector2.ZERO, 7.0, Color("ffe066"))
	draw_circle(Vector2.ZERO, 3.5, Color.WHITE)
