extends SceneTree

const Enemy = preload("res://scripts/enemy.gd")
const Gem = preload("res://scripts/gem.gd")
const MainScene = preload("res://main.tscn")
const SaveData = preload("res://scripts/save_data.gd")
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
	SaveData.ensure()
	SaveData.games = 1
	SaveData.selected_arena = "moss_garden"
	var main = MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame

	var old_hp: int = main.player.hp
	main.player.hp = maxi(1, main.player.max_hp - 40)
	main._arena_event_timer = main.ARENA_EVENT_WARNING_SECONDS + 0.1
	main._update_arena_event(0.2)
	_check(main._arena_event_warning_shown, "arena event warning was not shown")
	var warning_toast_count: int = main.hud._toast_box.get_child_count()
	main._update_arena_event(0.1)
	_check(
		main.hud._toast_box.get_child_count() == warning_toast_count,
		"arena event warning repeated during the same cycle"
	)
	main._arena_event_timer = 0.1
	main._update_arena_event(0.2)
	_check(
		main.player.hp == mini(main.player.max_hp, maxi(1, main.player.max_hp - 40) + 20),
		"garden event did not heal"
	)
	_check(
		is_equal_approx(main._arena_event_timer, main.ARENA_EVENT_INTERVAL)
			and not main._arena_event_warning_shown,
		"arena event cycle did not reset after the event"
	)
	main.player.hp = old_hp

	main.arena.map_id = "crystal_caves"
	var gem = Gem.new()
	gem.player = main.player
	gem.global_position = main.player.global_position + Vector2(500.0, 0.0)
	main.gems_root.add_child(gem)
	main._trigger_arena_event()
	_check(gem._magnet, "crystal event did not attract a nearby gem")

	main.arena.map_id = "magma_forge"
	var magma_target = main.spawner.spawn_enemy(Enemy.Kind.NORMAL)
	magma_target.global_position = main.player.global_position + Vector2(100.0, 0.0)
	var magma_hp: int = magma_target.hp
	main._trigger_arena_event()
	_check(magma_target.hp < magma_hp, "magma event did not damage a nearby enemy")

	main.arena.map_id = "frozen_lab"
	var frozen_target = main.spawner.spawn_enemy(Enemy.Kind.NORMAL)
	frozen_target.global_position = main.player.global_position + Vector2(100.0, 0.0)
	main._trigger_arena_event()
	_check(frozen_target._stun_timer > 0.0, "frozen event did not stun a nearby enemy")

	main.arena.map_id = "hive_ruins"
	var enemy_count: int = main.enemies_root.get_child_count()
	main._trigger_arena_event()
	_check(main.enemies_root.get_child_count() >= enemy_count + 5, "hive event did not spawn a swarm")

	main.spawner.is_running = false
	await create_timer(2.2).timeout
	main.queue_free()
	await process_frame
	await process_frame
	current_scene = null
	TestResult.finish(self, _failures, "ALL_ARENA_EVENT_TESTS_OK", "ARENA_EVENT_TESTS_FAILED")
