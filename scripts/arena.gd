extends Node2D

const HALF := 1200.0
const GRID := 120.0

var obstacles: Array[Dictionary] = []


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


func _draw() -> void:
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), Color("141824"))
	var line_color := Color(1, 1, 1, 0.05)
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
