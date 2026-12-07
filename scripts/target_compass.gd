extends Control

var player_node: Node2D = null
var camera_node: Camera2D = null
var arrow_margin: float = 44.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func setup(player: Node2D, cam: Camera2D = null) -> void:
	player_node = player
	camera_node = cam

func _process(_delta: float) -> void:
	if player_node != null and is_instance_valid(player_node):
		queue_redraw()

func _draw() -> void:
	if player_node == null or not is_instance_valid(player_node):
		return

	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return

	var screen_center := vp_size * 0.5
	var zoom := Vector2.ONE
	if camera_node != null and is_instance_valid(camera_node):
		zoom = camera_node.zoom

	for boss in get_tree().get_nodes_in_group("bosses"):
		if boss == null or not is_instance_valid(boss) or not (boss is Node2D):
			continue
		var boss_2d := boss as Node2D
		if boss_2d.has_method("is_dead") and boss_2d.is_dead():
			continue
		var rel := (boss_2d.global_position - player_node.global_position) * zoom
		var half_w := vp_size.x * 0.5 - arrow_margin
		var half_h := vp_size.y * 0.5 - arrow_margin - 40.0
		if absf(rel.x) > half_w or absf(rel.y) > half_h:
			_draw_edge_arrow(screen_center, rel, half_w, half_h, Color(1.0, 0.75, 0.2, 0.95), 14.0)

func _draw_edge_arrow(center: Vector2, rel: Vector2, half_w: float, half_h: float, col: Color, size: float) -> void:
	if rel == Vector2.ZERO:
		return
	var dir := rel.normalized()
	var sx := half_w / maxf(0.001, absf(rel.x))
	var sy := half_h / maxf(0.001, absf(rel.y))
	var scale := minf(sx, sy)
	var arrow_pos := center + rel * scale
	var perp := Vector2(-dir.y, dir.x)

	var tip := arrow_pos + dir * size
	var left := arrow_pos - dir * (size * 0.6) + perp * (size * 0.55)
	var right := arrow_pos - dir * (size * 0.6) - perp * (size * 0.55)
	draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
