extends Node

signal combo_changed(count: int, multiplier: float, timer_ratio: float)
signal combo_broken(final_count: int)

var combo_window: float = 3.2
var combo_count: int = 0
var _time_left: float = 0.0

func register_kill() -> void:
	combo_count += 1
	_time_left = combo_window
	combo_changed.emit(combo_count, get_xp_multiplier(), 1.0)

func reset_combo() -> void:
	if combo_count > 0:
		var old := combo_count
		combo_count = 0
		_time_left = 0.0
		combo_broken.emit(old)
		combo_changed.emit(0, 1.0, 0.0)

func get_xp_multiplier() -> float:
	if combo_count >= 50:
		return 5.0
	if combo_count >= 35:
		return 3.5
	if combo_count >= 20:
		return 2.5
	if combo_count >= 10:
		return 2.0
	if combo_count >= 5:
		return 1.5
	return 1.0


func get_score_multiplier() -> float:
	return get_xp_multiplier()

func _process(delta: float) -> void:
	if combo_count <= 0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		reset_combo()
	else:
		combo_changed.emit(combo_count, get_xp_multiplier(), clampf(_time_left / combo_window, 0.0, 1.0))
