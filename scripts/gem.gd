extends Node2D

signal collected(value: int)

const COLLECT_RADIUS := 26.0

var value := 1
var player  # узел игрока (нужен его magnet_radius)

var _t := 0.0
var _magnet := false
var _speed := 0.0


func _ready() -> void:
	_t = randf() * TAU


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
	var col := Color("3de0ff")
	if value >= 5:
		r = 15.0
		col = Color("ffd23d")
	elif value > 1:
		r = 12.0
		col = Color("c77dff")
	var pts := PackedVector2Array([
		Vector2(0, -r), Vector2(r * 0.7, 0), Vector2(0, r), Vector2(-r * 0.7, 0)])
	draw_colored_polygon(pts, col)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.WHITE, 1.5)
