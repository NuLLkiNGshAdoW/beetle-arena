extends Node

const Arena = preload("res://scripts/arena.gd")
const Enemy = preload("res://scripts/enemy.gd")

signal enemy_killed(pos: Vector2, xp: int)

const MAX_ENEMIES := 160
const BASE_INTERVAL := 1.2
const MIN_INTERVAL := 0.3

var player: Node2D
var enemies_root: Node2D
var elapsed := 0.0
var active := true

var _timer := 0.5


func _process(delta: float) -> void:
	if not active or not is_instance_valid(player):
		return
	elapsed += delta
	_timer -= delta
	if _timer > 0.0:
		return

	var minutes := elapsed / 60.0
	# Чем больше минут, тем чаще спавн
	_timer = maxf(MIN_INTERVAL, BASE_INTERVAL / (1.0 + 0.35 * minutes))
	var batch := 1 + int(minutes / 1.5)
	for i in batch:
		if enemies_root.get_child_count() >= MAX_ENEMIES:
			break
		_spawn_one(minutes)


func _pick_kind(minutes: float) -> Enemy.Kind:
	var tank_chance := 0.0
	if minutes >= 1.2:
		tank_chance = clampf(0.04 + 0.025 * (minutes - 1.2), 0.04, 0.15)
	var spitter_chance := 0.0
	if minutes >= 0.8:
		spitter_chance = clampf(0.05 + 0.03 * (minutes - 0.8), 0.05, 0.18)
	var fast_chance := clampf(0.12 + 0.04 * minutes, 0.12, 0.35)
	var armored_chance := 0.0
	if minutes >= 1.5:
		armored_chance = clampf(0.04 + 0.02 * (minutes - 1.5), 0.04, 0.12)

	var roll := randf()
	if roll < tank_chance:
		return Enemy.Kind.TANK
	roll -= tank_chance
	if roll < armored_chance:
		return Enemy.Kind.ARMORED
	roll -= armored_chance
	if roll < spitter_chance:
		return Enemy.Kind.SPITTER
	roll -= spitter_chance
	if roll < fast_chance:
		return Enemy.Kind.FAST
	return Enemy.Kind.NORMAL


func _spawn_one(minutes: float) -> void:
	var pos := _random_spawn_pos()
	if pos == Vector2.INF:
		return
	var e := Enemy.new()
	e.setup(_pick_kind(minutes), player, 1.0 + 0.2 * minutes)
	e.position = pos
	e.died.connect(_on_enemy_died)
	enemies_root.add_child(e)


# Точка на окружности за пределами экрана и внутри арены
func _random_spawn_pos() -> Vector2:
	var view := get_viewport().get_visible_rect().size
	var r := view.length() * 0.5 + 80.0
	for i in 20:
		var p := player.global_position + Vector2.from_angle(randf() * TAU) * r
		if absf(p.x) < Arena.HALF - 10.0 and absf(p.y) < Arena.HALF - 10.0:
			return p
	return Vector2.INF


func _on_enemy_died(pos: Vector2, xp: int) -> void:
	enemy_killed.emit(pos, xp)
