extends Area2D
# Плевок жука-стрелка. Попадает только в игрока (слой 1).

var direction := Vector2.RIGHT
var damage := 8
var speed := 260.0

var _life := 4.0
var _spent := false
var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 9.0
	col.shape = shape
	add_child(col)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_t += delta * 14.0
	_life -= delta
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if body.is_in_group("player"):
		_spent = true
		body.take_damage(damage)
		queue_free()


func _draw() -> void:
	var r := 10.0 + sin(_t) * 1.5
	draw_circle(Vector2.ZERO, r + 4.0, Color(0.95, 0.35, 0.6, 0.3))
	draw_circle(Vector2.ZERO, r, Color("e05a8a"))
	draw_circle(Vector2(-2.0, -2.0), r * 0.4, Color("ffd1e0"))
