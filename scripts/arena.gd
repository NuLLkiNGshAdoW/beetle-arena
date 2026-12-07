extends Node2D

const HALF := 1200.0
const GRID := 120.0


func _draw() -> void:
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), Color("141824"))
	var line_color := Color(1, 1, 1, 0.05)
	var v := -HALF
	while v <= HALF:
		draw_line(Vector2(v, -HALF), Vector2(v, HALF), line_color, 2.0)
		draw_line(Vector2(-HALF, v), Vector2(HALF, v), line_color, 2.0)
		v += GRID
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), Color("ff5a5a"), false, 8.0)
