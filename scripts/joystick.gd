extends Control

const RADIUS := 90.0
const KNOB_RADIUS := 38.0
const DEADZONE := 0.12

var direction := Vector2.ZERO
# Callable(pos: Vector2) -> bool. Если вернёт true, касание не запускает джойстик (кнопки UI)
var is_blocked := Callable()

var _touch_index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			if is_blocked.is_valid() and is_blocked.call(event.position):
				return
			_touch_index = event.index
			_origin = event.position
			_knob = _origin
			_update_stick(event.position)
		elif not event.pressed and event.index == _touch_index:
			reset()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_stick(event.position)


func _update_stick(pos: Vector2) -> void:
	var delta := pos - _origin
	var dist := delta.length()
	if dist > RADIUS:
		# База «догоняет» палец, чтобы джойстик не приходилось возвращать назад
		_origin += delta.normalized() * (dist - RADIUS)
		delta = delta.normalized() * RADIUS
	_knob = _origin + delta
	var v := delta / RADIUS
	direction = Vector2.ZERO if v.length() < DEADZONE else v
	queue_redraw()


func reset() -> void:
	_touch_index = -1
	direction = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if _touch_index == -1:
		return
	draw_circle(_origin, RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(_origin, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.4), 3.0)
	draw_circle(_knob, KNOB_RADIUS, Color(1, 1, 1, 0.45))
