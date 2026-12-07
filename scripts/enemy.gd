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

var _telegraph_state: int = TelegraphState.NONE
var _telegraph_timer: float = 0.0
var _telegraph_duration: float = 0.45
var _telegraph_dir: Vector2 = Vector2.DOWN
var _dash_timer: float = 0.0
var _dash_velocity: Vector2 = Vector2.ZERO
var _boss_pattern_index: int = 0
var boss_role: int = BossRole.RUSHER
var boss_phase: int = 1

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 1 | 2 | 4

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
	queue_redraw()

func is_dead() -> bool:
	return _is_dead

func set_target(new_target: Node2D) -> void:
	target = new_target

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.0)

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

	velocity = desired_vel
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
		if kind == Kind.BOSS:
			boss_defeated.emit(global_position, xp_value)
		died.emit(global_position, xp_value)
		queue_free()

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

	var body_color := Color(0.72, 0.24, 0.22, 1.0)
	var shell_accent := Color(0.95, 0.45, 0.35, 1.0)

	match kind:
		Kind.FAST:
			body_color = Color(0.88, 0.65, 0.14, 1.0)
			shell_accent = Color(1.0, 0.88, 0.35, 1.0)
		Kind.TANK:
			body_color = Color(0.38, 0.22, 0.52, 1.0)
			shell_accent = Color(0.68, 0.45, 0.92, 1.0)
		Kind.SHOOTER:
			body_color = Color(0.20, 0.66, 0.36, 1.0)
			shell_accent = Color(0.45, 0.95, 0.58, 1.0)
		Kind.ARMORED:
			body_color = Color(0.28, 0.36, 0.46, 1.0)
			shell_accent = Color(0.74, 0.84, 0.96, 1.0)
		Kind.BOSS:
			body_color = Color(0.55, 0.12, 0.28, 1.0)
			shell_accent = Color(1.0, 0.78, 0.24, 1.0)

	if _hit_flash > 0.0:
		body_color = body_color.lerp(Color.WHITE, _hit_flash * 0.75)

	var dark_color := body_color.darkened(0.42)

	# Legs and antennae keep every enemy recognizable as a beetle.
	for side in [-1.0, 1.0]:
		for i in 3:
			var leg_x := radius * (0.48 - 0.42 * i)
			draw_line(
				Vector2(leg_x, side * radius * 0.48),
				Vector2(leg_x - radius * 0.38, side * radius * (0.92 + i * 0.06)),
				dark_color,
				3.0 if kind != Kind.BOSS else 5.0
			)
		draw_line(
			Vector2(radius * 0.55, side * radius * 0.42),
			Vector2(radius * 1.05, side * radius * 0.82),
			dark_color,
			2.5
		)

	var body_points := PackedVector2Array()
	for i in 24:
		var angle := TAU * i / 24.0
		var body_width := radius * (1.18 if kind == Kind.BOSS else 1.08)
		var body_height := radius * (0.92 if kind == Kind.BOSS else 0.82)
		body_points.append(Vector2(cos(angle) * body_width, sin(angle) * body_height))
	draw_colored_polygon(body_points, body_color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, shell_accent, 3.5 if kind == Kind.BOSS else 2.5)
	draw_line(Vector2(-radius * 0.88, 0.0), Vector2(radius * 0.42, 0.0), dark_color, 2.5)

	# Head and two visible eyes.
	var head_pos := Vector2(radius * 0.92, 0.0)
	draw_circle(head_pos, radius * (0.52 if kind != Kind.BOSS else 0.58), dark_color)
	draw_circle(head_pos + Vector2(radius * 0.12, -radius * 0.25), radius * 0.13, Color.WHITE)
	draw_circle(head_pos + Vector2(radius * 0.12, radius * 0.25), radius * 0.13, Color.WHITE)

	if kind == Kind.ARMORED:
		draw_arc(Vector2.ZERO, radius * 0.68, -PI * 0.8, PI * 0.8, 16, Color(0.92, 0.96, 1.0, 0.9), 2.0)
	elif kind == Kind.BOSS:
		draw_arc(Vector2.ZERO, radius * 0.74, 0.0, TAU, 24, Color(1.0, 0.42, 0.32, 0.85), 2.5)
		draw_line(Vector2(-14.0, -radius * 0.75), Vector2(-22.0, -radius - 14.0), shell_accent, 4.0)
		draw_line(Vector2(14.0, -radius * 0.75), Vector2(22.0, -radius - 14.0), shell_accent, 4.0)

	if max_hp > 0 and hp < max_hp:
		var bar_w := radius * 2.0
		var bar_h := 6.0 if kind == Kind.BOSS else 4.0
		var bar_pos := Vector2(-bar_w * 0.5, -radius - 12.0)
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.1, 0.1, 0.12, 0.85))
		var fill_col := Color(1.0, 0.75, 0.15, 1.0) if kind == Kind.BOSS else Color(0.95, 0.25, 0.25, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)
