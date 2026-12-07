extends Node2D

const HALF := 1200.0
const GRID := 120.0

var obstacles: Array[Dictionary] = []
var elapsed := 0.0
var _last_phase := -1


func _ready() -> void:
	_generate_obstacles()
	queue_redraw()


func _generate_obstacles() -> void:
	obstacles = [
		{"pos": Vector2(-420.0, -300.0), "radius": 48.0},
		{"pos": Vector2(420.0, -300.0), "radius": 54.0},
		{"pos": Vector2(-520.0, 180.0), "radius": 62.0},
		{"pos": Vector2(520.0, 180.0), "radius": 46.0},
		{"pos": Vector2(-180.0, 520.0), "radius": 58.0},
		{"pos": Vector2(180.0, 520.0), "radius": 50.0},
		{"pos": Vector2(-180.0, -620.0), "radius": 44.0},
		{"pos": Vector2(180.0, -620.0), "radius": 56.0},
	]
	for item in obstacles:
		var body := StaticBody2D.new()
		body.name = "Rock"
		body.collision_layer = 4
		body.collision_mask = 0
		body.position = item["pos"]
		var shape_node := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = item["radius"]
		shape_node.shape = shape
		body.add_child(shape_node)
		add_child(body)


func set_elapsed(seconds: float) -> void:
	elapsed = seconds
	var phase := int(floor(seconds / 180.0)) % 3
	if phase != _last_phase:
		_last_phase = phase
		queue_redraw()


func _get_biome() -> Dictionary:
	match int(floor(elapsed / 180.0)) % 3:
		1:
			return {"base": Color("191428"), "grid": Color(0.58, 0.38, 0.82, 0.06)}
		2:
			return {"base": Color("24151b"), "grid": Color(1.0, 0.38, 0.28, 0.06)}
	return {"base": Color("141824"), "grid": Color(1, 1, 1, 0.05)}


func _draw() -> void:
	var biome := _get_biome()
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), biome["base"])
	var line_color: Color = biome["grid"]
	var v := -HALF
	while v <= HALF:
		draw_line(Vector2(v, -HALF), Vector2(v, HALF), line_color, 2.0)
		draw_line(Vector2(-HALF, v), Vector2(HALF, v), line_color, 2.0)
		v += GRID
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), Color("ff5a5a"), false, 8.0)
	for item in obstacles:
		var pos: Vector2 = item["pos"]
		var radius: float = item["radius"]
		draw_circle(pos, radius, Color("4a5264"))
		draw_arc(pos, radius, 0.0, TAU, 24, Color("7d879c"), 4.0)
		draw_circle(pos + Vector2(-radius * 0.25, -radius * 0.25), radius * 0.18, Color("667188"))
