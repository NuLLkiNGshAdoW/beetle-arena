extends Node2D

const HALF := 1200.0
const GRID := 120.0
const GameSprites = preload("res://scripts/game_sprites.gd")
const BACKDROP_MARK_POSITIONS: Array[Vector2] = [
	Vector2(-980.0, -900.0),
	Vector2(0.0, -1040.0),
	Vector2(980.0, -900.0),
	Vector2(-1040.0, 0.0),
	Vector2(1040.0, 0.0),
	Vector2(-980.0, 900.0),
	Vector2(0.0, 1040.0),
	Vector2(980.0, 900.0),
]
const MAP_IDS: Array[String] = [
	"moss_garden",
	"crystal_caves",
	"magma_forge",
	"frozen_lab",
	"hive_ruins",
]
const MAP_PRESETS := {
	"moss_garden": {
		"base": Color("141824"),
		"grid": Color(1.0, 1.0, 1.0, 0.05),
		"rock": Color("4a5264"),
		"accent": Color("ff5a5a"),
		"magnet_scale": 1.0,
		"hazard_interval_scale": 1.0,
		"enemy_speed_scale": 1.0,
		"spawn_interval_scale": 1.0,
		"obstacles": [
			{"pos": Vector2(-420.0, -300.0), "radius": 48.0},
			{"pos": Vector2(420.0, -300.0), "radius": 54.0},
			{"pos": Vector2(-520.0, 180.0), "radius": 62.0},
			{"pos": Vector2(520.0, 180.0), "radius": 46.0},
			{"pos": Vector2(-180.0, 520.0), "radius": 58.0},
			{"pos": Vector2(180.0, 520.0), "radius": 50.0},
			{"pos": Vector2(-180.0, -620.0), "radius": 44.0},
			{"pos": Vector2(180.0, -620.0), "radius": 56.0},
		],
	},
	"crystal_caves": {
		"base": Color("17152a"),
		"grid": Color(0.7, 0.55, 1.0, 0.07),
		"rock": Color("514574"),
		"accent": Color("b18cff"),
		"magnet_scale": 1.45,
		"hazard_interval_scale": 1.0,
		"enemy_speed_scale": 1.0,
		"spawn_interval_scale": 1.0,
		"obstacles": [
			{"pos": Vector2(-420.0, -440.0), "radius": 54.0},
			{"pos": Vector2(0.0, -500.0), "radius": 42.0},
			{"pos": Vector2(420.0, -440.0), "radius": 54.0},
			{"pos": Vector2(-620.0, -40.0), "radius": 48.0},
			{"pos": Vector2(620.0, -40.0), "radius": 48.0},
			{"pos": Vector2(-360.0, 340.0), "radius": 62.0},
			{"pos": Vector2(360.0, 340.0), "radius": 62.0},
			{"pos": Vector2(-80.0, 650.0), "radius": 40.0},
			{"pos": Vector2(80.0, -760.0), "radius": 46.0},
			{"pos": Vector2(-760.0, 440.0), "radius": 38.0},
			{"pos": Vector2(760.0, 440.0), "radius": 38.0},
		],
	},
	"magma_forge": {
		"base": Color("24151b"),
		"grid": Color(1.0, 0.38, 0.28, 0.07),
		"rock": Color("69413e"),
		"accent": Color("ff8059"),
		"magnet_scale": 1.0,
		"hazard_interval_scale": 0.75,
		"enemy_speed_scale": 1.0,
		"spawn_interval_scale": 1.0,
		"obstacles": [
			{"pos": Vector2(-300.0, -560.0), "radius": 50.0},
			{"pos": Vector2(300.0, -560.0), "radius": 50.0},
			{"pos": Vector2(-660.0, -250.0), "radius": 56.0},
			{"pos": Vector2(660.0, -250.0), "radius": 56.0},
			{"pos": Vector2(-500.0, 180.0), "radius": 64.0},
			{"pos": Vector2(500.0, 180.0), "radius": 64.0},
			{"pos": Vector2(-260.0, 620.0), "radius": 48.0},
			{"pos": Vector2(260.0, 620.0), "radius": 48.0},
			{"pos": Vector2(0.0, -780.0), "radius": 38.0},
		],
	},
	"frozen_lab": {
		"base": Color("111d2b"),
		"grid": Color(0.45, 0.8, 1.0, 0.07),
		"rock": Color("3c637a"),
		"accent": Color("6edaff"),
		"magnet_scale": 1.0,
		"hazard_interval_scale": 1.0,
		"enemy_speed_scale": 0.82,
		"spawn_interval_scale": 1.0,
		"obstacles": [
			{"pos": Vector2(-520.0, -480.0), "radius": 42.0},
			{"pos": Vector2(-180.0, -600.0), "radius": 48.0},
			{"pos": Vector2(220.0, -600.0), "radius": 48.0},
			{"pos": Vector2(560.0, -480.0), "radius": 42.0},
			{"pos": Vector2(-660.0, -100.0), "radius": 50.0},
			{"pos": Vector2(660.0, -100.0), "radius": 50.0},
			{"pos": Vector2(-560.0, 340.0), "radius": 46.0},
			{"pos": Vector2(-220.0, 520.0), "radius": 58.0},
			{"pos": Vector2(220.0, 520.0), "radius": 58.0},
			{"pos": Vector2(560.0, 340.0), "radius": 46.0},
			{"pos": Vector2(-80.0, 780.0), "radius": 38.0},
			{"pos": Vector2(80.0, -820.0), "radius": 38.0},
		],
	},
	"hive_ruins": {
		"base": Color("15231d"),
		"grid": Color(0.45, 1.0, 0.62, 0.06),
		"rock": Color("435f4a"),
		"accent": Color("80e69c"),
		"magnet_scale": 1.0,
		"hazard_interval_scale": 1.0,
		"enemy_speed_scale": 1.0,
		"spawn_interval_scale": 0.86,
		"obstacles": [
			{"pos": Vector2(-500.0, -500.0), "radius": 66.0},
			{"pos": Vector2(-300.0, -340.0), "radius": 42.0},
			{"pos": Vector2(500.0, -500.0), "radius": 66.0},
			{"pos": Vector2(300.0, -340.0), "radius": 42.0},
			{"pos": Vector2(-620.0, 100.0), "radius": 54.0},
			{"pos": Vector2(-360.0, 220.0), "radius": 48.0},
			{"pos": Vector2(620.0, 100.0), "radius": 54.0},
			{"pos": Vector2(360.0, 220.0), "radius": 48.0},
			{"pos": Vector2(-520.0, 560.0), "radius": 58.0},
			{"pos": Vector2(-180.0, 680.0), "radius": 44.0},
			{"pos": Vector2(520.0, 560.0), "radius": 58.0},
			{"pos": Vector2(180.0, 680.0), "radius": 44.0},
		],
	},
}

