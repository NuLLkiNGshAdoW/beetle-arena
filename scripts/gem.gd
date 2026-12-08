extends Node2D

signal collected(value: int)

const GameSprites = preload("res://scripts/game_sprites.gd")
const COLLECT_RADIUS := 26.0

var value := 1
var player  # узел игрока (нужен его magnet_radius)

var _t := 0.0
var _magnet := false
var _speed := 0.0
var _sprite: Texture2D


func magnetize() -> void:
	_magnet = true


func _ready() -> void:
	_t = randf() * TAU
	var sprite_id := "xp_large" if value >= 5 else ("xp_medium" if value > 1 else "xp_small")
	_sprite = GameSprites.get_sprite(sprite_id)


func _process(delta: float) -> void:
	_t += delta * 4.0
	var s := 1.0 + 0.12 * sin(_t)
	scale = Vector2(s, s)

	if not is_instance_valid(player):
		return
	var to: Vector2 = player.global_position - global_position
	var d := to.length()
	if d < COLLECT_RADIUS:
		set_process(false)
		collected.emit(value)
		queue_free()
		return
	if d < float(player.magnet_radius):
		_magnet = true
	if _magnet:
		_speed = minf(_speed + 1800.0 * delta, 700.0)
		global_position += to / d * _speed * delta


func _draw() -> void:
	var r := 9.0
	if value >= 5:
		r = 19.0
	elif value > 1:
		r = 14.0
	if _sprite != null:
		draw_texture_rect(
			_sprite,
			Rect2(Vector2(-r, -r), Vector2.ONE * r * 2.0),
			false
		)
	else:
		var points := PackedVector2Array([
			Vector2(0, -r), Vector2(r * 0.7, 0), Vector2(0, r), Vector2(-r * 0.7, 0)
		])
		draw_colored_polygon(points, Color("3de0ff"))
		draw_polyline(
			PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]),
			Color.WHITE,
			1.5
		)
