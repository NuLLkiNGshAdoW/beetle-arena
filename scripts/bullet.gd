extends Area2D

const Arena = preload("res://scripts/arena.gd")
const Fx = preload("res://scripts/fx.gd")

var direction := Vector2.RIGHT
var damage := 1
var speed := 780.0
var pierce := 0  # сколько ещё врагов пуля может пробить
var ricochet := 0
var ricochet_range := 260.0
var ricochet_damage_scale := 0.75

var _life := 1.2
var _spent := false
var _hit_ids: Dictionary = {}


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
		var instance_id := body.get_instance_id()
		if _hit_ids.has(instance_id):
			return
		_hit_ids[instance_id] = true
		body.take_damage(damage)
		Fx.burst(body.global_position, Color("ffe066"), 4, 120.0, 3.0, 0.25)
		if ricochet > 0:
			var next_target := _find_ricochet_target(body)
			if next_target != null:
				ricochet -= 1
				damage = maxi(1, int(round(float(damage) * ricochet_damage_scale)))
				direction = (next_target.global_position - global_position).normalized()
				rotation = direction.angle()
				_hit_ids.clear()
				_hit_ids[next_target.get_instance_id()] = true
				return
		if pierce > 0:
			pierce -= 1
		else:
			_spent = true
			queue_free()


func _find_ricochet_target(exclude_body: Node2D) -> Node2D:
	var best: Node2D = null
	var best_dist := ricochet_range * ricochet_range
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if enemy == null or enemy == exclude_body or enemy.get("dead"):
			continue
		if _hit_ids.has(enemy.get_instance_id()):
			continue
		var dist := global_position.distance_squared_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best


func _draw() -> void:
	# Рисуем в локальных координатах: пуля повёрнута по направлению полёта
	draw_line(Vector2.ZERO, Vector2(-18.0, 0.0), Color(1.0, 0.9, 0.4, 0.5), 5.0)
	draw_circle(Vector2.ZERO, 7.0, Color("ffe066"))
	draw_circle(Vector2.ZERO, 3.5, Color.WHITE)
