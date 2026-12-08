extends CharacterBody2D

signal died(pos: Vector2, xp: int)
signal damaged(current_hp: int, max_hp: int, kind: int)
signal acid_shot_requested(origin: Vector2, direction: Vector2, damage: int, is_boss: bool)
signal boss_defeated(pos: Vector2, xp: int)

enum Kind {
	NORMAL,
	FAST,
	TANK,
	SHOOTER,
	ARMORED,
	BOSS
}

enum BossRole {
	RUSHER,
	SPITTER,
	HUNTER,
	GUARDIAN
}

enum TelegraphState {
	NONE,
	AIMING_ACID,
	CHARGING_DASH
}

const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Balance = preload("res://scripts/balance.gd")
const GameSprites = preload("res://scripts/game_sprites.gd")
const POISON_TICK_INTERVAL := 0.8

var kind: int = Kind.NORMAL
var max_hp: int = 30
var hp: int = 30
var armor_reduction: float = 0.0
var move_speed: float = 110.0
var contact_damage: int = 12
var xp_value: int = 10
var radius: float = 18.0
var attack_cooldown: float = 1.6
var preferred_range: float = 280.0

var target: Node2D = null
var _attack_timer: float = 0.0
var _is_dead: bool = false
var _hit_flash: float = 0.0
var _shape: CollisionShape2D
var _sprite: Texture2D
var _poison_sprite: Texture2D
var _slow_sprite: Texture2D

var _telegraph_state: int = TelegraphState.NONE
var _telegraph_timer: float = 0.0
var _telegraph_duration: float = 0.45
var _telegraph_dir: Vector2 = Vector2.DOWN
var _dash_timer: float = 0.0
var _dash_velocity: Vector2 = Vector2.ZERO
var _stun_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _poison_duration := 0.0
var _poison_tick_timer := 0.0
var _poison_damage := 0
var _slow_duration := 0.0
var _slow_multiplier := 1.0
var _animation_time := 0.0
var _animation_phase := 0.0
var _boss_pattern_index: int = 0
var boss_role: int = BossRole.RUSHER
var boss_phase: int = 1

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	_poison_sprite = GameSprites.get_sprite("status_poison")
	_slow_sprite = GameSprites.get_sprite("status_slow")
	_animation_phase = fposmod(float(get_instance_id()) * 0.618, TAU)

	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape.shape = circle
	add_child(_shape)

	apply_kind_preset(kind)

func apply_kind_preset(enemy_kind: int, elapsed_seconds: float = 0.0) -> void:
	SaveData.ensure()
	kind = enemy_kind
	var minutes := maxf(0.0, elapsed_seconds / 60.0)
	var hp_scale := Balance.get_enemy_hp_scale(minutes)
	var difficulty := SaveData.get_difficulty_multipliers()

	match kind:
		Kind.FAST:
			radius = 14.0
			move_speed = 185.0
			max_hp = maxi(1, int(round(20.0 * hp_scale)))
			armor_reduction = 0.0
			contact_damage = 10
			xp_value = 12
			attack_cooldown = 1.1
			preferred_range = 0.0
		Kind.TANK:
			radius = 26.0
			move_speed = 68.0
			max_hp = maxi(1, int(round(95.0 * hp_scale)))
			armor_reduction = 0.15
			contact_damage = 24
			xp_value = 28
			attack_cooldown = 2.6
			preferred_range = 0.0
		Kind.SHOOTER:
			radius = 17.0
			move_speed = 95.0
			max_hp = maxi(1, int(round(35.0 * hp_scale)))
			armor_reduction = 0.05
			contact_damage = 11
			xp_value = 18
			attack_cooldown = 2.2
			preferred_range = 290.0
		Kind.ARMORED:
			radius = 22.0
			move_speed = 82.0
			max_hp = maxi(1, int(round(75.0 * hp_scale)))
			armor_reduction = 0.35
			contact_damage = 20
			xp_value = 25
			attack_cooldown = 1.5
			preferred_range = 0.0
		Kind.BOSS:
			add_to_group("bosses")
			radius = 44.0
			move_speed = 76.0
			var boss_tier := maxf(1.0, floorf(minutes / 2.0))
			max_hp = maxi(450, int(round(520.0 * boss_tier * (1.0 + minutes * 0.12))))
			armor_reduction = 0.25
			contact_damage = 32
			xp_value = 140
			attack_cooldown = 2.4
			preferred_range = 240.0
			match int(floor(minutes / 2.0)) % 4:
				1:
					boss_role = BossRole.RUSHER
					move_speed = 92.0
					armor_reduction = 0.18
				2:
					boss_role = BossRole.SPITTER
					preferred_range = 330.0
					armor_reduction = 0.20
				3:
					boss_role = BossRole.HUNTER
					move_speed = 110.0
					attack_cooldown = 1.9
				_:
					boss_role = BossRole.GUARDIAN
					armor_reduction = 0.38
					radius = 48.0
		_:
			kind = Kind.NORMAL
			radius = 18.0
			move_speed = 115.0
			max_hp = maxi(1, int(round(32.0 * hp_scale)))
			armor_reduction = 0.05
			contact_damage = 12
			xp_value = 10
			attack_cooldown = 1.4
			preferred_range = 0.0

	max_hp = maxi(1, int(round(float(max_hp) * float(difficulty["hp"]))))
	contact_damage = maxi(1, int(round(float(contact_damage) * float(difficulty["damage"]))))

	hp = max_hp
	_attack_timer = randf_range(0.5, attack_cooldown)
	if _shape != null and _shape.shape is CircleShape2D:
		(_shape.shape as CircleShape2D).radius = radius
	_sprite = GameSprites.get_sprite(_sprite_id_for_kind())
	queue_redraw()


