extends Area2D

signal hazard_expired(center_pos: Vector2)
signal enemy_damaged(enemy_node: Node, damage: int, hit_pos: Vector2)

const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

var hazard_type: String = "acid_pool" # "acid_pool" | "magnet_rift"
var radius: float = 84.0
var duration: float = 7.5
var damage_per_tick: int = 8
var tick_interval: float = 0.45
var pull_strength: float = 135.0

var _tick_timer: float = 0.0
var _pulse: float = 0.0
var _shape: CollisionShape2D
var _sprite: Texture2D

func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	monitorable = false

	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape.shape = circle
	add_child(_shape)
	_refresh_sprite()

func setup_random_position(player_pos: Vector2, zone_radius: float = 84.0, zone_duration: float = 7.5) -> void:
	radius = zone_radius
	duration = maxf(1.5, zone_duration)
	if _shape != null and _shape.shape is CircleShape2D:
		(_shape.shape as CircleShape2D).radius = radius

	hazard_type = "magnet_rift" if randf() < 0.42 else "acid_pool"
	_refresh_sprite()
	damage_per_tick = 11 if hazard_type == "acid_pool" else 6
	pull_strength = 165.0 if hazard_type == "magnet_rift" else 45.0

	var half := maxf(95.0, float(ARENA_SCRIPT.HALF) - radius - 26.0)
	var chosen := Vector2.ZERO
	for _i in range(14):
		var candidate := Vector2(randf_range(-half, half), randf_range(-half, half))
		if candidate.distance_to(player_pos) >= 135.0:
			chosen = candidate
			break

	global_position = chosen
	_tick_timer = 0.25
	queue_redraw()


func _refresh_sprite() -> void:
	var sprite_id := "hazard_rift" if hazard_type == "magnet_rift" else "hazard_acid"
	_sprite = GameSprites.get_sprite(sprite_id)


func _process(delta: float) -> void:
	_pulse += delta * 5.0
	duration -= delta
	if duration <= 0.0:
		hazard_expired.emit(global_position)
		remove_from_group("hazard_zones")
		queue_free()
		return

	_tick_timer -= delta
	var apply_damage_tick := false
	if _tick_timer <= 0.0:
		_tick_timer = tick_interval
		apply_damage_tick = true

	var radius_sq := radius * radius
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == null or not is_instance_valid(node) or not (node is Node2D):
			continue
		var enemy_2d := node as Node2D
		if enemy_2d.has_method("is_dead") and enemy_2d.is_dead():
			continue

		var to_center := global_position - enemy_2d.global_position
		var dist_sq := to_center.length_squared()
		if dist_sq <= radius_sq:
			if pull_strength > 0.0 and dist_sq > 16.0:
				var pull_dir := to_center.normalized()
				enemy_2d.global_position += pull_dir * pull_strength * delta

			if apply_damage_tick and enemy_2d.has_method("take_damage"):
				enemy_2d.take_damage(damage_per_tick)
				enemy_damaged.emit(enemy_2d, damage_per_tick, enemy_2d.global_position)

	queue_redraw()

func _draw() -> void:
	var is_rift := (hazard_type == "magnet_rift")
	var base_col := Color(0.55, 0.22, 0.95, 1.0) if is_rift else Color(0.32, 0.92, 0.28, 1.0)
	var alpha_boost := sin(_pulse) * 0.04
	var fade_scale := clampf(duration / 1.5, 0.25, 1.0)

	draw_circle(Vector2.ZERO, radius, Color(base_col.r, base_col.g, base_col.b, (0.14 + alpha_boost) * fade_scale))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(base_col.r, base_col.g, base_col.b, 0.72 * fade_scale), 2.5)
	draw_arc(Vector2.ZERO, radius * 0.52, _pulse * 0.5, _pulse * 0.5 + TAU * 0.75, 24, Color(base_col.r, base_col.g, base_col.b, 0.45 * fade_scale), 2.0)
	if _sprite != null:
		var sprite_size := Vector2.ONE * radius * 0.88
		var sprite_tint := Color(1.0, 1.0, 1.0, fade_scale)
		draw_texture_rect(
			_sprite,
			Rect2(-sprite_size * 0.5, sprite_size),
			false,
			sprite_tint
		)
