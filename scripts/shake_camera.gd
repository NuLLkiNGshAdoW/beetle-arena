extends Camera2D

var _strength := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position_smoothing_enabled = true
	position_smoothing_speed = 10.0


func shake(amount: float) -> void:
	_strength = maxf(_strength, amount)


func _process(delta: float) -> void:
	if _strength > 0.1:
		offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _strength
		_strength = lerpf(_strength, 0.0, clampf(12.0 * delta, 0.0, 1.0))
	else:
		_strength = 0.0
		offset = Vector2.ZERO
