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
var _achievement_notifications: Array[String] = []
var combo_tracker
var _bullet_pool: Array[Node] = []
var bullet_pool_limit := 128
var _time_achievement_checked := false
var overload_timer := 0.0
var target_compass


func _ready() -> void:
	SaveData.ensure()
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

	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)

	gems_root = _make_container("Gems")
	enemies_root = _make_container("Enemies")
	bullets_root = _make_container("Bullets")

	player = Player.new()
	player.name = "Player"
	player.apply_class_preset(SaveData.selected_class, SaveData.get_unlocked_achievements())
	add_child(player)
	player.died.connect(_on_player_died)
	player.hurt.connect(_on_player_hurt)
	player.shoot_requested.connect(_on_player_shoot_requested)

	spawner = Spawner.new()
	spawner.name = "Spawner"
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
	hud.pause_pressed.connect(_on_pause_requested)
	hud.resume_pressed.connect(_on_resume_requested)
	hud.restart_pressed.connect(_on_restart_pressed)
	hud.menu_pressed.connect(_on_menu_pressed)
	player.hp_changed.connect(hud.update_hp)
	hud.update_hp(player.hp, player.max_hp)
	hud.update_xp(xp, xp_needed)
	hud.update_score_and_time(score, 0.0)
	overload_timer = 12.0

	combo_tracker = ComboTracker.new()
	combo_tracker.name = "ComboTracker"
	add_child(combo_tracker)
	combo_tracker.combo_changed.connect(_on_combo_changed)
	combo_tracker.combo_broken.connect(_on_combo_broken)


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
	hud.update_score_and_time(score, time_alive)
	_update_overload_zones(delta)
	_update_overload_hud()
	_check_time_achievement()
	SaveData.tick()


func _on_player_shoot_requested(origin: Vector2, direction: Vector2) -> void:
	var spread_count: int = int(player.multishot)
	var spread_step := deg_to_rad(10.0)
	for i in spread_count:
		var spread_index := i - (spread_count - 1) * 0.5
		var bullet_dir := direction.rotated(spread_step * spread_index)
		var final_damage: int = int(player.bullet_damage)
		if randf() < float(player.crit_chance) * 0.10:
			final_damage *= 2
		_spawn_bullet(
			origin,
			bullet_dir,
			final_damage,
			player.pierce,
			player.ricochet,
			player.synergy_storm_volley,
			player.synergy_heavy_lance
		)
	Sfx.play("shoot")


func _spawn_bullet(
	origin: Vector2,
	direction: Vector2,
	damage: int,
	pierce: int = 0,
	ricochet: int = 0,
	storm_volley: bool = false,
	heavy_lance: bool = false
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
		heavy_lance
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
	if enemy != null and is_instance_valid(enemy) and enemy.has_method("take_damage"):
		enemy.take_damage(damage)
	Sfx.play("hit")
	if damage >= 20 or randf() < 0.3:
		Fx.damage_number(hit_pos, str(damage), Color(0.85, 1.0, 1.0))


func _on_enemy_killed(pos: Vector2, xp_value: int) -> void:
	kills += 1
	combo_tracker.register_kill()
	Sfx.play("kill")
	if SaveData.register_challenge_kill():
		Sfx.play("levelup")
		if hud != null:
			hud.show_toast("%s: %s" % [
				Localization.text("daily_challenge", SaveData.language),
				Localization.text("completed", SaveData.language),
			])
	var burst_color := Color(0.55, 0.95, 1.0)
	if xp_value >= 25:
		burst_color = Color(1.0, 0.75, 0.3)
	Fx.burst(pos, burst_color, 10, 170.0, 5.0, 0.4)
	var combo_multiplier: float = float(combo_tracker.get_score_multiplier())
	score += int(round(float(xp_value * 10) * combo_multiplier))
	_earned_coins += Balance.get_enemy_coin_reward(xp_value)
	var gem := Gem.new()
	gem.value = xp_value
	gem.player = player
	gem.position = pos
	gem.collected.connect(_on_gem_collected)
	gems_root.call_deferred("add_child", gem)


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


func _on_player_hurt(amount: int) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.shake_camera(9.0)
	Fx.vibrate(35)
	Sfx.play("hurt")
	Fx.damage_number(player.global_position, "-%d" % maxi(1, amount), Color(1.0, 0.32, 0.28))


func _on_gem_collected(value: int) -> void:
	Sfx.play("gem")
	xp += value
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
			hud.show_boss_bar(
				Localization.text("boss", SaveData.language),
				int(boss.hp),
				int(boss.max_hp)
			)


func _on_boss_defeated(pos: Vector2, _xp: int) -> void:
	var unlocked := SaveData.check_achievements({"boss": true})
	_announce_achievements(unlocked)
	hud.hide_boss_bar()
	Sfx.play("levelup")
	Fx.burst(pos, Color(1.0, 0.82, 0.25), 30, 330.0, 8.0, 0.75)
	Fx.burst(pos, Color(1.0, 0.4, 0.25), 18, 220.0, 6.0, 0.6)
	Fx.hit_stop(0.06, 0.15)
	Fx.vibrate(120)
	if player != null and is_instance_valid(player):
		player.shake_camera(18.0)


func _on_boss_damaged(current_hp: int, max_hp: int, _kind: int, boss: Node) -> void:
	if boss != null and is_instance_valid(boss):
		hud.show_boss_bar(Localization.text("boss", SaveData.language), current_hp, max_hp)
		if current_hp <= 0:
			hud.hide_boss_bar()


func _show_levelup() -> void:
	_choosing = true
	var state := {
		"hp": player.hp,
		"max_hp": player.max_hp,
		"multishot": player.multishot,
		"pierce": player.pierce,
		"ricochet": player.ricochet,
		"bullet_damage": player.bullet_damage,
		"shield": player.shield,
		"regen": player.regen,
		"orbitals": player.orbitals,
		"crit_chance": player.crit_chance,
		"synergy_storm_volley": player.synergy_storm_volley,
		"synergy_heavy_lance": player.synergy_heavy_lance,
		"synergy_vital_aegis": player.synergy_vital_aegis,
		"synergy_star_crit": player.synergy_star_crit,
	}
	hud.show_upgrade_choices(Upgrades.new().pick_choices(state, 3))
	Sfx.play("levelup")


func _on_upgrade_chosen(id: String) -> void:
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
	game_over = true
	if combo_tracker != null:
		combo_tracker.reset_combo()
	spawner.is_running = false
	Sfx.play("gameover")
	get_tree().create_timer(0.8).timeout.connect(_show_game_over)


func _show_game_over() -> void:
	var records := SaveData.record_run(time_alive, kills, level, score)
	SaveData.add_coins(_earned_coins)
	var unlocked := SaveData.check_achievements({
		"time": time_alive,
		"kills": SaveData.total_kills,
	})
	_announce_achievements(unlocked)
	hud.show_game_over(score, kills, time_alive, SaveData.best_score)
	if bool(records.get("score", false)) and score > 0:
		hud.show_toast(Localization.text("new_record", SaveData.language))
	get_tree().paused = true
	SaveData.flush()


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
