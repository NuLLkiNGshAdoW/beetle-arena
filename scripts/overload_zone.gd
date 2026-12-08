extends Area2D

signal zone_charged(buff_type: String, duration: float, center_pos: Vector2)
signal zone_expired(center_pos: Vector2)

const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

var buff_type: String = "fire_boost" # "fire_boost" | "shield"
var charge_required: float = 2.6
var buff_duration: float = 8.0
var radius: float = 76.0
var lifetime: float = 16.0

var _charge_progress: float = 0.0
var _player_inside: bool = false
var _completed: bool = false
var _pulse: float = 0.0
var _shape: CollisionShape2D
var _sprite: Texture2D

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	monitorable = false

	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape.shape = circle
	add_child(_shape)
	_refresh_sprite()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func setup_random_position(player_pos: Vector2, zone_radius: float = 76.0) -> void:
	radius = zone_radius
	if _shape != null and _shape.shape is CircleShape2D:
		(_shape.shape as CircleShape2D).radius = radius

	var half := maxf(90.0, float(ARENA_SCRIPT.HALF) - radius - 28.0)
	var chosen := Vector2.ZERO
	for _i in range(12):
		var candidate := Vector2(randf_range(-half, half), randf_range(-half, half))
		if candidate.distance_to(player_pos) >= 120.0:
			chosen = candidate
			break
	global_position = chosen
	buff_type = "shield" if randf() < 0.45 else "fire_boost"
	_refresh_sprite()
	_charge_progress = 0.0
	_completed = false
	queue_redraw()


func _refresh_sprite() -> void:
	var sprite_id := "overload_shield" if buff_type == "shield" else "overload_fire"
	_sprite = GameSprites.get_sprite(sprite_id)


func _process(delta: float) -> void:
	if _completed:
		return

	_pulse += delta * 4.5
	lifetime -= delta
	if lifetime <= 0.0:
		zone_expired.emit(global_position)
		queue_free()
		return

	if _player_inside:
		_charge_progress += delta
		if _charge_progress >= charge_required:
			_completed = true
			zone_charged.emit(buff_type, buff_duration, global_position)
			queue_free()
			return
	else:
		_charge_progress = maxf(0.0, _charge_progress - delta * 0.45)

	queue_redraw()

func _on_body_entered(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if body.is_in_group("player") or body.name == "Player":
		_player_inside = true

func _on_body_exited(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if body.is_in_group("player") or body.name == "Player":
		_player_inside = false

func _draw() -> void:
	var accent := Color(0.25, 0.85, 1.0, 1.0) if buff_type == "shield" else Color(1.0, 0.65, 0.18, 1.0)
	var fill := Color(accent.r, accent.g, accent.b, 0.12 + sin(_pulse) * 0.04)
	draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.65), 2.5)

	var ratio := clampf(_charge_progress / maxf(0.1, charge_required), 0.0, 1.0)
	if ratio > 0.0:
		draw_arc(Vector2.ZERO, radius - 6.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 36, accent, 5.0)

	if _sprite != null:
		var icon_size := Vector2(48.0, 54.0)
		draw_texture_rect(
			_sprite,
			Rect2(-icon_size * 0.5, icon_size),
			false,
			Color(1.0, 1.0, 1.0, 0.95)
		)
