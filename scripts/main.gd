extends Node2D

const Arena = preload("res://scripts/arena.gd")
const Player = preload("res://scripts/player.gd")
const Spawner = preload("res://scripts/spawner.gd")
const Gem = preload("res://scripts/gem.gd")
const Joystick = preload("res://scripts/joystick.gd")
const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const SaveData = preload("res://scripts/save_data.gd")

const MENU_SCENE := "res://menu.tscn"

const UPGRADES := [
	{"id": "fire_rate", "title": "Скорострельность", "desc": "+20% к скорости стрельбы"},
	{"id": "move_speed", "title": "Ускорение", "desc": "+15% к скорости бега"},
	{"id": "damage", "title": "Мощные пули", "desc": "+1 к урону пули"},
	{"id": "heal", "title": "Аптечка", "desc": "Восстановить 30% HP"},
	{"id": "multishot", "title": "Веер пуль", "desc": "+1 пуля за выстрел (макс. 3)"},
	{"id": "pierce", "title": "Пробивание", "desc": "Пули пробивают ещё 1 врага"},
	{"id": "magnet", "title": "Магнит", "desc": "+40% радиус подбора кристаллов"},
	{"id": "ricochet", "title": "Рикошет", "desc": "Пули отскакивают к ближайшим врагам"},
]

var player
var spawner
var hud
var joystick
var gems_root: Node2D
var enemies_root: Node2D
var bullets_root: Node2D

var time_alive := 0.0
var kills := 0
var level := 1
var xp := 0
var xp_needed := 5
var pending_levelups := 0
var game_over := false

var _choosing := false
var _manual_pause := false
var _last_second := -1


func _ready() -> void:
	Engine.time_scale = 1.0
	SaveData.ensure()
	RenderingServer.set_default_clear_color(Color("07080d"))

	var sfx := Sfx.new()
	sfx.name = "Sfx"
	add_child(sfx)

	add_child(Arena.new())
	gems_root = _make_container("Gems")
	enemies_root = _make_container("Enemies")

	player = Player.new()
	player.name = "Player"
	add_child(player)

	bullets_root = _make_container("Bullets")
	player.bullet_container = bullets_root
	player.died.connect(_on_player_died)
	player.damaged.connect(_on_player_damaged)

	spawner = Spawner.new()
	spawner.name = "Spawner"
	spawner.player = player
	spawner.enemies_root = enemies_root
	add_child(spawner)
	spawner.enemy_killed.connect(_on_enemy_killed)

	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 5
	add_child(touch_layer)
	joystick = Joystick.new()
	touch_layer.add_child(joystick)

	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.upgrade_chosen.connect(_on_upgrade_chosen)
	hud.pause_pressed.connect(_toggle_pause)
	hud.resume_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(_on_restart_pressed)
	hud.menu_pressed.connect(_on_menu_pressed)
	hud.back_requested.connect(_on_back_requested)
	hud.focus_lost.connect(_on_focus_lost)
	player.hp_changed.connect(hud.set_hp)
	joystick.is_blocked = hud.is_point_on_button

	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_needed, level)
	hud.set_kills(kills)
	hud.set_time(0.0)


func _make_container(container_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = container_name
	add_child(n)
	return n


func _process(delta: float) -> void:
	if game_over:
		return
	time_alive += delta
	player.input_vector = joystick.direction
	var sec := int(time_alive)
	if sec != _last_second:
		_last_second = sec
		hud.set_time(time_alive)


# ---------- Враги и опыт ----------

func _on_enemy_killed(pos: Vector2, xp_value: int) -> void:
	kills += 1
	hud.set_kills(kills)
	var gem := Gem.new()
	gem.player = player
	gem.value = xp_value
	gem.position = pos
	gem.collected.connect(_on_gem_collected)
	gems_root.call_deferred("add_child", gem)


func _on_gem_collected(value: int) -> void:
	Sfx.play("gem")
	xp += value
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = int(xp_needed * 1.3) + 2
		pending_levelups += 1
	hud.set_xp(xp, xp_needed, level)
	if pending_levelups > 0 and not _choosing and not game_over:
		_show_levelup()


func _on_player_damaged() -> void:
	hud.flash_damage()


# ---------- Улучшения ----------

func _is_available(id: String) -> bool:
	match id:
		"multishot":
			return player.projectiles < 3
		"pierce":
			return player.pierce < 3
		"ricochet":
			return player.ricochet < 3
		"heal":
			return player.hp < player.max_hp
	return true


func _show_levelup() -> void:
	_choosing = true
	joystick.reset()
	get_tree().paused = true
	var pool: Array = UPGRADES.filter(func(u: Dictionary) -> bool: return _is_available(u["id"]))
	pool.shuffle()
	Sfx.play("levelup")
	hud.show_levelup(level, pool.slice(0, 3))


func _on_upgrade_chosen(id: String) -> void:
	match id:
		"fire_rate":
			player.fire_interval /= 1.2
		"move_speed":
			player.move_speed *= 1.15
		"damage":
			player.bullet_damage += 1
		"heal":
			player.heal_percent(0.3)
		"multishot":
			player.projectiles += 1
		"pierce":
			player.pierce += 1
		"magnet":
			player.magnet_radius *= 1.4
		"ricochet":
			player.ricochet += 1
	pending_levelups -= 1
	hud.hide_levelup()
	if pending_levelups > 0:
		_show_levelup()
	else:
		_choosing = false
		get_tree().paused = _manual_pause


# ---------- Пауза ----------

func _toggle_pause() -> void:
	if game_over or _choosing:
		return
	_manual_pause = not _manual_pause
	joystick.reset()
	hud.show_pause(_manual_pause)
	get_tree().paused = _manual_pause


func _on_back_requested() -> void:
	if game_over:
		_on_menu_pressed()
	else:
		_toggle_pause()


func _on_focus_lost() -> void:
	if not _manual_pause and not game_over and not _choosing:
		_toggle_pause()


# ---------- Конец игры ----------

func _on_player_died() -> void:
	game_over = true
	spawner.active = false
	joystick.reset()
	Sfx.play("gameover")
	Fx.burst(player.global_position, Color("4fc3f7"), 40, 420.0, 9.0, 0.8)
	player.camera.shake(24.0)
	# Небольшая пауза, чтобы успел сыграть взрыв, потом экран Game Over
	get_tree().create_timer(0.9).timeout.connect(_show_game_over)


func _show_game_over() -> void:
	var records := SaveData.record_run(time_alive, kills, level)
	hud.show_game_over(time_alive, kills, level, records)
	get_tree().paused = true


func _on_restart_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