func _sprite_id_for_kind() -> String:
	match kind:
		Kind.FAST:
			return "enemy_fast"
		Kind.TANK:
			return "enemy_tank"
		Kind.SHOOTER:
			return "enemy_shooter"
		Kind.ARMORED:
			return "enemy_armored"
		Kind.BOSS:
			match boss_role:
				BossRole.RUSHER:
					return "boss_rusher"
				BossRole.SPITTER:
					return "boss_spitter"
				BossRole.HUNTER:
					return "boss_hunter"
				BossRole.GUARDIAN:
					return "boss_guardian"
			return "enemy_boss"
	return "enemy_normal"


func is_dead() -> bool:
	return _is_dead


func get_boss_sprite() -> Texture2D:
	if kind != Kind.BOSS:
		return null
	return _sprite


func set_target(new_target: Node2D) -> void:
	target = new_target


func get_boss_role_key() -> String:
	if kind != Kind.BOSS:
		return ""
	match boss_role:
		BossRole.RUSHER:
			return "boss_rusher"
		BossRole.SPITTER:
			return "boss_spitter"
		BossRole.HUNTER:
			return "boss_hunter"
		BossRole.GUARDIAN:
			return "boss_guardian"
	return "boss"


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_animation_time += delta

	if _slow_duration > 0.0:
		_slow_duration = maxf(0.0, _slow_duration - delta)
		if _slow_duration <= 0.0:
			_slow_multiplier = 1.0

	if _poison_duration > 0.0:
		_poison_duration = maxf(0.0, _poison_duration - delta)
		_poison_tick_timer -= delta
		if _poison_duration > 0.0 and _poison_tick_timer <= 0.0:
			_poison_tick_timer = POISON_TICK_INTERVAL
			take_damage(_poison_damage)
			if _is_dead:
				return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.0)

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		velocity = _knockback_velocity
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
		move_and_slide()
		_clamp_to_arena()
		queue_redraw()
		return

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_velocity
		move_and_slide()
		_clamp_to_arena()
		queue_redraw()
		return

	if _telegraph_state != TelegraphState.NONE:
		_telegraph_timer -= delta
		velocity = Vector2.ZERO
		if _telegraph_dir != Vector2.ZERO:
			rotation = _telegraph_dir.angle() + PI * 0.5
		if _telegraph_timer <= 0.0:
			_execute_telegraphed_attack()
		queue_redraw()
		return

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)

	var desired_vel := Vector2.ZERO
	if target != null and is_instance_valid(target):
		var to_target := target.global_position - global_position
		var dist := to_target.length()
		var dir := to_target.normalized()

		if kind == Kind.SHOOTER and preferred_range > 0.0:
			if dist > preferred_range + 45.0:
				desired_vel = dir * move_speed
			elif dist < preferred_range - 55.0:
				desired_vel = -dir * (move_speed * 0.85)
			else:
				var strafe := Vector2(-dir.y, dir.x)
				desired_vel = strafe * (move_speed * 0.55)

			if _attack_timer <= 0.0 and dist <= 460.0:
				_start_telegraph(TelegraphState.AIMING_ACID, dir, 0.42)
		elif kind == Kind.TANK:
			desired_vel = dir * move_speed
			if _attack_timer <= 0.0 and dist > 90.0 and dist < 340.0:
				_start_telegraph(TelegraphState.CHARGING_DASH, dir, 0.48)
		elif kind == Kind.BOSS:
			desired_vel = dir * move_speed
			if _attack_timer <= 0.0:
				var pattern := _boss_pattern_index % 3
				if pattern == 0:
					_start_telegraph(TelegraphState.CHARGING_DASH, dir, 0.52)
				elif pattern == 1:
					_start_telegraph(TelegraphState.AIMING_ACID, dir, 0.48)
				else:
					match boss_role:
						BossRole.SPITTER:
							_start_telegraph(TelegraphState.AIMING_ACID, dir, 0.38)
						BossRole.HUNTER:
							_start_telegraph(TelegraphState.CHARGING_DASH, dir, 0.36)
						BossRole.GUARDIAN:
							_start_telegraph(TelegraphState.AIMING_ACID, dir, 0.58)
						_:
							_start_telegraph(TelegraphState.AIMING_ACID, dir, 0.62)
				_boss_pattern_index += 1
		else:
			desired_vel = dir * move_speed

		if dist > 0.001:
			rotation = dir.angle() + PI * 0.5

	velocity = desired_vel * _slow_multiplier
	move_and_slide()
	_clamp_to_arena()
	queue_redraw()

