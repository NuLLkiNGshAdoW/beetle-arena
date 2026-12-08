extends Area2D

signal enemy_hit(enemy_node: Node, damage: int, hit_pos: Vector2, bounces_left: int)
signal split_requested(origin: Vector2, direction: Vector2, damage: int, speed: float)
signal expired(bullet_node: Node)

const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

var velocity: Vector2 = Vector2.ZERO
var speed: float = 680.0
var damage: int = 15
var pierce_left: int = 0
var bounces_left: int = 0
var ricochet_range: float = 260.0
var ricochet_damage_scale: float = 0.75
var storm_volley: bool = false
var heavy_lance: bool = false
var homing_turn_rate: float = 0.0
var pierce_damage_scale: float = 1.3
var radius: float = 7.0
var lifetime: float = 2.2

var _hit_ids: Dictionary = {}
var _shape: CollisionShape2D
var _sprite: Texture2D
var _spent: bool = false

func _ready() -> void:
	_sprite = GameSprites.get_sprite("player_bullet")
	collision_layer = 4
	collision_mask = 2
	set_deferred("monitoring", true)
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
	bullet_speed: float,
	bullet_damage: int,
	pierce: int = 0,
	ricochet_count: int = 0,
	search_radius: float = 260.0,
	damage_mult: float = 0.75,
	storm_volley_enabled: bool = false,
	heavy_lance_enabled: bool = false,
	homing_rate: float = 0.0
) -> void:
	global_position = start_pos
	var dir := direction.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.UP
	speed = maxf(60.0, bullet_speed)
	velocity = dir * speed
	damage = maxi(1, bullet_damage)
	pierce_left = maxi(0, pierce)
	bounces_left = maxi(0, ricochet_count)
	ricochet_range = maxf(40.0, search_radius)
	ricochet_damage_scale = clampf(damage_mult, 0.2, 1.0)
	storm_volley = storm_volley_enabled
	heavy_lance = heavy_lance_enabled
	homing_turn_rate = maxf(0.0, homing_rate)
	rotation = velocity.angle() + PI * 0.5
	_hit_ids.clear()
	lifetime = 2.2
	_spent = false
	visible = true
	monitoring = true
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	if _spent:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		_expire()
		return

	_steer_toward_target(delta)
	global_position += velocity * delta
	rotation = velocity.angle() + PI * 0.5

	var half := float(ARENA_SCRIPT.HALF)
	if absf(global_position.x) > half + 32.0 or absf(global_position.y) > half + 32.0:
		_expire()
		return

	queue_redraw()

func _expire() -> void:
	if _spent:
		return
	_spent = true
	set_process(false)
	expired.emit(self)


func _steer_toward_target(delta: float) -> void:
	if homing_turn_rate <= 0.0:
		return
	var target := _find_homing_target()
	if target == null:
		return
	var to_target := target.global_position - global_position
	if to_target.length_squared() <= 0.001:
		return
	var turn := velocity.normalized().angle_to(to_target.normalized())
	var max_turn := homing_turn_rate * delta
	velocity = velocity.rotated(clampf(turn, -max_turn, max_turn)).normalized() * speed


func _find_homing_target() -> Node2D:
	var best_target: Node2D = null
	var best_distance_squared := 520.0 * 520.0
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if _hit_ids.has(node.get_instance_id()):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var target := node as Node2D
		var distance_squared := global_position.distance_squared_to(target.global_position)
		if distance_squared <= best_distance_squared:
			best_distance_squared = distance_squared
			best_target = target
	return best_target


func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	if body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("enemies"):
		return

	var instance_id := body.get_instance_id()
	if _hit_ids.has(instance_id):
		return
	_hit_ids[instance_id] = true

	var hit_pos := global_position
	enemy_hit.emit(body, damage, hit_pos, bounces_left)

	if bounces_left > 0:
		var next_target := _find_ricochet_target(body)
		if next_target != null:
			bounces_left -= 1
			var bounce_dir := velocity.normalized()
			if storm_volley:
				var split_damage := maxi(1, int(round(float(damage) * 0.5)))
				split_requested.emit(hit_pos, bounce_dir.rotated(-PI / 3.0), split_damage, speed)
				split_requested.emit(hit_pos, bounce_dir.rotated(PI / 3.0), split_damage, speed)
			damage = maxi(1, int(round(float(damage) * ricochet_damage_scale)))
			var to_next: Vector2 = (next_target.global_position - global_position).normalized()
			if to_next != Vector2.ZERO:
				velocity = to_next * speed
				rotation = velocity.angle() + PI * 0.5
			_hit_ids.clear()
			_hit_ids[next_target.get_instance_id()] = true
			queue_redraw()
			return

	if pierce_left > 0:
		pierce_left -= 1
		if heavy_lance:
			damage = maxi(1, int(round(float(damage) * pierce_damage_scale)))
		queue_redraw()
		return

	_expire()


func release_from_scene() -> void:
	_spent = true
	set_process(false)
	visible = false
	set_deferred("monitoring", false)

func _find_ricochet_target(exclude_body: Node) -> Node2D:
	var best_target: Node2D = null
	var best_dist_sq: float = ricochet_range * ricochet_range

	for node in get_tree().get_nodes_in_group("enemies"):
		if node == exclude_body or node == null or not is_instance_valid(node):
			continue
		if not (node is Node2D):
			continue
		var enemy_2d := node as Node2D
		if enemy_2d.has_method("is_dead") and enemy_2d.is_dead():
			continue
		var dist_sq := global_position.distance_squared_to(enemy_2d.global_position)
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best_target = enemy_2d

	return best_target

func _draw() -> void:
	if _sprite != null:
		var sprite_size := radius * 4.0
		draw_texture_rect(
			_sprite,
			Rect2(Vector2(-sprite_size * 0.5, -sprite_size * 0.5), Vector2.ONE * sprite_size),
			false
		)
	else:
		draw_circle(Vector2.ZERO, radius + 2.0, Color(0.25, 0.95, 1.0, 0.25))
		draw_circle(Vector2.ZERO, radius, Color(0.65, 0.98, 1.0, 1.0))
		draw_circle(Vector2(0.0, -radius * 0.35), radius * 0.45, Color(1.0, 1.0, 1.0, 0.95))
