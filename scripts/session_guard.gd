extends Node

signal pause_requested
signal back_pressed

var _last_paused_state: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_last_paused_state = get_tree().paused
		get_tree().paused = true
		pause_requested.emit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_pressed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_pressed.emit()

static func get_daily_seed() -> int:
	var dt := Time.get_date_dict_from_system()
	var y := int(dt.get("year", 2026))
	var m := int(dt.get("month", 1))
	var d := int(dt.get("day", 1))
	return y * 10000 + m * 100 + d
