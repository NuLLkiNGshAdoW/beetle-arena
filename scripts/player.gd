extends CharacterBody2D

signal hp_changed(current_hp: int, max_hp: int)
signal died(pos: Vector2, xp: int)
signal shoot_requested(origin: Vector2, direction: Vector2)
signal hurt(amount: int)

const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const CLASSES_SCRIPT = preload("res://scripts/player_classes.gd")
const ShakeCamera = preload("res://scripts/shake_camera.gd")
const SaveData = preload("res://scripts/save_data.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")

var max_hp: int = 100
var hp: int = 100
var move_speed: float = 230.0
var fire_interval: float = 0.35
var bullet_damage: int = 15
var bullet_speed: float = 680.0
var multishot: int = 1
var pierce: int = 0
var ricochet: int = 0
var magnet_radius: float = 110.0
var radius: float = 20.0

var shell_color: Color = Color(0.28, 0.82, 0.95, 1.0)
var joystick_dir: Vector2 = Vector2.ZERO
var camera: Camera2D
var shield := 0
var regen := 0
var orbitals := 0
var orbital_damage := 8
var crit_chance := 0
var chain_lightning := 0
var toxic_spores := 0
var explosive_rounds := 0
var battle_drone := 0
var frost_rounds := 0
var vampiric_rounds := 0
var executioner := 0
var shockwave := 0
var reinforced_shell := 0
var homing_rounds := 0
var quantum_crystals := 0
var thorns := 0
var second_wind := 0
var second_wind_used := false
var synergy_storm_volley := false
var synergy_heavy_lance := false
var synergy_vital_aegis := false
var synergy_star_crit := false
var synergy_harvest := false
var synergy_deadeye := false

const OVERLOAD_FIRE_SCALE := 0.55
const OVERLOAD_SHIELD_CAPACITY := 35
const SCOUT_DASH_DURATION := 0.28
const SCOUT_DASH_SPEED := 850.0
const GUNNER_OVERDRIVE_DURATION := 5.5
const GUNNER_OVERDRIVE_FIRE_SCALE := 0.58

var overload_fire_timer: float = 0.0
var overload_shield_timer: float = 0.0
var _overload_shield_hp := 0
var ability_cooldown_remaining := 0.0
var ability_cooldown_duration := 16.0
var _class_id := "scout"
var _dash_timer := 0.0
var _dash_direction := Vector2.ZERO
var _overdrive_timer := 0.0
var _normal_collision_mask := 1 | 2 | 4 | 8

var _fire_timer: float = 0.0
var _invuln_timer: float = 0.0
var _shape: CollisionShape2D
var _sprite: Texture2D
var _orbital_sprite: Texture2D
var _drone_sprite: Texture2D
var _shield_hp := 0
var _regen_timer := 0.0
var _orbital_timer := 0.0
var _orbital_angle := 0.0
var _drone_angle := 0.0
var _animation_time := 0.0

func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 2 | 4 | 8
	_sprite = GameSprites.get_sprite(_class_sprite_id())
	_orbital_sprite = GameSprites.get_sprite("orbital")
	_drone_sprite = GameSprites.get_sprite("drone")

	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape.shape = circle
	add_child(_shape)

	camera = ShakeCamera.new()
	camera.name = "Camera"
	add_child(camera)
	camera.make_current()

	hp_changed.emit(hp, max_hp)

func apply_class_preset(class_id: String, unlocked_achievements: Dictionary = {}) -> void:
	SaveData.ensure()
	_class_id = class_id
	_sprite = GameSprites.get_sprite(_class_sprite_id())
	var data := CLASSES_SCRIPT.get_class_by_id(class_id)
	max_hp = int(data.get("max_hp", 100))
	hp = max_hp
	move_speed = float(data.get("speed", 230.0))
	fire_interval = float(data.get("fire_interval", 0.35))
	bullet_damage = int(data.get("damage", 15))
	magnet_radius = float(data.get("magnet_radius", 110.0))

	max_hp += SaveData.get_upgrade_level("max_hp") * 10
	hp = max_hp
	bullet_damage += SaveData.get_upgrade_level("start_damage") * 2
	move_speed += SaveData.get_upgrade_level("start_speed") * 8.0
	magnet_radius += SaveData.get_upgrade_level("start_magnet") * 20.0
	shell_color = data.get("color", Color(0.28, 0.82, 0.95, 1.0))

	if bool(unlocked_achievements.get("boss_slayer", false)):
		shell_color = Color(1.0, 0.78, 0.22, 1.0)
	elif bool(unlocked_achievements.get("survive_5m", false)):
		shell_color = Color(0.58, 0.38, 0.98, 1.0)

	hp_changed.emit(hp, max_hp)
	queue_redraw()


