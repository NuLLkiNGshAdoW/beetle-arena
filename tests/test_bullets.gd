extends SceneTree

const MainScene = preload("res://main.tscn")
const TestResult = preload("res://tests/test_result.gd")
const SaveData = preload("res://scripts/save_data.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _run() -> void:
	SaveData.ensure()
	SaveData.games = 1
	var main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# 1. Обычный спавн и возврат в пул.
	for i in 8:
		main._spawn_bullet(Vector2.ZERO, Vector2.RIGHT, 10)
	await process_frame
	var spawned: int = main.bullets_root.get_child_count()
	_check(spawned >= 8, "bullets not spawned (%d)" % spawned)

	var bullets: Array = main.bullets_root.get_children()
	for bullet in bullets:
		main._on_bullet_expired(bullet)
		main._on_bullet_expired(bullet)  # повторный сигнал не должен дублировать пул
	await process_frame
	await process_frame

	var seen := {}
	var duplicates := 0
	for bullet in main._bullet_pool:
		if seen.has(bullet):
			duplicates += 1
		seen[bullet] = true
	_check(duplicates == 0, "bullet pool has duplicates (%d)" % duplicates)
	_check(main._bullet_pool.size() == spawned, "bullet pool size %d != %d" % [main._bullet_pool.size(), spawned])
	_check(main.bullets_root.get_child_count() == 0, "expired bullets still in scene")

	# 2. Отложенный спавн осколков «Штормового веера».
	var before: int = main.bullets_root.get_child_count()
	main._on_bullet_split_requested(Vector2.ZERO, Vector2.UP, 5, 600.0)
	_check(main.bullets_root.get_child_count() == before, "split bullet spawned immediately")
	await process_frame
	await process_frame
	_check(main.bullets_root.get_child_count() == before + 1, "split bullet not spawned deferred")

	# 3. Пуля после release не должна снова попасть в пул.
	var split_bullet = main.bullets_root.get_child(main.bullets_root.get_child_count() - 1)
	split_bullet.release_from_scene()
	split_bullet._on_body_entered(main.player)
	split_bullet._on_body_entered(main.player)
	await process_frame
	var pool_before: int = main._bullet_pool.size()
	split_bullet._expire()
	await process_frame
	_check(main._bullet_pool.size() == pool_before, "spent bullet emitted expired again")

	for pooled_bullet in main._bullet_pool:
		if is_instance_valid(pooled_bullet):
			pooled_bullet.free()
	main._bullet_pool.clear()
	main.queue_free()
	await process_frame
	await process_frame

	TestResult.finish(self, _failures, "ALL_BULLET_TESTS_OK", "BULLET_TESTS_FAILED")
