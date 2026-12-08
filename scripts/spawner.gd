extends Node

signal enemy_spawned(enemy_node: Node)
signal boss_spawned(boss_node: Node)
signal hazard_spawn_requested(player_pos: Vector2, minutes: float)
signal swarm_wave_triggered(minutes: float)
signal enemy_killed(pos: Vector2, xp: int)
signal acid_shot_requested(origin: Vector2, direction: Vector2, damage: int, is_boss: bool)

const ENEMY_SCRIPT = preload("res://scripts/enemy.gd")
const ARENA_SCRIPT = preload("res://scripts/arena.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Balance = preload("res://scripts/balance.gd")

@export var base_interval: float = Balance.SPAWN_BASE_INTERVAL
@export var min_interval: float = Balance.SPAWN_MIN_INTERVAL
@export var boss_interval_minutes: float = Balance.BOSS_INTERVAL_MINUTES
@export var hazard_interval_seconds: float = Balance.HAZARD_INTERVAL_SECONDS
@export var max_active_enemies: int = 48

var elapsed: float = 0.0
var is_running: bool = true
var enemy_speed_scale: float = 1.0
var spawn_interval_scale: float = 1.0

var _enemies_root: Node2D = null
var _target: Node2D = null
var _spawn_timer: float = 0.8
var _hazard_timer: float = 18.0
var _swarm_timer: float = 45.0
var _next_boss_minute: float = 2.0

func setup(enemies_container: Node2D, player_target: Node2D) -> void:
	SaveData.ensure()
	_enemies_root = enemies_container
	_target = player_target
	match SaveData.quality:
		"low":
			max_active_enemies = 32
		"high":
			max_active_enemies = 64
		_:
			max_active_enemies = 48
	elapsed = 0.0
	_spawn_timer = 0.6
	_hazard_timer = minf(16.0, hazard_interval_seconds * 0.6)
	_swarm_timer = 45.0
	_next_boss_minute = boss_interval_minutes
	is_running = true

func _process(delta: float) -> void:
	if not is_running or _enemies_root == null or not is_instance_valid(_enemies_root):
		return

	elapsed += delta
	var minutes := elapsed / 60.0

	# Босс каждые 2 минуты забега
	if minutes >= _next_boss_minute:
		_next_boss_minute += boss_interval_minutes
		if get_tree().get_nodes_in_group("bosses").is_empty():
			spawn_boss()

	# Спавн опасных зон на арене
	_hazard_timer -= delta
	if _hazard_timer <= 0.0:
		_hazard_timer = maxf(16.0, hazard_interval_seconds - minutes * 1.5)
		var p_pos := _target.global_position if (_target != null and is_instance_valid(_target)) else Vector2.ZERO
		hazard_spawn_requested.emit(p_pos, minutes)

	# Роевая вспышка быстрых жуков после 2.5 минут
	if minutes >= 2.5:
		_swarm_timer -= delta
		if _swarm_timer <= 0.0:
			_swarm_timer = 38.0
			_spawn_swarm_burst(minutes)
			swarm_wave_triggered.emit(minutes)

	# Основной цикл спавна волн с ростом темпа по минутам
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var current_interval := Balance.get_spawn_interval(minutes)
		current_interval *= float(SaveData.get_difficulty_multipliers()["spawn"])
		current_interval *= spawn_interval_scale
		_spawn_timer = current_interval

		var active_count := get_tree().get_nodes_in_group("enemies").size()
		if active_count < max_active_enemies:
			var batch_size := Balance.get_spawn_batch(minutes)
			for _i in range(batch_size):
				if get_tree().get_nodes_in_group("enemies").size() >= max_active_enemies:
					break
				spawn_enemy(_pick_enemy_kind(minutes))

func _spawn_swarm_burst(minutes: float) -> void:
	var count := mini(7, 4 + int(floor((minutes - 2.5) * 1.5)))
	spawn_swarm_event(count)


func spawn_swarm_event(count: int = 5) -> void:
	for _i in range(maxi(0, count)):
		if get_tree().get_nodes_in_group("enemies").size() >= max_active_enemies:
			break
		var fast_enemy := _create_enemy_instance(ENEMY_SCRIPT.Kind.FAST)
		if fast_enemy != null and "move_speed" in fast_enemy:
			fast_enemy.move_speed *= 1.15

func spawn_boss() -> Node:
	var boss := _create_enemy_instance(ENEMY_SCRIPT.Kind.BOSS)
	if boss != null:
		boss_spawned.emit(boss)
	return boss

func spawn_enemy(enemy_kind: int) -> Node:
	return _create_enemy_instance(enemy_kind)

func _create_enemy_instance(enemy_kind: int) -> Node:
	if _enemies_root == null or not is_instance_valid(_enemies_root):
		return null

	var enemy := ENEMY_SCRIPT.new()
	enemy.global_position = _pick_spawn_position()
	_enemies_root.add_child(enemy)
	enemy.apply_kind_preset(enemy_kind, elapsed)
	enemy.move_speed *= enemy_speed_scale
	if _target != null and is_instance_valid(_target):
		enemy.set_target(_target)
	enemy.died.connect(_on_enemy_died)
	enemy.acid_shot_requested.connect(_on_acid_shot_requested)

	enemy_spawned.emit(enemy)
	return enemy


func _on_enemy_died(pos: Vector2, xp: int) -> void:
	enemy_killed.emit(pos, xp)


func _on_acid_shot_requested(origin: Vector2, direction: Vector2, damage: int, is_boss: bool) -> void:
	acid_shot_requested.emit(origin, direction, damage, is_boss)

func _pick_enemy_kind(minutes: float) -> int:
	var roll := randf()

	if minutes < 0.5:
		return ENEMY_SCRIPT.Kind.NORMAL if roll < 0.80 else ENEMY_SCRIPT.Kind.FAST

	if minutes < 1.0:
		if roll < 0.52:
			return ENEMY_SCRIPT.Kind.NORMAL
		elif roll < 0.82:
			return ENEMY_SCRIPT.Kind.FAST
		else:
			return ENEMY_SCRIPT.Kind.SHOOTER

	if minutes < 2.0:
		if roll < 0.34:
			return ENEMY_SCRIPT.Kind.NORMAL
		elif roll < 0.58:
			return ENEMY_SCRIPT.Kind.FAST
		elif roll < 0.78:
			return ENEMY_SCRIPT.Kind.SHOOTER
		else:
			return ENEMY_SCRIPT.Kind.ARMORED

	if minutes < 3.5:
		if roll < 0.24:
			return ENEMY_SCRIPT.Kind.NORMAL
		elif roll < 0.46:
			return ENEMY_SCRIPT.Kind.FAST
		elif roll < 0.66:
			return ENEMY_SCRIPT.Kind.SHOOTER
		elif roll < 0.84:
			return ENEMY_SCRIPT.Kind.ARMORED
		else:
			return ENEMY_SCRIPT.Kind.TANK

	# Поздние минуты: больше панцирных, танков и стрелков
	if roll < 0.16:
		return ENEMY_SCRIPT.Kind.NORMAL
	elif roll < 0.36:
		return ENEMY_SCRIPT.Kind.FAST
	elif roll < 0.56:
		return ENEMY_SCRIPT.Kind.SHOOTER
	elif roll < 0.80:
		return ENEMY_SCRIPT.Kind.ARMORED
	else:
		return ENEMY_SCRIPT.Kind.TANK

func _pick_spawn_position() -> Vector2:
	var margin := 36.0
	var half := maxf(80.0, float(ARENA_SCRIPT.HALF) - margin)
	var player_pos := _target.global_position if (_target != null and is_instance_valid(_target)) else Vector2.ZERO

	for _attempt in range(10):
		var side := randi() % 4
		var pos := Vector2.ZERO
		match side:
			0:
				pos = Vector2(randf_range(-half, half), -half)
			1:
				pos = Vector2(randf_range(-half, half), half)
			2:
				pos = Vector2(-half, randf_range(-half, half))
			3:
				pos = Vector2(half, randf_range(-half, half))

		if pos.distance_to(player_pos) >= 240.0:
			return pos

	return Vector2(0.0, -half)