func _class_sprite_id() -> String:
	match _class_id:
		"rhino":
			return "player_rhino"
		"gunner":
			return "player_gunner"
	return "player_scout"


func set_joystick_direction(dir: Vector2) -> void:
	joystick_dir = dir


func shake_camera(amount: float) -> void:
	if camera != null and camera.has_method("shake"):
		camera.shake(amount)

func apply_overload_buff(buff_type: String, duration: float) -> void:
	var safe_duration := maxf(0.5, duration)
	match buff_type:
		"fire_boost":
			overload_fire_timer = maxf(overload_fire_timer, safe_duration)
		"shield":
			overload_shield_timer = maxf(overload_shield_timer, safe_duration)
			_overload_shield_hp = OVERLOAD_SHIELD_CAPACITY
	queue_redraw()

func activate_class_ability() -> String:
	if ability_cooldown_remaining > 0.0:
		return ""

	match _class_id:
		"scout":
			ability_cooldown_duration = 14.0
			ability_cooldown_remaining = ability_cooldown_duration
			var dash_dir := joystick_dir
			if dash_dir.length_squared() < 0.01:
				var nearest := _find_nearest_enemy()
				if nearest != null:
					dash_dir = global_position - nearest.global_position
				else:
					dash_dir = Vector2.UP.rotated(rotation)
			_dash_direction = dash_dir.normalized()
			if _dash_direction == Vector2.ZERO:
				_dash_direction = Vector2.UP
			_dash_timer = SCOUT_DASH_DURATION
			_invuln_timer = maxf(_invuln_timer, 0.55)
			collision_mask = _normal_collision_mask & ~2
			return "scout"
		"rhino":
			ability_cooldown_duration = 17.0
			ability_cooldown_remaining = ability_cooldown_duration
			return "rhino"
		"gunner":
			ability_cooldown_duration = 20.0
			ability_cooldown_remaining = ability_cooldown_duration
			_overdrive_timer = GUNNER_OVERDRIVE_DURATION
			return "gunner"
	return ""

func apply_upgrade(id: String) -> void:
	match id:
		"fire_rate":
			fire_interval = maxf(0.11, fire_interval * 0.86)
		"move_speed":
			move_speed = minf(420.0, move_speed + 26.0)
		"bullet_damage":
			bullet_damage += 6
		"heal":
			hp = mini(max_hp, hp + int(round(float(max_hp) * 0.35)))
			hp_changed.emit(hp, max_hp)
		"multishot":
			multishot = mini(3, multishot + 1)
		"pierce":
			pierce = mini(3, pierce + 1)
		"magnet":
			magnet_radius = minf(340.0, magnet_radius + 45.0)
		"ricochet":
			ricochet = mini(3, ricochet + 1)
		"shield":
			shield = mini(3, shield + 1)
			_shield_hp = shield * 15
		"regen":
			regen = mini(3, regen + 1)
		"orbitals":
			orbitals = mini(3, orbitals + 1)
			orbital_damage += 3
		"crit_chance":
			crit_chance = mini(5, crit_chance + 1)
		"chain_lightning":
			chain_lightning = mini(3, chain_lightning + 1)
		"toxic_spores":
			toxic_spores = mini(3, toxic_spores + 1)
		"explosive_rounds":
			explosive_rounds = mini(3, explosive_rounds + 1)
		"battle_drone":
			battle_drone = mini(3, battle_drone + 1)
		"frost_rounds":
			frost_rounds = mini(3, frost_rounds + 1)
		"vampiric_rounds":
			vampiric_rounds = mini(3, vampiric_rounds + 1)
		"executioner":
			executioner = mini(3, executioner + 1)
		"shockwave":
			shockwave = mini(3, shockwave + 1)
		"reinforced_shell":
			reinforced_shell = mini(3, reinforced_shell + 1)
		"homing_rounds":
			homing_rounds = mini(3, homing_rounds + 1)
		"quantum_crystals":
			quantum_crystals = mini(3, quantum_crystals + 1)
		"thorns":
			thorns = mini(3, thorns + 1)
		"second_wind":
			second_wind = mini(3, second_wind + 1)