var obstacles: Array[Dictionary] = []
var elapsed := 0.0
var _last_phase := -1
var map_id := "moss_garden"
var magnet_scale := 1.0
var hazard_interval_scale := 1.0
var enemy_speed_scale := 1.0
var spawn_interval_scale := 1.0
var _obstacle_sprite: Texture2D
var _backdrop_sprite: Texture2D


func _ready() -> void:
	_generate_obstacles()
	_refresh_obstacle_sprite()
	queue_redraw()


func configure_map(selected_id: String) -> bool:
	var is_valid := selected_id in MAP_IDS
	if not is_valid:
		push_error("Unknown arena map: %s" % selected_id)
		selected_id = "moss_garden"
	map_id = selected_id
	var preset: Dictionary = MAP_PRESETS[map_id]
	_refresh_obstacle_sprite()
	magnet_scale = float(preset["magnet_scale"])
	hazard_interval_scale = float(preset["hazard_interval_scale"])
	enemy_speed_scale = float(preset["enemy_speed_scale"])
	spawn_interval_scale = float(preset["spawn_interval_scale"])
	if is_inside_tree():
		_generate_obstacles()
		queue_redraw()
	return is_valid


func _refresh_obstacle_sprite() -> void:
	var sprite_id := "obstacle_moss"
	var backdrop_id := "backdrop_moss"
	match map_id:
		"crystal_caves":
			sprite_id = "obstacle_crystal"
			backdrop_id = "backdrop_crystal"
		"magma_forge":
			sprite_id = "obstacle_magma"
			backdrop_id = "backdrop_magma"
		"frozen_lab":
			sprite_id = "obstacle_ice"
			backdrop_id = "backdrop_ice"
		"hive_ruins":
			sprite_id = "obstacle_hive"
			backdrop_id = "backdrop_hive"
	_obstacle_sprite = GameSprites.get_sprite(sprite_id)
	_backdrop_sprite = GameSprites.get_sprite(backdrop_id)


func _generate_obstacles() -> void:
	obstacles.clear()
	for item in MAP_PRESETS[map_id]["obstacles"]:
		obstacles.append(item)
	for item in obstacles:
		var body := StaticBody2D.new()
		body.name = "ArenaObstacle"
		body.collision_layer = 4
		body.collision_mask = 0
		body.position = item["pos"]
		var shape_node := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = item["radius"]
		shape_node.shape = shape
		body.add_child(shape_node)
		add_child(body)


func set_elapsed(seconds: float) -> void:
	elapsed = seconds
	var phase := int(floor(seconds / 180.0)) % 3
	if phase != _last_phase:
		_last_phase = phase
		queue_redraw()


func _get_biome() -> Dictionary:
	var palette: Dictionary = MAP_PRESETS[map_id]
	var base: Color = palette["base"]
	match int(floor(elapsed / 180.0)) % 3:
		1:
			base = base.lightened(0.06)
		2:
			base = base.darkened(0.06)
	return {
		"base": base,
		"grid": palette["grid"],
		"rock": palette["rock"],
		"accent": palette["accent"],
	}


func _draw() -> void:
	var biome := _get_biome()
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), biome["base"])
	var line_color: Color = biome["grid"]
	var v := -HALF
	while v <= HALF:
		draw_line(Vector2(v, -HALF), Vector2(v, HALF), line_color, 2.0)
		draw_line(Vector2(-HALF, v), Vector2(HALF, v), line_color, 2.0)
		v += GRID
	if _backdrop_sprite != null:
		for i in BACKDROP_MARK_POSITIONS.size():
			var pos := BACKDROP_MARK_POSITIONS[i]
			var size := 64.0 + float(i % 3) * 14.0
			draw_texture_rect(
				_backdrop_sprite,
				Rect2(pos - Vector2.ONE * size * 0.5, Vector2.ONE * size),
				false,
				Color(1.0, 1.0, 1.0, 0.28)
			)
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), biome["accent"], false, 8.0)
	for item in obstacles:
		var pos: Vector2 = item["pos"]
		var radius: float = item["radius"]
		draw_circle(pos, radius * 0.82, biome["rock"])
		if _obstacle_sprite != null:
			var sprite_size := Vector2.ONE * radius * 2.45
			draw_texture_rect(
				_obstacle_sprite,
				Rect2(pos - sprite_size * 0.5, sprite_size),
				false
			)
		else:
			draw_arc(pos, radius, 0.0, TAU, 24, biome["accent"], 4.0)
			draw_circle(pos + Vector2(-radius * 0.25, -radius * 0.25), radius * 0.18, biome["grid"])
