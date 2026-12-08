extends Control

var player_node: Node2D = null
var camera_node: Camera2D = null
var arrow_margin: float = 44.0

var _pulse: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func setup(player: Node2D, cam: Camera2D = null) -> void:
	player_node = player
	camera_node = cam

func _process(delta: float) -> void:
	if player_node != null and is_instance_valid(player_node):
		_pulse += delta * 3.6
		queue_redraw()

func _draw() -> void:
	if player_node == null or not is_instance_valid(player_node):
		return

	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return

	var screen_center := vp_size * 0.5
	var canvas_xform := get_viewport().get_canvas_transform()
	var half_w := vp_size.x * 0.5 - arrow_margin
	var half_h := vp_size.y * 0.5 - arrow_margin - 60.0

	for boss in get_tree().get_nodes_in_group("bosses"):
		if boss == null or not is_instance_valid(boss) or not (boss is Node2D):
			continue
		var boss_2d := boss as Node2D
		if boss_2d.has_method("is_dead") and boss_2d.is_dead():
			continue
		var boss_screen: Vector2 = canvas_xform * boss_2d.global_position
		var rel := boss_screen - screen_center
		if absf(rel.x) <= half_w and absf(rel.y) <= half_h:
			continue
		var alpha := 0.8 + sin(_pulse) * 0.2
		var color := Color(1.0, 0.75, 0.2, alpha)
		var arrow_size := 15.0 + sin(_pulse) * 2.0
		var arrow_pos := _draw_edge_arrow(screen_center, rel, half_w, half_h, color, arrow_size)
		_draw_distance(arrow_pos, rel, boss_2d, color)

func _draw_edge_arrow(
	center: Vector2,
	rel: Vector2,
	half_w: float,
	half_h: float,
	col: Color,
	arrow_length: float
) -> Vector2:
	if rel == Vector2.ZERO:
		return center
	var dir := rel.normalized()
	var sx := half_w / maxf(0.001, absf(rel.x))
	var sy := half_h / maxf(0.001, absf(rel.y))
	var edge_scale := minf(sx, sy)
	var arrow_pos := center + rel * edge_scale
	var perp := Vector2(-dir.y, dir.x)

	var tip := arrow_pos + dir * arrow_length
	var left := arrow_pos - dir * (arrow_length * 0.6) + perp * (arrow_length * 0.55)
	var right := arrow_pos - dir * (arrow_length * 0.6) - perp * (arrow_length * 0.55)
	draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
	return arrow_pos

func _draw_distance(arrow_pos: Vector2, rel: Vector2, boss: Node2D, col: Color) -> void:
	var dir := rel.normalized()
	var distance := int(round(boss.global_position.distance_to(player_node.global_position)))
	var text_pos := arrow_pos - dir * 30.0 + Vector2(-40.0, 6.0)
	draw_string(
		ThemeDB.fallback_font,
		text_pos,
		"%d" % distance,
		HORIZONTAL_ALIGNMENT_CENTER,
		80.0,
		15,
		Color(col.r, col.g, col.b, 0.85)
	)
