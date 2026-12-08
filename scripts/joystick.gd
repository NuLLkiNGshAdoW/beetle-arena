extends Control

signal direction_changed(dir: Vector2)

var outer_radius: float = 68.0
var inner_radius: float = 26.0
var deadzone: float = 0.14
var dynamic_mode: bool = true

var _touch_index: int = -1
var _base_pos: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO
var _direction: Vector2 = Vector2.ZERO
var _active: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_update_base_position()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_base_position()


func _update_base_position() -> void:
	var view := get_viewport_rect().size
	var margin := maxf(outer_radius + 34.0, 112.0)
	_base_pos = Vector2(maxf(margin, view.x * 0.22), maxf(margin, view.y - margin))

func get_direction() -> Vector2:
	return _direction

func reset_stick() -> void:
	_touch_index = -1
	_active = false
	_knob_offset = Vector2.ZERO
	_direction = Vector2.ZERO
	direction_changed.emit(Vector2.ZERO)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if get_tree().paused:
		if _active:
			reset_stick()
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			if _is_point_blocked_by_hud(touch.position):
				return
			if not dynamic_mode and touch.position.distance_to(_base_pos) > outer_radius * 1.8:
				return
			_touch_index = touch.index
			_active = true
			if dynamic_mode:
				_base_pos = touch.position
			_update_stick(touch.position)
		elif not touch.pressed and touch.index == _touch_index:
			reset_stick()

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index and _active:
			_update_stick(drag.position)

func _is_point_blocked_by_hud(screen_pos: Vector2) -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and hovered != self and hovered.visible:
		if hovered.mouse_filter == Control.MOUSE_FILTER_STOP:
			return true
	if screen_pos.y < 180.0:
		return true
	return false

func _update_stick(touch_pos: Vector2) -> void:
	var delta := touch_pos - _base_pos
	var dist := delta.length()
	if dist > outer_radius:
		_knob_offset = delta.normalized() * outer_radius
	else:
		_knob_offset = delta

	var norm := _knob_offset / outer_radius
	if norm.length() < deadzone:
		_direction = Vector2.ZERO
	else:
		_direction = norm.normalized() * clampf((norm.length() - deadzone) / (1.0 - deadzone), 0.0, 1.0)

	direction_changed.emit(_direction)
	queue_redraw()

func _draw() -> void:
	if not _active:
		return
	draw_circle(_base_pos, outer_radius, Color(0.035, 0.075, 0.13, 0.42))
	draw_circle(_base_pos, outer_radius - 5.0, Color(0.12, 0.28, 0.43, 0.26))
	draw_arc(_base_pos, outer_radius, 0.0, TAU, 40, Color(0.58, 0.86, 1.0, 0.72), 2.5)
	draw_arc(_base_pos, outer_radius - 5.0, PI * 1.2, PI * 1.8, 24, Color(0.9, 0.97, 1.0, 0.52), 2.0)

	var knob_pos := _base_pos + _knob_offset
	var knob_alpha := 0.82
	draw_circle(knob_pos, inner_radius, Color(0.06, 0.18, 0.31, knob_alpha))
	draw_circle(knob_pos, inner_radius - 4.0, Color(0.26, 0.58, 0.82, knob_alpha))
	draw_arc(knob_pos, inner_radius - 2.0, 0.0, TAU, 28, Color(0.84, 0.96, 1.0, knob_alpha), 1.8)
	draw_circle(
		knob_pos + Vector2(-inner_radius * 0.28, -inner_radius * 0.34),
		inner_radius * 0.24,
		Color(1.0, 1.0, 1.0, 0.48)
	)
