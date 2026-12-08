extends SceneTree

const GameSprites = preload("res://scripts/game_sprites.gd")
const Fx = preload("res://scripts/fx.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Player = preload("res://scripts/player.gd")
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
	var sprite_ids: Array[String] = [
		"player",
		"player_scout",
		"player_rhino",
		"player_gunner",
		"enemy_normal",
		"enemy_fast",
		"enemy_tank",
		"enemy_shooter",
		"enemy_armored",
		"enemy_boss",
		"boss_rusher",
		"boss_spitter",
		"boss_hunter",
		"boss_guardian",
		"status_poison",
		"status_slow",
		"xp_small",
		"xp_medium",
		"xp_large",
		"player_bullet",
		"acid_projectile",
		"boss_projectile",
		"hazard_acid",
		"hazard_rift",
		"overload_fire",
		"orbital",
		"drone",
		"overload_shield",
		"obstacle_moss",
		"obstacle_crystal",
		"obstacle_magma",
		"obstacle_ice",
		"obstacle_hive",
		"backdrop_moss",
		"backdrop_crystal",
		"backdrop_magma",
		"backdrop_ice",
		"backdrop_hive",
		"fx_spark",
	]
	for sprite_id in sprite_ids:
		var sprite := GameSprites.get_sprite(sprite_id)
		_check(sprite != null, "%s sprite did not load" % sprite_id)
		if sprite is AtlasTexture:
			var atlas_sprite := sprite as AtlasTexture
			_check(atlas_sprite.atlas != null, "%s has no backing atlas" % sprite_id)
			_check(
				atlas_sprite.region.size == Vector2.ONE * GameSprites.CELL_SIZE,
				"%s has an unexpected atlas cell size" % sprite_id
			)
			if atlas_sprite.atlas != null:
				var atlas_size := Vector2(
					atlas_sprite.atlas.get_width(),
					atlas_sprite.atlas.get_height()
				)
				_check(
					atlas_sprite.region.position.x >= 0.0
						and atlas_sprite.region.position.y >= 0.0
						and atlas_sprite.region.end.x <= atlas_size.x
						and atlas_sprite.region.end.y <= atlas_size.y,
					"%s region lies outside the atlas" % sprite_id
				)
	var class_icon := GameSprites.get_sprite_icon("player_rhino")
	_check(
		class_icon != null and class_icon.get_width() == 56 and class_icon.get_height() == 56,
		"class portrait texture was not resized to the expected dimensions"
	)

	var effects_root := Node2D.new()
	root.add_child(effects_root)
	current_scene = effects_root
	Fx.burst(Vector2.ZERO, Color.WHITE, 2, 20.0, 5.0, 0.1)
	var particles := effects_root.get_child(0) as CPUParticles2D
	_check(
		particles != null and particles.texture == GameSprites.get_sprite("fx_spark"),
		"particle bursts did not use the custom spark sprite"
	)
	effects_root.free()
	current_scene = null

	var player := Player.new()
	root.add_child(player)
	await process_frame
	var player_animation_time: float = player._animation_time
	player._physics_process(0.1)
	_check(
		player._animation_time > player_animation_time,
		"player sprite animation did not advance"
	)
	player.free()

	var boss := Enemy.new()
	root.add_child(boss)
	await process_frame
	var enemy_animation_time: float = boss._animation_time
	boss._physics_process(0.1)
	_check(
		boss._animation_time > enemy_animation_time,
		"enemy sprite animation did not advance"
	)
	for boss_variant in [
		{"time": 120.0, "sprite": "boss_rusher"},
		{"time": 240.0, "sprite": "boss_spitter"},
		{"time": 360.0, "sprite": "boss_hunter"},
		{"time": 0.0, "sprite": "boss_guardian"},
	]:
		boss.apply_kind_preset(Enemy.Kind.BOSS, float(boss_variant["time"]))
		_check(
			boss._sprite == GameSprites.get_sprite(str(boss_variant["sprite"])),
			"boss sprite did not match role: %s" % str(boss_variant["sprite"])
		)
	boss.free()

	var dying_enemy := Enemy.new()
	root.add_child(dying_enemy)
	await process_frame
	dying_enemy.take_damage(dying_enemy.max_hp * 2)
	_check(dying_enemy.is_dead(), "defeated enemy was not marked dead")
	_check(
		dying_enemy.collision_layer == 0 and dying_enemy.collision_mask == 0,
		"defeated enemy remained in collision"
	)
	_check(
		not dying_enemy.is_in_group("enemies"),
		"defeated enemy remained in the active enemy group"
	)
	_check(
		not dying_enemy.is_queued_for_deletion(),
		"defeated enemy was removed before its fade animation"
	)
	await create_timer(0.25).timeout
	await process_frame
	_check(
		not is_instance_valid(dying_enemy),
		"defeated enemy was not freed after its fade animation"
	)

	TestResult.finish(self, _failures, "ALL_GAME_SPRITE_TESTS_OK", "GAME_SPRITE_TESTS_FAILED")