func _start_telegraph(state: int, dir: Vector2, duration: float) -> void:
	_telegraph_state = state
	_telegraph_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	_telegraph_duration = maxf(0.15, duration)
	_telegraph_timer = _telegraph_duration

func _execute_telegraphed_attack() -> void:
	var executed_state := _telegraph_state
	_telegraph_state = TelegraphState.NONE
	_attack_timer = attack_cooldown

	if executed_state == TelegraphState.AIMING_ACID:
		if kind == Kind.BOSS:
			var spread_angles: Array[float] = [-0.36, -0.18, 0.0, 0.18, 0.36]
			if _boss_pattern_index % 3 == 0:
				spread_angles = [-0.48, -0.24, 0.0, 0.24, 0.48]
			for angle_offset in spread_angles:
				var shot_dir := _telegraph_dir.rotated(angle_offset)
				acid_shot_requested.emit(global_position + shot_dir * (radius + 6.0), shot_dir, 20, true)
		else:
			acid_shot_requested.emit(global_position + _telegraph_dir * (radius + 4.0), _telegraph_dir, 14, false)

	elif executed_state == TelegraphState.CHARGING_DASH:
		var dash_speed := 460.0 if kind == Kind.BOSS else 380.0
		_dash_velocity = _telegraph_dir * dash_speed
		_dash_timer = 0.32 if kind == Kind.BOSS else 0.24

func _clamp_to_arena() -> void:
	var limit := float(ARENA_SCRIPT.HALF) - radius
	if limit < 0.0:
		limit = 0.0
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.y = clampf(global_position.y, -limit, limit)

func take_damage(raw_damage: int) -> void:
	if _is_dead or raw_damage <= 0:
		return

	var mitigated := float(raw_damage) * (1.0 - clampf(armor_reduction, 0.0, 0.75))
	var final_damage := maxi(1, int(round(mitigated)))
	hp = maxi(0, hp - final_damage)
	_hit_flash = 1.0
	damaged.emit(hp, max_hp, kind)

	if kind == Kind.BOSS:
		var hp_ratio := float(hp) / float(max_hp)
		if hp_ratio <= 0.33:
			boss_phase = 3
			move_speed = maxf(move_speed, 118.0)
			attack_cooldown = minf(attack_cooldown, 1.45)
		elif hp_ratio <= 0.66:
			boss_phase = 2
			move_speed = maxf(move_speed, 98.0)
			attack_cooldown = minf(attack_cooldown, 1.85)

	if hp <= 0:
		_is_dead = true
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
		remove_from_group("enemies")
		remove_from_group("bosses")
		if _shape != null:
			_shape.set_deferred("disabled", true)
		if kind == Kind.BOSS:
			boss_defeated.emit(global_position, xp_value)
		died.emit(global_position, xp_value)
		var death_tween := create_tween()
		death_tween.set_parallel(true)
		death_tween.tween_property(self, "scale", Vector2(0.0, 0.0), 0.2).set_trans(
			Tween.TRANS_QUAD
		).set_ease(Tween.EASE_IN)
		death_tween.tween_property(self, "modulate:a", 0.0, 0.2)
		death_tween.chain().tween_callback(queue_free)


func apply_poison(damage_per_tick: int, duration: float) -> void:
	if _is_dead or damage_per_tick <= 0 or duration <= 0.0:
		return
	if _poison_duration <= 0.0:
		_poison_tick_timer = POISON_TICK_INTERVAL
	_poison_damage = maxi(_poison_damage, damage_per_tick)
	_poison_duration = maxf(_poison_duration, duration)
	queue_redraw()


func apply_slow(speed_multiplier: float, duration: float) -> void:
	if _is_dead or duration <= 0.0:
		return
	_slow_multiplier = minf(_slow_multiplier, clampf(speed_multiplier, 0.2, 1.0))
	_slow_duration = maxf(_slow_duration, duration)
	queue_redraw()


