extends Node2D

const Arena = preload("res://scripts/arena.gd")
const Player = preload("res://scripts/player.gd")
const Spawner = preload("res://scripts/spawner.gd")
const Gem = preload("res://scripts/gem.gd")
const Joystick = preload("res://scripts/joystick.gd")
const Hud = preload("res://scripts/hud.gd")
const Bullet = preload("res://scripts/bullet.gd")
const HazardZone = preload("res://scripts/hazard_zone.gd")
const EnemyProjectile = preload("res://scripts/enemy_projectile.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const SaveData = preload("res://scripts/save_data.gd")
const ComboTracker = preload("res://scripts/combo_tracker.gd")
const Localization = preload("res://scripts/localization.gd")
const Balance = preload("res://scripts/balance.gd")
const OverloadZone = preload("res://scripts/overload_zone.gd")
const TargetCompass = preload("res://scripts/target_compass.gd")

const MENU_SCENE := "res://menu.tscn"
const ARENA_EVENT_INTERVAL := 60.0
const ARENA_EVENT_WARNING_SECONDS := 8.0
const ARENA_EVENT_RADIUS := 480.0

var player
var spawner
var hud
var joystick
var gems_root: Node2D
var enemies_root: Node2D
var bullets_root: Node2D
var arena

var time_alive := 0.0
var kills := 0
var score := 0
var level := 1
var xp := 0
var xp_needed := 100
var pending_levelups := 0
var game_over := false
var _choosing := false
var _earned_coins := 0
var _coins_at_run_start := 0
var _upgrade_reroll_used := false
var _pending_upgrade_titles: Dictionary = {}
var _run_build_names: Array[String] = []
var _run_build_ids: Array[String] = []
var _achievement_notifications: Array[String] = []
var combo_tracker
var _bullet_pool: Array[Node] = []
var bullet_pool_limit := 128
var _time_achievement_checked := false
var overload_timer := 0.0
var _arena_event_timer := ARENA_EVENT_INTERVAL
var _arena_event_warning_shown := false
var _chain_lightning_timer := 1.0
var _battle_drone_timer := 1.0
var _shockwave_timer := 2.0
var _vampiric_hit_timer := 0.0
var _lightning_visual_timer := 0.0
var _lightning_line: Line2D
var target_compass


func _ready() -> void:
	SaveData.ensure()
	_coins_at_run_start = SaveData.coins
	SaveData.apply_quality()
	match SaveData.quality:
		"low":
			bullet_pool_limit = 64
		"high":
			bullet_pool_limit = 192
		_:
			bullet_pool_limit = 128
	Engine.time_scale = 1.0
	get_tree().paused = false
	RenderingServer.set_default_clear_color(Color("07080d"))
	add_child(Sfx.new())
	_lightning_line = Line2D.new()
	_lightning_line.width = 5.0
	_lightning_line.default_color = Color(0.35, 0.9, 1.0, 0.95)
	_lightning_line.z_index = 25
	_lightning_line.visible = false
	add_child(_lightning_line)

	arena = Arena.new()
	arena.name = "Arena"
	arena.configure_map(SaveData.selected_arena)
	add_child(arena)

	gems_root = _make_container("Gems")
	enemies_root = _make_container("Enemies")
	bullets_root = _make_container("Bullets")

	player = Player.new()
	player.name = "Player"
	player.apply_class_preset(SaveData.selected_class, SaveData.get_unlocked_achievements())
	player.magnet_radius *= arena.magnet_scale
	add_child(player)
	player.died.connect(_on_player_died)
	player.hurt.connect(_on_player_hurt)
	player.shoot_requested.connect(_on_player_shoot_requested)

	spawner = Spawner.new()
	spawner.name = "Spawner"
	spawner.hazard_interval_seconds = Balance.HAZARD_INTERVAL_SECONDS * arena.hazard_interval_scale
	spawner.enemy_speed_scale = arena.enemy_speed_scale
	spawner.spawn_interval_scale = arena.spawn_interval_scale
	add_child(spawner)
	spawner.setup(enemies_root, player)
	spawner.enemy_killed.connect(_on_enemy_killed)
	spawner.hazard_spawn_requested.connect(_on_hazard_spawn_requested)
	spawner.boss_spawned.connect(_on_boss_spawned)
	spawner.acid_shot_requested.connect(_on_acid_shot_requested)

	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 5
	add_child(touch_layer)
	joystick = Joystick.new()
	touch_layer.add_child(joystick)

	var compass_layer := CanvasLayer.new()
	compass_layer.name = "CompassLayer"
	compass_layer.layer = 2
	add_child(compass_layer)
	target_compass = TargetCompass.new()
	target_compass.name = "TargetCompass"
	compass_layer.add_child(target_compass)
	target_compass.setup(player, player.camera)

	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.upgrade_chosen.connect(_on_upgrade_chosen)
	hud.upgrade_reroll_requested.connect(_on_upgrade_reroll_requested)
	hud.pause_pressed.connect(_on_pause_requested)
	hud.resume_pressed.connect(_on_resume_requested)
	hud.restart_pressed.connect(_on_restart_pressed)
	hud.menu_pressed.connect(_on_menu_pressed)
	hud.build_save_requested.connect(_on_build_save_requested)
	player.hp_changed.connect(hud.update_hp)
	hud.update_hp(player.hp, player.max_hp)
	hud.update_xp(xp, xp_needed)
	hud.update_score_and_time(score, 0.0)
	overload_timer = 12.0
	_arena_event_timer = ARENA_EVENT_INTERVAL
	_arena_event_warning_shown = false

	combo_tracker = ComboTracker.new()
	combo_tracker.name = "ComboTracker"
	add_child(combo_tracker)
	combo_tracker.combo_changed.connect(_on_combo_changed)
	combo_tracker.combo_broken.connect(_on_combo_broken)
	if SaveData.games == 0:
		hud.show_first_run_tutorial()


func _make_container(container_name: String) -> Node2D:
	var container := Node2D.new()
	container.name = container_name
	add_child(container)
	return container


func _process(delta: float) -> void:
	if game_over:
		return
	time_alive += delta
	if arena != null:
		arena.set_elapsed(time_alive)
	player.set_joystick_direction(joystick.get_direction())
	_try_auto_activate_class_ability()
	hud.update_score_and_time(score, time_alive)
	_update_overload_zones(delta)
	_update_overload_hud()
	_update_arena_event(delta)
	_vampiric_hit_timer = maxf(0.0, _vampiric_hit_timer - delta)
	_update_auto_abilities(delta)
	if SaveData.register_challenge_time(delta):
		_notify_challenge_completed()
	_check_time_achievement()
	SaveData.tick()


func _on_player_shoot_requested(origin: Vector2, direction: Vector2) -> void:
	var spread_count: int = int(player.multishot)
	var spread_step := deg_to_rad(10.0)
	var critical_hit := false
	for i in spread_count:
		var spread_index := i - (spread_count - 1) * 0.5
		var bullet_dir := direction.rotated(spread_step * spread_index)
		var final_damage: int = int(player.bullet_damage)
		if randf() < float(player.crit_chance) * 0.10:
			final_damage *= 2
			critical_hit = true
		_spawn_bullet(
			origin,
			bullet_dir,
			final_damage,
			player.pierce,
			player.ricochet,
			player.synergy_storm_volley,
			player.synergy_heavy_lance,
			2.5 + 0.8 * float(player.homing_rounds) if player.homing_rounds > 0 else 0.0
		)
	if critical_hit and player.synergy_deadeye:
		player.ability_cooldown_remaining = maxf(
			0.0,
			player.ability_cooldown_remaining - 0.35
		)
	Sfx.play("shoot")


func _spawn_bullet(
	origin: Vector2,
	direction: Vector2,
	damage: int,
	pierce: int = 0,
	ricochet: int = 0,
	storm_volley: bool = false,
	heavy_lance: bool = false,
	homing_turn_rate: float = 0.0
) -> void:
	var bullet
	var is_new := false
	if _bullet_pool.is_empty():
		bullet = Bullet.new()
		is_new = true
	else:
		bullet = _bullet_pool.pop_back()
	bullet.configure(
		origin,
		direction,
		player.bullet_speed,
		damage,
		pierce,
		ricochet,
		260.0,
		0.75,
		storm_volley,
		heavy_lance,
		homing_turn_rate
	)
	if is_new:
		bullet.enemy_hit.connect(_on_bullet_enemy_hit)
		bullet.split_requested.connect(_on_bullet_split_requested)
		bullet.expired.connect(_on_bullet_expired)
	bullets_root.add_child(bullet)


func _on_bullet_split_requested(origin: Vector2, direction: Vector2, damage: int, _speed: float) -> void:
	# Сигнал приходит из физического колбэка bullet.gd, поэтому добавляем снаряд отложенно.
	call_deferred("_spawn_bullet", origin + direction * 12.0, direction, damage, 0, 0, false, false)


func _on_bullet_expired(bullet: Node) -> void:
	if bullet == null or not is_instance_valid(bullet) or _bullet_pool.has(bullet):
		return
	call_deferred("_release_bullet_to_pool", bullet)


func _release_bullet_to_pool(bullet: Node) -> void:
	if bullet == null or not is_instance_valid(bullet) or _bullet_pool.has(bullet):
		return
	if bullet.has_method("release_from_scene"):
		bullet.release_from_scene()
	if _bullet_pool.size() < bullet_pool_limit:
		if bullet.get_parent() == bullets_root:
			bullets_root.remove_child(bullet)
		_bullet_pool.append(bullet)
	else:
		bullet.queue_free()


func _on_bullet_enemy_hit(enemy: Node, damage: int, hit_pos: Vector2, _bounces_left: int) -> void:
	var applied_damage := damage
	if (
		enemy != null
		and is_instance_valid(enemy)
		and enemy.has_method("take_damage")
		and (not enemy.has_method("is_dead") or not enemy.is_dead())
	):
		if player.executioner > 0:
			var target_hp := int(enemy.get("hp"))
			var target_max_hp := maxi(1, int(enemy.get("max_hp")))
			var execute_threshold := 0.22 + 0.08 * float(player.executioner)
			if float(target_hp) / float(target_max_hp) <= execute_threshold:
				var execute_multiplier := 1.2 + 0.15 * float(player.executioner)
				applied_damage = maxi(1, int(round(float(damage) * execute_multiplier)))
		enemy.take_damage(applied_damage)
		if player.toxic_spores > 0 and not enemy.is_dead():
			enemy.apply_poison(3 * player.toxic_spores, 3.2)
		if player.frost_rounds > 0 and not enemy.is_dead():
			var slow_multiplier := 0.82 - 0.06 * float(player.frost_rounds - 1)
			enemy.apply_slow(slow_multiplier, 1.5 + 0.35 * float(player.frost_rounds))
		if player.explosive_rounds > 0:
			_apply_explosive_splash(enemy, hit_pos, applied_damage)
		if player.vampiric_rounds > 0 and _vampiric_hit_timer <= 0.0:
			if player.heal(player.vampiric_rounds) > 0:
				_vampiric_hit_timer = 0.8
	Sfx.play("hit")
	if damage >= 20 or randf() < 0.3:
		Fx.damage_number(hit_pos, str(applied_damage), Color(0.85, 1.0, 1.0))


func _apply_explosive_splash(primary_target: Node, hit_pos: Vector2, direct_damage: int) -> void:
	var ability_level: int = player.explosive_rounds
	var blast_radius := 64.0 + float(ability_level) * 18.0
	var splash_damage := maxi(1, int(round(float(direct_damage) * (0.25 + 0.12 * ability_level))))
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == primary_target or not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var target := node as Node2D
		if target.global_position.distance_to(hit_pos) <= blast_radius:
			target.take_damage(splash_damage)
	Fx.burst(hit_pos, Color(1.0, 0.5, 0.2), 5 + ability_level * 2, 170.0, 5.0, 0.24)


func _update_auto_abilities(delta: float) -> void:
	if _lightning_visual_timer > 0.0:
		_lightning_visual_timer = maxf(0.0, _lightning_visual_timer - delta)
		if _lightning_visual_timer <= 0.0:
			_lightning_line.visible = false
			_lightning_line.clear_points()

	if player.chain_lightning > 0:
		_chain_lightning_timer -= delta
		if _chain_lightning_timer <= 0.0:
			_chain_lightning_timer = maxf(2.4, 5.2 - float(player.chain_lightning) * 0.8)
			_cast_chain_lightning()
	if player.battle_drone > 0:
		_battle_drone_timer -= delta
		if _battle_drone_timer <= 0.0:
			_battle_drone_timer = maxf(1.6, 4.0 - float(player.battle_drone) * 0.65)
			_fire_battle_drones()
	if player.shockwave > 0:
		_shockwave_timer -= delta
		if _shockwave_timer <= 0.0:
			_shockwave_timer = maxf(2.7, 6.0 - float(player.shockwave) * 0.65)
			_cast_shockwave()


func _cast_shockwave() -> void:
	var ability_level: int = player.shockwave
	var radius := 135.0 + 24.0 * float(ability_level)
	var damage := maxi(1, int(round(float(player.bullet_damage) * (0.28 + 0.08 * ability_level))))
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var target := node as Node2D
		if target.global_position.distance_to(player.global_position) > radius:
			continue
		if target.has_method("take_damage"):
			target.take_damage(damage)
		if is_instance_valid(target) and target.has_method("apply_knockback"):
			target.apply_knockback(
				player.global_position,
				360.0 + 90.0 * ability_level,
				0.18 + 0.04 * ability_level
			)
	Fx.burst(player.global_position, Color(0.45, 0.82, 1.0), 12 + ability_level * 4, radius, 7.0, 0.32)


func _cast_chain_lightning() -> void:
	var candidates := get_tree().get_nodes_in_group("enemies")
	var hit_targets: Array[Node2D] = []
	var source_pos: Vector2 = player.global_position
	_lightning_line.clear_points()
	_lightning_line.add_point(_lightning_line.to_local(source_pos))
	for chain_index in range(1 + player.chain_lightning):
		var max_distance := 560.0 if chain_index == 0 else 240.0
		var target: Node2D = _find_nearest_chain_target(
			source_pos,
			candidates,
			hit_targets,
			max_distance
		)
		if target == null:
			break
		var target_pos: Vector2 = target.global_position
		hit_targets.append(target)
		_lightning_line.add_point(_lightning_line.to_local(target_pos))
		var damage_scale := 0.82 * pow(0.78, chain_index)
		target.take_damage(maxi(1, int(round(float(player.bullet_damage) * damage_scale))))
		Fx.burst(target_pos, Color(0.35, 0.9, 1.0), 5, 140.0, 4.0, 0.2)
		source_pos = target_pos
	if hit_targets.is_empty():
		_lightning_line.clear_points()
		return
	_lightning_line.visible = true
	_lightning_line.modulate.a = 1.0
	_lightning_visual_timer = 0.22


func _find_nearest_chain_target(
	origin: Vector2,
	candidates: Array,
	excluded_targets: Array[Node2D],
	max_distance: float
) -> Node2D:
	var best_target: Node2D = null
	var best_distance_squared := max_distance * max_distance
	for node in candidates:
		if not is_instance_valid(node) or not (node is Node2D) or excluded_targets.has(node):
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		var target := node as Node2D
		var distance_squared := origin.distance_squared_to(target.global_position)
		if distance_squared <= best_distance_squared:
			best_distance_squared = distance_squared
			best_target = target
	return best_target


func _fire_battle_drones() -> void:
	var target: Node2D = player._find_nearest_enemy()
	if target == null:
		return
	var drone_count: int = player.battle_drone
	var damage: int = maxi(1, int(round(float(player.bullet_damage) * 0.55)))
	for drone_index in range(drone_count):
		var origin: Vector2 = player.get_battle_drone_position(drone_index)
		var direction: Vector2 = (target.global_position - origin).normalized()
		_spawn_bullet(origin, direction, damage)
		Fx.burst(origin, Color(0.4, 0.92, 1.0), 3, 110.0, 3.0, 0.16)


func _on_enemy_killed(pos: Vector2, xp_value: int) -> void:
	kills += 1
	combo_tracker.register_kill()
	Sfx.play("kill")
	if SaveData.register_challenge_kill():
		_notify_challenge_completed()
	var expedition_before := SaveData.get_expedition()
	if SaveData.register_expedition_kill():
		_notify_expedition_completed(int(expedition_before["reward"]))
	var burst_color := Color(0.55, 0.95, 1.0)
	if xp_value >= 25:
		burst_color = Color(1.0, 0.75, 0.3)
	Fx.burst(pos, burst_color, 10, 170.0, 5.0, 0.4)
	var combo_multiplier: float = float(combo_tracker.get_score_multiplier())
	score += int(round(float(xp_value * 10) * combo_multiplier))
	var coin_reward := Balance.get_enemy_coin_reward(xp_value)
	_earned_coins += coin_reward
	if SaveData.register_challenge_coins(coin_reward):
		_notify_challenge_completed()
	expedition_before = SaveData.get_expedition()
	if SaveData.register_expedition_coins(coin_reward):
		_notify_expedition_completed(int(expedition_before["reward"]))
	var gem := Gem.new()
	gem.value = xp_value
	gem.player = player
	gem.position = pos
	gem.collected.connect(_on_gem_collected)
	gems_root.call_deferred("add_child", gem)


func _update_arena_event(delta: float) -> void:
	_arena_event_timer -= delta
	if (
		not _arena_event_warning_shown
		and _arena_event_timer > 0.0
		and _arena_event_timer <= ARENA_EVENT_WARNING_SECONDS
	):
		_arena_event_warning_shown = true
		hud.show_toast(Localization.text("arena_warning_" + arena.map_id, SaveData.language))
	if _arena_event_timer > 0.0:
		return
	_arena_event_timer = ARENA_EVENT_INTERVAL
	_arena_event_warning_shown = false
	_trigger_arena_event()


func _trigger_arena_event() -> void:
	if arena == null or player == null or not is_instance_valid(player):
		return
	var event_color := Color("8ce5a4")
	match arena.map_id:
		"moss_garden":
			player.heal(20)
		"crystal_caves":
			event_color = Color("c29aff")
			for gem in gems_root.get_children():
				if not is_instance_valid(gem) or not (gem is Node2D):
					continue
				if (gem as Node2D).global_position.distance_to(player.global_position) <= 720.0:
					if gem.has_method("magnetize"):
						gem.magnetize()
		"magma_forge":
			event_color = Color("ff8059")
			_damage_nearby_enemies(ARENA_EVENT_RADIUS, 48)
		"frozen_lab":
			event_color = Color("6edaff")
			_freeze_nearby_enemies(ARENA_EVENT_RADIUS, 1.4)
		"hive_ruins":
			event_color = Color("80e69c")
			spawner.spawn_swarm_event(5)
	hud.show_toast(Localization.text("arena_event_" + arena.map_id, SaveData.language))
	Sfx.play("levelup")
	Fx.burst(player.global_position, event_color, 24, 260.0, 7.0, 0.55)
	player.shake_camera(3.0)
	Fx.vibrate(45)


func _damage_nearby_enemies(radius: float, damage: int) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if (enemy as Node2D).global_position.distance_to(player.global_position) > radius:
			continue
		if enemy.has_method("take_damage"):
			enemy.take_damage(damage)


func _freeze_nearby_enemies(radius: float, duration: float) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if (enemy as Node2D).global_position.distance_to(player.global_position) > radius:
			continue
		if enemy.has_method("apply_knockback"):
			enemy.apply_knockback(player.global_position, 0.0, duration)


func _try_auto_activate_class_ability() -> void:
	if game_over or _choosing or hud.is_paused() or player.ability_cooldown_remaining > 0.0:
		return
	if _should_auto_activate_class_ability():
		_activate_class_ability()

func _should_auto_activate_class_ability() -> bool:
	var closest_distance := INF
	var stomp_targets := 0
	var nearby_boss := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var distance: float = player.global_position.distance_to((enemy as Node2D).global_position)
		closest_distance = minf(closest_distance, distance)
		if distance <= 230.0:
			stomp_targets += 1
			if enemy.is_in_group("bosses"):
				nearby_boss = true

	var should_activate := false
	match SaveData.selected_class:
		"scout":
			should_activate = closest_distance <= 170.0
		"rhino":
			should_activate = nearby_boss or stomp_targets >= 2
		"gunner":
			should_activate = closest_distance <= 480.0
	return should_activate

func _activate_class_ability() -> void:
	if game_over or _choosing or hud.is_paused():
		return
	var ability: String = player.activate_class_ability()
	if ability.is_empty():
		return

	var ability_name := Localization.text("ability_" + ability, SaveData.language)
	hud.show_toast(ability_name)
	match ability:
		"scout":
			Fx.burst(player.global_position, Color(0.35, 0.85, 1.0), 12, 210.0, 5.0, 0.3)
			player.shake_camera(2.5)
			Fx.vibrate(30)
		"rhino":
			_apply_rhino_stomp()
			Fx.burst(player.global_position, Color(1.0, 0.62, 0.2), 24, 300.0, 8.0, 0.55)
			player.shake_camera(7.0)
			Fx.vibrate(70)
		"gunner":
			Fx.burst(player.global_position, Color(0.45, 1.0, 0.38), 16, 240.0, 6.0, 0.4)
			Sfx.play("levelup")
			Fx.vibrate(40)

func _apply_rhino_stomp() -> void:
	const STOMP_RADIUS := 230.0
	const STOMP_DAMAGE := 52
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		var target := enemy as Node2D
		if target.global_position.distance_to(player.global_position) > STOMP_RADIUS:
			continue
		if target.has_method("take_damage"):
			target.take_damage(STOMP_DAMAGE)
		if (
			is_instance_valid(target)
			and target.has_method("is_dead")
			and not target.is_dead()
			and target.has_method("apply_knockback")
		):
			target.apply_knockback(player.global_position, 520.0, 0.85)

	for projectile in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(projectile) or not (projectile is Node2D):
			continue
		if (projectile as Node2D).global_position.distance_to(player.global_position) <= STOMP_RADIUS:
			projectile.queue_free()


func _on_combo_changed(count: int, multiplier: float, timer_ratio: float) -> void:
	hud.update_combo(count, multiplier, timer_ratio)


func _on_combo_broken(_final_count: int) -> void:
	hud.update_combo(0, 1.0, 0.0)




func _check_time_achievement() -> void:
	if _time_achievement_checked or time_alive < 300.0:
		return
	_time_achievement_checked = true
	var unlocked := SaveData.check_achievements({"time": time_alive})
	_announce_achievements(unlocked)


func _announce_achievements(unlocked: Array) -> void:
	if unlocked.is_empty():
		return
	_achievement_notifications.append_array(unlocked)
	if hud == null:
		return
	for id in unlocked:
		var title := Localization.text("ach_" + str(id), SaveData.language)
		hud.show_toast("%s: %s" % [Localization.text("achievement_unlocked", SaveData.language), title])


func _notify_challenge_completed() -> void:
	Sfx.play("levelup")
	if hud != null:
		hud.show_toast("%s: %s" % [
			Localization.text("daily_challenge", SaveData.language),
			Localization.text("completed", SaveData.language),
		])


func _notify_expedition_completed(reward: int) -> void:
	Sfx.play("levelup")
	if hud != null:
		hud.show_toast(Localization.text("expedition_milestone", SaveData.language) % reward)


func _on_player_hurt(amount: int) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.shake_camera(9.0)
	Fx.vibrate(35)
	Sfx.play("hurt")
	Fx.damage_number(player.global_position, "-%d" % maxi(1, amount), Color(1.0, 0.32, 0.28))


func _on_gem_collected(value: int) -> void:
	Sfx.play("gem")
	if player.synergy_harvest:
		player.heal(2)
	var xp_multiplier := 1.0 + 0.08 * float(player.quantum_crystals)
	xp += maxi(1, int(round(float(value) * xp_multiplier)))
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = int(xp_needed * 1.25) + 20
		pending_levelups += 1
	hud.update_xp(xp, xp_needed)
	if pending_levelups > 0 and not _choosing:
		_show_levelup()


func _on_hazard_spawn_requested(player_pos: Vector2, minutes: float) -> void:
	var active_zones := get_tree().get_nodes_in_group("hazard_zones").size()
	var zone_limit := 2
	if SaveData.quality == "high":
		zone_limit = 4
	elif SaveData.quality == "low":
		zone_limit = 1
	if active_zones >= zone_limit:
		return
	var zone := HazardZone.new()
	zone.name = "HazardZone"
	zone.add_to_group("hazard_zones")
	add_child(zone)
	zone.setup_random_position(
		player_pos,
		84.0 - minf(16.0, minutes * 3.0),
		7.5 + minf(2.5, minutes * 0.5)
	)


func _update_overload_zones(delta: float) -> void:
	overload_timer -= delta
	if overload_timer > 0.0:
		return
	var zone_limit := 1
	if SaveData.quality == "high":
		zone_limit = 2
	if get_tree().get_nodes_in_group("overload_zones").size() >= zone_limit:
		overload_timer = 4.0
		return
	_spawn_overload_zone()
	overload_timer = randf_range(22.0, 30.0)
	if SaveData.quality == "low":
		overload_timer += 6.0


func _spawn_overload_zone() -> void:
	var zone := OverloadZone.new()
	zone.name = "OverloadZone"
	zone.add_to_group("overload_zones")
	add_child(zone)
	var zone_radius := 78.0
	var found_spot := false
	for _attempt in range(12):
		zone.setup_random_position(player.global_position, zone_radius)
		if _overload_spot_is_clear(zone.global_position, zone_radius):
			found_spot = true
			break
	if not found_spot:
		zone.global_position = Vector2(320.0, 320.0)
	zone.zone_charged.connect(_on_overload_zone_charged)


func _overload_spot_is_clear(pos: Vector2, zone_radius: float) -> bool:
	if arena != null:
		for item in arena.obstacles:
			var obstacle_pos: Vector2 = item["pos"]
			var obstacle_radius: float = item["radius"]
			if pos.distance_to(obstacle_pos) < zone_radius + obstacle_radius + 16.0:
				return false
	for hazard in get_tree().get_nodes_in_group("hazard_zones"):
		if hazard is Node2D and is_instance_valid(hazard):
			if pos.distance_to((hazard as Node2D).global_position) < zone_radius + 120.0:
				return false
	return true


func _on_overload_zone_charged(buff_type: String, duration: float, center_pos: Vector2) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.apply_overload_buff(buff_type, duration)
	var buff_name := Localization.text(
		"overload_shield" if buff_type == "shield" else "overload_fire",
		SaveData.language
	)
	if hud != null:
		hud.show_toast("%s: %s" % [Localization.text("overload", SaveData.language), buff_name])
	Sfx.play("levelup")
	var color := Color(0.55, 0.98, 1.0) if buff_type == "shield" else Color(1.0, 0.62, 0.18)
	Fx.burst(center_pos, color, 22, 260.0, 6.0, 0.55)
	player.shake_camera(4.5)
	Fx.vibrate(40)


func _update_overload_hud() -> void:
	if hud == null or player == null or not is_instance_valid(player):
		return
	hud.update_overload_status(player.overload_fire_timer, player.overload_shield_timer)


func _on_acid_shot_requested(origin: Vector2, direction: Vector2, damage: int, is_boss: bool) -> void:
	var active_projectiles := get_tree().get_nodes_in_group("enemy_projectiles").size()
	var projectile_limit := 24
	if SaveData.quality == "low":
		projectile_limit = 12
	elif SaveData.quality == "high":
		projectile_limit = 40
	if active_projectiles >= projectile_limit:
		return
	var projectile := EnemyProjectile.new()
	projectile.add_to_group("enemy_projectiles")
	projectile.configure(origin, direction, 340.0 if not is_boss else 410.0, damage, is_boss)
	add_child(projectile)


func _on_boss_spawned(boss: Node) -> void:
	if boss != null and boss.has_method("get"):
		boss.damaged.connect(_on_boss_damaged.bind(boss))
		boss.boss_defeated.connect(_on_boss_defeated)
		if hud != null:
			var boss_sprite: Texture2D = null
			if boss.has_method("get_boss_sprite"):
				boss_sprite = boss.call("get_boss_sprite") as Texture2D
			hud.show_boss_bar(
				_get_boss_display_name(boss),
				int(boss.hp),
				int(boss.max_hp),
				boss_sprite
			)


func _get_boss_display_name(boss: Node) -> String:
	var title := Localization.text("boss", SaveData.language)
	if boss.has_method("get_boss_role_key"):
		var role_key := str(boss.call("get_boss_role_key"))
		if not role_key.is_empty():
			title = Localization.text(role_key, SaveData.language)
	var phase := int(boss.get("boss_phase"))
	if phase > 1:
		title += " • " + (Localization.text("boss_phase", SaveData.language) % phase)
	return title


func _on_boss_defeated(pos: Vector2, _xp: int) -> void:
	if SaveData.register_challenge_boss():
		_notify_challenge_completed()
	var expedition_before := SaveData.get_expedition()
	if SaveData.register_expedition_boss():
		_notify_expedition_completed(int(expedition_before["reward"]))
	var unlocked := SaveData.check_achievements({"boss": true})
	_announce_achievements(unlocked)
	hud.hide_boss_bar()
	Sfx.play("boss_death")
	Fx.burst(pos, Color(1.0, 0.82, 0.25), 30, 330.0, 8.0, 0.75)
	Fx.burst(pos, Color(1.0, 0.4, 0.25), 18, 220.0, 6.0, 0.6)
	Fx.hit_stop(0.06, 0.15)
	Fx.vibrate(120)
	if player != null and is_instance_valid(player):
		player.shake_camera(18.0)


func _on_boss_damaged(current_hp: int, max_hp: int, _kind: int, boss: Node) -> void:
	if boss != null and is_instance_valid(boss):
		var boss_sprite: Texture2D = null
		if boss.has_method("get_boss_sprite"):
			boss_sprite = boss.call("get_boss_sprite") as Texture2D
		hud.show_boss_bar(_get_boss_display_name(boss), current_hp, max_hp, boss_sprite)
		if current_hp <= 0:
			hud.hide_boss_bar()


func _show_levelup() -> void:
	_choosing = true
	var excluded_ids: Array[String] = []
	if _upgrade_reroll_used:
		for id in _pending_upgrade_titles.keys():
			excluded_ids.append(str(id))
	var state := {
		"hp": player.hp,
		"max_hp": player.max_hp,
		"multishot": player.multishot,
		"pierce": player.pierce,
		"ricochet": player.ricochet,
		"bullet_damage": player.bullet_damage,
		"shield": player.shield,
		"regen": player.regen,
		"magnet_radius": player.magnet_radius,
		"orbitals": player.orbitals,
		"crit_chance": player.crit_chance,
		"chain_lightning": player.chain_lightning,
		"toxic_spores": player.toxic_spores,
		"explosive_rounds": player.explosive_rounds,
		"battle_drone": player.battle_drone,
		"frost_rounds": player.frost_rounds,
		"vampiric_rounds": player.vampiric_rounds,
		"executioner": player.executioner,
		"shockwave": player.shockwave,
		"reinforced_shell": player.reinforced_shell,
		"homing_rounds": player.homing_rounds,
		"quantum_crystals": player.quantum_crystals,
		"thorns": player.thorns,
		"second_wind": player.second_wind,
		"second_wind_used": player.second_wind_used,
		"synergy_storm_volley": player.synergy_storm_volley,
		"synergy_heavy_lance": player.synergy_heavy_lance,
		"synergy_vital_aegis": player.synergy_vital_aegis,
		"synergy_star_crit": player.synergy_star_crit,
		"synergy_harvest": player.synergy_harvest,
		"synergy_deadeye": player.synergy_deadeye,
	}
	var upgrade_picker := Upgrades.new()
	var preferred_ids: Array[String] = []
	if SaveData.use_build_blueprint:
		preferred_ids = SaveData.get_selected_build_blueprint()
	var choices: Array[Dictionary] = upgrade_picker.pick_choices(
		state,
		3,
		excluded_ids,
		preferred_ids
	)
	upgrade_picker.free()
	_pending_upgrade_titles.clear()
	for choice in choices:
		_pending_upgrade_titles[str(choice.get("id", ""))] = str(choice.get("title", ""))
	hud.show_upgrade_choices(choices, not _upgrade_reroll_used)
	Sfx.play("levelup")


func _on_upgrade_reroll_requested() -> void:
	if game_over or not _choosing or _upgrade_reroll_used:
		return
	_upgrade_reroll_used = true
	_show_levelup()


func _on_upgrade_chosen(id: String) -> void:
	if _pending_upgrade_titles.has(id):
		_run_build_names.append(str(_pending_upgrade_titles[id]))
		_run_build_ids.append(id)
	_pending_upgrade_titles.clear()
	player.apply_upgrade(id)
	match id:
		"synergy_storm_volley":
			player.synergy_storm_volley = true
			Fx.burst(player.global_position, Color(0.35, 0.95, 1.0), 18, 240.0, 6.0, 0.5)
		"synergy_heavy_lance":
			player.synergy_heavy_lance = true
			Fx.burst(player.global_position, Color(1.0, 0.85, 0.35), 18, 240.0, 6.0, 0.5)
		"synergy_vital_aegis":
			player.synergy_vital_aegis = true
			Fx.burst(player.global_position, Color(0.45, 0.85, 1.0), 18, 240.0, 6.0, 0.5)
		"synergy_star_crit":
			player.synergy_star_crit = true
			Fx.burst(player.global_position, Color(0.85, 0.65, 1.0), 18, 240.0, 6.0, 0.5)
		"synergy_harvest":
			player.synergy_harvest = true
			Fx.burst(player.global_position, Color(0.45, 1.0, 0.58), 18, 240.0, 6.0, 0.5)
		"synergy_deadeye":
			player.synergy_deadeye = true
			Fx.burst(player.global_position, Color(1.0, 0.48, 0.34), 18, 240.0, 6.0, 0.5)
	pending_levelups -= 1
	hud.update_hp(player.hp, player.max_hp)
	if pending_levelups > 0:
		_show_levelup()
	else:
		_choosing = false


func _on_pause_requested() -> void:
	if game_over or _choosing:
		return
	if combo_tracker != null:
		combo_tracker.reset_combo()
	joystick.reset_stick()


func _on_resume_requested() -> void:
	joystick.reset_stick()


func _on_player_died(_pos: Vector2, _xp: int) -> void:
	if game_over:
		return
	if player.try_second_wind():
		combo_tracker.reset_combo()
		hud.show_toast(Localization.text("second_wind_saved", SaveData.language))
		return
	game_over = true
	if combo_tracker != null:
		combo_tracker.reset_combo()
	spawner.is_running = false
	Sfx.play("gameover")
	get_tree().create_timer(0.8).timeout.connect(_show_game_over)


func _show_game_over() -> void:
	var records := SaveData.record_run(time_alive, kills, level, score, arena.map_id)
	SaveData.add_coins(_earned_coins)
	var unlocked := SaveData.check_achievements({
		"time": time_alive,
		"kills": SaveData.total_kills,
	})
	_announce_achievements(unlocked)
	var coins_earned_this_run := maxi(0, SaveData.coins - _coins_at_run_start)
	hud.show_game_over(
		score,
		kills,
		time_alive,
		SaveData.best_score,
		level,
		coins_earned_this_run,
		_get_run_build_summary(),
		not _run_build_ids.is_empty(),
		SaveData.selected_build_slot
	)
	if bool(records.get("score", false)) and score > 0:
		hud.show_toast(Localization.text("new_record", SaveData.language))
	get_tree().paused = true
	SaveData.flush()


func _on_build_save_requested() -> void:
	if SaveData.save_build_blueprint(_run_build_ids):
		hud.set_build_saved(true, SaveData.selected_build_slot)


func _get_run_build_summary() -> String:
	if _run_build_names.is_empty():
		return Localization.text("run_build_empty", SaveData.language)
	var summary: Array[String] = []
	for title in _run_build_names:
		if title in summary:
			continue
		summary.append("%s ×%d" % [title, _run_build_names.count(title)])
		if summary.size() >= 3:
			break
	return " • ".join(summary)


func _on_restart_pressed() -> void:
	SaveData.flush()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	SaveData.flush()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_GO_BACK_REQUEST:
			SaveData.flush()
			if not game_over and not _choosing:
				Engine.max_fps = 30
				if hud != null and not hud.is_paused():
					hud.show_pause_menu()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			SaveData.apply_quality()


func get_runtime_counts() -> Dictionary:
	return {
		"enemies": get_tree().get_nodes_in_group("enemies").size(),
		"bosses": get_tree().get_nodes_in_group("bosses").size(),
		"bullets": bullets_root.get_child_count() if bullets_root != null else 0,
		"gems": gems_root.get_child_count() if gems_root != null else 0,
		"particles": get_tree().get_nodes_in_group("effects").size(),
		"overload_zones": get_tree().get_nodes_in_group("overload_zones").size(),
	}
