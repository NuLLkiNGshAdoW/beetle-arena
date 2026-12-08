extends Area2D

signal hit_player(damage: int, hit_pos: Vector2)
signal expired(proj_node: Node)

const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

var velocity: Vector2 = Vector2.ZERO
var speed: float = 340.0
var damage: int = 16
var radius: float = 9.0
var lifetime: float = 3.2
var is_boss_acid: bool = false

var _pulse: float = 0.0
var _shape: CollisionShape2D
var _sprite: Texture2D

func _ready() -> void:
	_refresh_sprite()
	collision_layer = 4
	collision_mask = 1
	monitoring = true
	monitorable = false

	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape.shape = circle
	add_child(_shape)

	body_entered.connect(_on_body_entered)

func configure(
	start_pos: Vector2,
	direction: Vector2,
	proj_speed: float = 340.0,
	proj_damage: int = 16,
	boss_variant: bool = false
) -> void:
	global_position = start_pos
	var dir := direction.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	speed = maxf(80.0, proj_speed)
	velocity = dir * speed
	damage = maxi(1, proj_damage)
	is_boss_acid = boss_variant
	radius = 12.0 if is_boss_acid else 9.0
	_refresh_sprite()

	if _shape != null and _shape.shape is CircleShape2D:
		(_shape.shape as CircleShape2D).radius = radius

	rotation = velocity.angle() + PI * 0.5
	queue_redraw()


func _refresh_sprite() -> void:
	var sprite_id := "boss_projectile" if is_boss_acid else "acid_projectile"
	_sprite = GameSprites.get_sprite(sprite_id)


func _process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		expired.emit(self)
		remove_from_group("enemy_projectiles")
		queue_free()
		return

	_pulse += delta * 9.0
	global_position += velocity * delta

	var half := float(ARENA_SCRIPT.HALF)
	if absf(global_position.x) > half + 40.0 or absf(global_position.y) > half + 40.0:
		expired.emit(self)
		remove_from_group("enemy_projectiles")
		queue_free()
		return

	queue_redraw()

func _on_body_entered(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if body.is_in_group("enemies"):
		return

	if body.is_in_group("player") or body.name == "Player":
		if body.has_method("take_damage"):
			body.take_damage(damage)
		hit_player.emit(damage, global_position)
		expired.emit(self)
		queue_free()

func _draw() -> void:
	var pulse_scale := 1.0 + sin(_pulse) * 0.12
	if _sprite != null:
		var sprite_size := radius * 3.8 * pulse_scale
		draw_texture_rect(
			_sprite,
			Rect2(Vector2(-sprite_size * 0.5, -sprite_size * 0.5), Vector2.ONE * sprite_size),
			false
		)
	else:
		var glow_color := Color(0.75, 0.2, 0.95, 0.3) if is_boss_acid else Color(0.25, 0.95, 0.35, 0.3)
		var core_color := Color(0.92, 0.42, 1.0, 1.0) if is_boss_acid else Color(0.42, 1.0, 0.48, 1.0)
		draw_circle(Vector2.ZERO, (radius + 4.0) * pulse_scale, glow_color)
		draw_circle(Vector2.ZERO, radius * pulse_scale, core_color)
		draw_circle(Vector2(-radius * 0.25, -radius * 0.25), radius * 0.35, Color(1.0, 1.0, 1.0, 0.85))