func apply_knockback(source_position: Vector2, strength: float, stun_duration: float) -> void:
	if _is_dead:
		return
	var direction := global_position - source_position
	if direction.length_squared() < 0.001:
		direction = Vector2.UP
	if kind == Kind.BOSS:
		strength *= 0.25
		stun_duration *= 0.35
	_dash_timer = 0.0
	_dash_velocity = Vector2.ZERO
	_telegraph_state = TelegraphState.NONE
	_telegraph_timer = 0.0
	_attack_timer = maxf(_attack_timer, stun_duration)
	_stun_timer = maxf(_stun_timer, stun_duration)
	_knockback_velocity = direction.normalized() * strength

func can_attack() -> bool:
	return not _is_dead and _attack_timer <= 0.0 and _telegraph_state == TelegraphState.NONE

func trigger_attack_cooldown(custom_cd: float = -1.0) -> void:
	_attack_timer = custom_cd if custom_cd > 0.0 else attack_cooldown

func _draw() -> void:
	if _telegraph_state != TelegraphState.NONE and _telegraph_duration > 0.0:
		var progress := 1.0 - clampf(_telegraph_timer / _telegraph_duration, 0.0, 1.0)
		var local_dir := _telegraph_dir.rotated(-rotation)
		if _telegraph_state == TelegraphState.AIMING_ACID:
			var line_len := 340.0 if kind == Kind.BOSS else 280.0
			var warn_col := Color(0.95, 0.25, 0.95, 0.35 + progress * 0.5) if kind == Kind.BOSS else Color(0.35, 1.0, 0.45, 0.35 + progress * 0.5)
			draw_line(Vector2.ZERO, local_dir * line_len, warn_col, 2.0 + progress * 2.5)
			if kind == Kind.BOSS:
				draw_line(Vector2.ZERO, local_dir.rotated(-0.28) * (line_len * 0.85), warn_col, 1.5)
				draw_line(Vector2.ZERO, local_dir.rotated(0.28) * (line_len * 0.85), warn_col, 1.5)
		elif _telegraph_state == TelegraphState.CHARGING_DASH:
			var dash_len := 175.0 if kind == Kind.BOSS else 120.0
			var dash_col := Color(1.0, 0.3, 0.2, 0.28 + progress * 0.48)
			draw_line(Vector2.ZERO, local_dir * dash_len, dash_col, radius * 1.35)
			draw_arc(Vector2.ZERO, radius + 8.0 + progress * 8.0, 0.0, TAU, 24, Color(1.0, 0.45, 0.25, 0.8), 2.5)

	if _sprite != null:
		var movement_ratio := clampf(velocity.length() / maxf(move_speed, 1.0), 0.0, 1.0)
		var step := sin(_animation_time * 12.0 + _animation_phase) * movement_ratio
		var sprite_scale := (
			1.0
			+ sin(_animation_time * 2.2 + _animation_phase) * 0.018
			+ step * 0.03
		)
		var sprite_size := Vector2(radius * 3.0, radius * 2.55) * sprite_scale
		var sprite_offset := Vector2(0.0, step * radius * 0.08)
		var flash_color := Color.WHITE.lerp(Color(1.0, 0.68, 0.68), _hit_flash * 0.75)
		draw_texture_rect(
			_sprite,
			Rect2(
				Vector2(-sprite_size.x * 0.5, -sprite_size.y * 0.5) + sprite_offset,
				sprite_size
			),
			false,
			flash_color
		)

	if max_hp > 0 and hp < max_hp:
		var bar_w := radius * 2.0
		var bar_h := 6.0 if kind == Kind.BOSS else 4.0
		var sprite_height := radius * 2.55
		var bar_pos := Vector2(-bar_w * 0.5, -sprite_height * 0.5 - 8.0)
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.1, 0.1, 0.12, 0.85))
		var fill_col := Color(1.0, 0.75, 0.15, 1.0) if kind == Kind.BOSS else Color(0.95, 0.25, 0.25, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)
	if _poison_duration > 0.0:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 28, Color(0.52, 1.0, 0.28, 0.9), 3.0)
		if _poison_sprite != null:
			_draw_status_icon(
				_poison_sprite,
				Vector2(-radius * 1.1, radius * 0.8),
				Color(0.42, 0.95, 0.32, 0.95)
			)
	if _slow_duration > 0.0:
		draw_arc(Vector2.ZERO, radius + 9.0, -PI * 0.75, PI * 0.75, 24, Color(0.38, 0.82, 1.0, 0.85), 2.5)
		if _slow_sprite != null:
			_draw_status_icon(
				_slow_sprite,
				Vector2(radius * 0.65, radius * 1.1),
				Color(0.55, 0.9, 1.0, 0.95)
			)


func _draw_status_icon(sprite: Texture2D, center: Vector2, tint: Color) -> void:
	var icon_size := clampf(radius * 0.75, 18.0, 30.0)
	draw_circle(center, icon_size * 0.58, Color(0.035, 0.07, 0.09, 0.88))
	var rect := Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size)
	draw_texture_rect(sprite, rect, false, tint)
