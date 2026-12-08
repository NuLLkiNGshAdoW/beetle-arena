extends RefCounted

const ATLAS_PATH := "res://assets/sprites/game_entity_atlas.svg"
const CELL_SIZE := 128.0
const SPRITE_CELLS := {
	"player": Vector2i(0, 0),
	"player_scout": Vector2i(0, 7),
	"player_rhino": Vector2i(1, 7),
	"player_gunner": Vector2i(2, 7),
	"boss_rusher": Vector2i(0, 8),
	"boss_spitter": Vector2i(1, 8),
	"boss_hunter": Vector2i(2, 8),
	"boss_guardian": Vector2i(3, 8),
	"status_poison": Vector2i(0, 9),
	"status_slow": Vector2i(1, 9),
	"enemy_normal": Vector2i(1, 0),
	"enemy_fast": Vector2i(2, 0),
	"enemy_tank": Vector2i(3, 0),
	"enemy_shooter": Vector2i(4, 0),
	"enemy_armored": Vector2i(0, 1),
	"enemy_boss": Vector2i(1, 1),
	"xp_small": Vector2i(2, 1),
	"xp_medium": Vector2i(3, 1),
	"xp_large": Vector2i(4, 1),
	"player_bullet": Vector2i(0, 2),
	"acid_projectile": Vector2i(1, 2),
	"boss_projectile": Vector2i(2, 2),
	"hazard_acid": Vector2i(3, 2),
	"hazard_rift": Vector2i(4, 2),
	"overload_fire": Vector2i(0, 3),
	"orbital": Vector2i(1, 3),
	"drone": Vector2i(2, 3),
	"overload_shield": Vector2i(3, 3),
	"obstacle_moss": Vector2i(0, 4),
	"obstacle_crystal": Vector2i(1, 4),
	"obstacle_magma": Vector2i(2, 4),
	"obstacle_ice": Vector2i(3, 4),
	"obstacle_hive": Vector2i(4, 4),
	"backdrop_moss": Vector2i(0, 5),
	"backdrop_crystal": Vector2i(1, 5),
	"backdrop_magma": Vector2i(2, 5),
	"backdrop_ice": Vector2i(3, 5),
	"backdrop_hive": Vector2i(4, 5),
	"fx_spark": Vector2i(0, 6),
}

static var _atlas: Texture2D
static var _sprites: Dictionary = {}
static var _sprite_icons: Dictionary = {}
static var _load_attempted := false


static func get_sprite(sprite_id: String) -> Texture2D:
	if _sprites.has(sprite_id):
		return _sprites[sprite_id] as Texture2D
	if not SPRITE_CELLS.has(sprite_id):
		push_error("Unknown game sprite id: %s" % sprite_id)
		return null
	if not _load_atlas():
		return null

	var cell: Vector2i = SPRITE_CELLS[sprite_id]
	var texture := AtlasTexture.new()
	texture.atlas = _atlas
	texture.region = Rect2(
		Vector2(cell.x * CELL_SIZE, cell.y * CELL_SIZE),
		Vector2.ONE * CELL_SIZE
	)
	_sprites[sprite_id] = texture
	return texture


static func get_sprite_icon(sprite_id: String, icon_size: int = 56) -> Texture2D:
	var cache_key := "%s:%d" % [sprite_id, icon_size]
	if _sprite_icons.has(cache_key):
		return _sprite_icons[cache_key] as Texture2D
	if icon_size <= 0:
		push_error("Sprite icon size must be positive: %d" % icon_size)
		return null
	var sprite := get_sprite(sprite_id) as AtlasTexture
	if sprite == null:
		return null
	var source_region := Rect2i(
		Vector2i(sprite.region.position),
		Vector2i(sprite.region.size)
	)
	var icon_image := _atlas.get_image().get_region(source_region)
	icon_image.resize(icon_size, icon_size, Image.INTERPOLATE_LANCZOS)
	var icon_texture := ImageTexture.create_from_image(icon_image)
	_sprite_icons[cache_key] = icon_texture
	return icon_texture


static func _load_atlas() -> bool:
	if _atlas != null:
		return true
	if _load_attempted:
		return false
	_load_attempted = true

	var atlas_file := FileAccess.open(ATLAS_PATH, FileAccess.READ)
	if atlas_file == null:
		push_error("Could not open game sprite atlas: %s" % ATLAS_PATH)
		return false
	var atlas_image := Image.new()
	var load_error := atlas_image.load_svg_from_string(atlas_file.get_as_text())
	atlas_file.close()
	if load_error != OK:
		push_error("Could not parse game sprite atlas: %s" % ATLAS_PATH)
		return false
	_atlas = ImageTexture.create_from_image(atlas_image)
	return true