func _physics_process(delta: float) -> void:
	_animation_time += delta
	ability_cooldown_remaining = maxf(0.0, ability_cooldown_remaining - delta)
	_overdrive_timer = maxf(0.0, _overdrive_timer - delta)

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	if overload_fire_timer > 0.0:
		overload_fire_timer = maxf(0.0, overload_fire_timer - delta)
	if overload_shield_timer > 0.0:
		overload_shield_timer = maxf(0.0, overload_shield_timer - delta)
		if overload_shield_timer <= 0.0:
			_overload_shield_hp = 0

	if regen > 0:
		_regen_timer -= delta
		if _regen_timer <= 0.0:
			_regen_timer = 1.0
			hp = mini(max_hp, hp + regen)
			if synergy_vital_aegis:
				_shield_hp = mini(shield * 15, _shield_hp + regen)
			hp_changed.emit(hp, max_hp)

	_orbital_angle += delta * 1.8
	_drone_angle += delta * 2.4
	if orbitals > 0:
		_orbital_timer -= delta
		if _orbital_timer <= 0.0:
			_orbital_timer = 0.55
			for node in get_tree().get_nodes_in_group("enemies"):
				if node == null or not is_instance_valid(node) or not (node is Node2D):
					continue
				var enemy_2d := node as Node2D
				if enemy_2d.has_method("is_dead") and enemy_2d.is_dead():
					continue
				if global_position.distance_to(enemy_2d.global_position) <= 82.0:
					if enemy_2d.has_method("take_damage"):
						var orbital_damage_final := orbital_damage
						if synergy_star_crit and randf() < float(crit_chance) * 0.04:
							orbital_damage_final *= 2
						enemy_2d.take_damage(orbital_damage_final)

	var input_vec := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if input_vec == Vector2.ZERO and joystick_dir != Vector2.ZERO:
		input_vec = joystick_dir

	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()

	var dashing := _dash_timer > 0.0
	if dashing:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		velocity = _dash_direction * SCOUT_DASH_SPEED
	else:
		collision_mask = _normal_collision_mask
		velocity = input_vec * move_speed
	move_and_slide()
	_clamp_to_arena()

	_fire_timer -= delta
	var nearest := _find_nearest_enemy()
	if nearest != null:
		var aim_dir := (nearest.global_position - global_position).normalized()
		if aim_dir != Vector2.ZERO:
			rotation = aim_dir.angle() + PI * 0.5
		if _fire_timer <= 0.0:
			_fire_timer = fire_interval
			if overload_fire_timer > 0.0:
				_fire_timer *= OVERLOAD_FIRE_SCALE
			if _overdrive_timer > 0.0:
				_fire_timer *= GUNNER_OVERDRIVE_FIRE_SCALE
			shoot_requested.emit(global_position + aim_dir * (radius + 6.0), aim_dir)
	elif input_vec != Vector2.ZERO:
		rotation = input_vec.angle() + PI * 0.5

	queue_redraw()

func _clamp_to_arena() -> void:
	var limit := float(ARENA_SCRIPT.HALF) - radius
	if limit < 0.0:
		limit = 0.0
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.y = clampf(global_position.y, -limit, limit)


func get_battle_drone_position(index: int) -> Vector2:
	if battle_drone <= 0:
		return global_position
	var angle := _drone_angle + TAU * float(index) / float(battle_drone)
	return global_position + Vector2.from_angle(angle) * 58.0

