extends SceneTree

const Arena = preload("res://scripts/arena.gd")
const TestResult = preload("res://tests/test_result.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _run() -> void:
	print("START arena tests")
	var layouts: Dictionary = {}
	for map_id in Arena.MAP_IDS:
		var arena = Arena.new()
		_check(arena.configure_map(map_id), "map was rejected: " + map_id)
		root.add_child(arena)
		await process_frame

		_check(arena.map_id == map_id, "configured map id changed: " + map_id)
		_check(arena.obstacles.size() >= 8, "map has too few obstacles: " + map_id)
		var all_obstacles_inside_bounds := true
		var center_is_open := true
		for obstacle in arena.obstacles:
			var pos: Vector2 = obstacle["pos"]
			var radius: float = obstacle["radius"]
			all_obstacles_inside_bounds = all_obstacles_inside_bounds and (
				absf(pos.x) + radius < Arena.HALF and absf(pos.y) + radius < Arena.HALF
			)
			center_is_open = center_is_open and pos.length() > radius + 180.0
		_check(all_obstacles_inside_bounds, "obstacle outside arena bounds: " + map_id)
		_check(center_is_open, "starting area is blocked: " + map_id)
		layouts[map_id] = str(arena.obstacles)

		if map_id == "crystal_caves":
			_check(arena.magnet_scale > 1.0, "crystal caves do not boost pickup magnet")
		elif map_id == "magma_forge":
			_check(arena.hazard_interval_scale < 1.0, "magma forge does not increase hazard frequency")
		elif map_id == "frozen_lab":
			_check(arena.enemy_speed_scale < 1.0, "frozen lab does not slow enemies")
		elif map_id == "hive_ruins":
			_check(arena.spawn_interval_scale < 1.0, "hive ruins do not increase spawn frequency")

		arena.free()

	var unique_layouts: Dictionary = {}
	for layout in layouts.values():
		unique_layouts[layout] = true
	_check(unique_layouts.size() == Arena.MAP_IDS.size(), "maps share obstacle layouts")
	TestResult.finish(self, _failures, "ALL_MAP_TESTS_OK", "MAP_TESTS_FAILED")