func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = INF
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == null or not is_instance_valid(node) or not (node is Node2D):
			continue
		var enemy_2d := node as Node2D
		if enemy_2d.has_method("is_dead") and enemy_2d.is_dead():
			continue
		var d_sq := global_position.distance_squared_to(enemy_2d.global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = enemy_2d
	return best

func take_damage(amount: int) -> void:
	if _invuln_timer > 0.0 or amount <= 0 or hp <= 0:
		return
	var mitigated_damage := maxi(1, int(round(float(amount) * (1.0 - 0.08 * reinforced_shell))))
	var remaining := mitigated_damage
	if _overload_shield_hp > 0:
		var overload_absorbed := mini(_overload_shield_hp, remaining)
		_overload_shield_hp -= overload_absorbed
		remaining -= overload_absorbed
	if _shield_hp > 0:
		var absorbed := mini(_shield_hp, remaining)
		_shield_hp -= absorbed
		remaining -= absorbed
	hp = maxi(0, hp - remaining)
	if remaining > 0 and thorns > 0:
		var reflected_damage := maxi(1, int(round(float(remaining) * 0.12 * thorns)))
		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			var enemy := node as Node2D
			if global_position.distance_squared_to(enemy.global_position) > 100.0 * 100.0:
				continue
			if enemy.has_method("is_dead") and enemy.is_dead():
				continue
			if enemy.has_method("take_damage"):
				enemy.take_damage(reflected_damage)
	_invuln_timer = 0.55
	hp_changed.emit(hp, max_hp)
	hurt.emit(amount)
	if hp <= 0:
		died.emit(global_position, 0)


func try_second_wind() -> bool:
	if second_wind <= 0 or second_wind_used:
		return false
	second_wind_used = true
	var restore_ratio := 0.20 + 0.12 * float(second_wind)
	hp = maxi(1, int(round(float(max_hp) * restore_ratio)))
	_invuln_timer = maxf(_invuln_timer, 2.5)
	hp_changed.emit(hp, max_hp)
	return true


func heal(amount: int) -> int:
	if amount <= 0 or hp <= 0:
		return 0
	var previous_hp := hp
	hp = mini(max_hp, hp + amount)
	if hp != previous_hp:
		hp_changed.emit(hp, max_hp)
	return hp - previous_hp


func _draw() -> void:
	var body := shell_color
	if _invuln_timer > 0.0 and int(_invuln_timer * 20.0) % 2 == 0:
		body.a = 0.45

	if _sprite != null:
		var movement_ratio := clampf(velocity.length() / maxf(move_speed, 1.0), 0.0, 1.0)
		var step := sin(_animation_time * 12.0) * movement_ratio
		var sprite_scale := 1.0 + sin(_animation_time * 2.4) * 0.02 + step * 0.035
		var sprite_size := radius * 2.8 * sprite_scale
		var sprite_offset := Vector2(0.0, step * radius * 0.08)
		draw_texture_rect(
			_sprite,
			Rect2(
				Vector2(-sprite_size * 0.5, -sprite_size * 0.5) + sprite_offset,
				Vector2.ONE * sprite_size
			),
			false,
			body
		)
	else:
		draw_circle(Vector2.ZERO, radius, body)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color.WHITE, 2.5)
		draw_line(Vector2.ZERO, Vector2(0.0, -radius - 6.0), Color(1.0, 0.95, 0.6, 0.95), 3.5)
	if _shield_hp > 0:
		draw_arc(Vector2.ZERO, radius + 10.0, 0.0, TAU, 32, Color(0.45, 0.78, 1.0, 0.75), 4.0)
	if _overload_shield_hp > 0:
		draw_arc(Vector2.ZERO, radius + 15.0, 0.0, TAU, 32, Color(0.55, 0.98, 1.0, 0.9), 4.5)
	if overload_fire_timer > 0.0:
		draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 32, Color(1.0, 0.62, 0.18, 0.55), 3.0)
	for i in orbitals:
		var angle := _orbital_angle + TAU * float(i) / float(orbitals)
		var pos := Vector2.from_angle(angle) * 76.0
		if _orbital_sprite != null:
			draw_texture_rect(
				_orbital_sprite,
				Rect2(pos - Vector2.ONE * 12.0, Vector2.ONE * 24.0),
				false
			)
		else:
			draw_circle(pos, 8.0, Color(0.75, 0.95, 1.0, 0.95))
	for i in battle_drone:
		var angle := _drone_angle + TAU * float(i) / float(battle_drone)
		var pos := Vector2.from_angle(angle) * 58.0
		draw_line(Vector2.ZERO, pos, Color(0.35, 0.88, 1.0, 0.35), 2.0)
		if _drone_sprite != null:
			draw_texture_rect(
				_drone_sprite,
				Rect2(pos - Vector2.ONE * 12.0, Vector2.ONE * 24.0),
				false
			)
		else:
			draw_circle(pos, 7.0, Color(0.2, 0.76, 0.95, 1.0))
			draw_arc(pos, 8.0, 0.0, TAU, 16, Color(0.85, 0.98, 1.0), 1.5)
