extends Node

const SaveData = preload("res://scripts/save_data.gd")
const Localization = preload("res://scripts/localization.gd")

signal upgrade_chosen(id: String)

const MAX_MULTISHOT: int = 3
const MAX_PIERCE: int = 3
const MAX_RICOCHET: int = 3
const MAX_SHIELD: int = 3
const MAX_REGEN: int = 3
const MAX_ORBITALS: int = 3
const MAX_CRIT_CHANCE: int = 5

const BASE_DEFS: Array[Dictionary] = [
	{
		"id": "fire_rate",
		"title": "Скорострельность",
		"desc": "Увеличивает скорость стрельбы"
	},
	{
		"id": "move_speed",
		"title": "Ускорение",
		"desc": "Повышает скорость передвижения жука"
	},
	{
		"id": "bullet_damage",
		"title": "Мощные пули",
		"desc": "Увеличивает урон каждого выстрела"
	},
	{
		"id": "heal",
		"title": "Аптечка",
		"desc": "Восстанавливает здоровье"
	},
	{
		"id": "multishot",
		"title": "Веер пуль",
		"desc": "Добавляет пулю в залп (макс. 3)"
	},
	{
		"id": "pierce",
		"title": "Пробивание",
		"desc": "Пули пронзают больше врагов (макс. 3)"
	},
	{
		"id": "magnet",
		"title": "Магнит",
		"desc": "Увеличивает радиус притяжения кристаллов"
	},
	{
		"id": "ricochet",
		"title": "Рикошет",
		"desc": "Пули отскакивают к ближайшим врагам (макс. 3)"
	},
	{
		"id": "shield",
		"title": "Щит",
		"desc": "Поглощает часть входящего урона"
	},
	{
		"id": "regen",
		"title": "Регенерация",
		"desc": "Восстанавливает здоровье со временем"
	},
	{
		"id": "orbitals",
		"title": "Орбитали",
		"desc": "Вращающиеся сферы повреждают врагов"
	},
	{
		"id": "crit_chance",
		"title": "Критический удар",
		"desc": "+10% шанс нанести двойной урон"
	}
]

const SYNERGY_DEFS: Array[Dictionary] = [
	{
		"id": "synergy_storm_volley",
		"title": "СИНЕРГИЯ: Штормовой веер",
		"title_en": "SYNERGY: Storm Volley",
		"desc": "Рикошет пули выпускает 2 доп. снаряда в стороны",
		"desc_en": "Ricochet bullets fire 2 extra projectiles sideways"
	},
	{
		"id": "synergy_heavy_lance",
		"title": "СИНЕРГИЯ: Пронзающий разряд",
		"title_en": "SYNERGY: Piercing Lance",
		"desc": "Пробивание усиливает урон следующих целей",
		"desc_en": "Piercing shots deal more damage to each next target"
	},
	{
		"id": "synergy_vital_aegis",
		"title": "СИНЕРГИЯ: Живой щит",
		"title_en": "SYNERGY: Living Aegis",
		"desc": "Щит восстанавливается при регенерации",
		"desc_en": "Regeneration also restores your shield"
	},
	{
		"id": "synergy_star_crit",
		"title": "СИНЕРГИЯ: Звёздный удар",
		"title_en": "SYNERGY: Star Strike",
		"desc": "Орбитали имеют шанс нанести критический урон",
		"desc_en": "Orbitals have a chance to deal critical damage"
	}
]


func _rarity_for(id: String) -> Dictionary:
	match id:
		"shield", "regen", "orbitals", "crit_chance":
			return {"id": "rare", "title": Localization.text("rarity_rare", SaveData.language)}
		"ricochet", "pierce", "multishot":
			return {"id": "legendary", "title": Localization.text("rarity_legendary", SaveData.language)}
	return {"id": "common", "title": Localization.text("rarity_common", SaveData.language)}


func _localized_synergy(index: int) -> Dictionary:
	var data := SYNERGY_DEFS[index].duplicate(true)
	if SaveData.language == "en":
		data["title"] = str(data.get("title_en", data.get("title", "")))
		data["desc"] = str(data.get("desc_en", data.get("desc", "")))
	data["rarity"] = {"id": "legendary", "title": Localization.text("rarity_legendary", SaveData.language)}
	return data

func get_available_upgrades(state: Dictionary) -> Array[Dictionary]:
	SaveData.ensure()
	var current_hp: int = int(state.get("hp", 100))
	var max_hp: int = int(state.get("max_hp", 100))
	var multishot: int = int(state.get("multishot", 1))
	var pierce: int = int(state.get("pierce", 0))
	var ricochet: int = int(state.get("ricochet", 0))
	var shield: int = int(state.get("shield", 0))
	var regen: int = int(state.get("regen", 0))
	var orbitals: int = int(state.get("orbitals", 0))
	var crit_chance: int = int(state.get("crit_chance", 0))
	var has_storm_volley: bool = bool(state.get("synergy_storm_volley", false))
	var has_heavy_lance: bool = bool(state.get("synergy_heavy_lance", false))
	var has_vital_aegis: bool = bool(state.get("synergy_vital_aegis", false))
	var has_star_crit: bool = bool(state.get("synergy_star_crit", false))

	var result: Array[Dictionary] = []
	for item in BASE_DEFS:
		var id: String = str(item.get("id", ""))
		var localized := item.duplicate(true)
		var titles := {
			"fire_rate": ["Скорострельность", "Fire rate"],
			"move_speed": ["Ускорение", "Move speed"],
			"bullet_damage": ["Мощные пули", "Powerful shots"],
			"heal": ["Аптечка", "Medkit"],
			"multishot": ["Веер пуль", "Multi-shot"],
			"pierce": ["Пробивание", "Piercing"],
			"magnet": ["Магнит", "Magnet"],
			"ricochet": ["Рикошет", "Ricochet"],
			"shield": ["Щит", "Shield"],
			"regen": ["Регенерация", "Regeneration"],
			"orbitals": ["Орбитали", "Orbitals"],
			"crit_chance": ["Критический удар", "Critical chance"],
		}
		var descriptions := {
			"fire_rate": ["Увеличивает скорость стрельбы", "Increases fire rate"],
			"move_speed": ["Повышает скорость передвижения", "Increases movement speed"],
			"bullet_damage": ["Увеличивает урон пуль", "Increases bullet damage"],
			"heal": ["Восстанавливает здоровье", "Restores health"],
			"multishot": ["Добавляет пулю в залп", "Adds another projectile"],
			"pierce": ["Пули пронзают больше врагов", "Bullets pierce more enemies"],
			"magnet": ["Увеличивает радиус притяжения", "Increases pickup radius"],
			"ricochet": ["Пули отскакивают к врагам", "Bullets ricochet between enemies"],
			"shield": ["Поглощает входящий урон", "Absorbs incoming damage"],
			"regen": ["Восстанавливает здоровье со временем", "Restores health over time"],
			"orbitals": ["Вращающиеся сферы атакуют врагов", "Orbiting spheres damage enemies"],
			"crit_chance": ["Увеличивает шанс двойного урона", "Adds a chance for double damage"],
		}
		var index := 0 if SaveData.language == "ru" else 1
		if titles.has(id):
			localized["title"] = titles[id][index]
		if descriptions.has(id):
			localized["desc"] = descriptions[id][index]
		localized["rarity"] = _rarity_for(id)
		if id == "heal" and current_hp >= max_hp:
			continue
		if id == "multishot" and multishot >= MAX_MULTISHOT:
			continue
		if id == "pierce" and pierce >= MAX_PIERCE:
			continue
		if id == "ricochet" and ricochet >= MAX_RICOCHET:
			continue
		if id == "shield" and shield >= MAX_SHIELD:
			continue
		if id == "regen" and regen >= MAX_REGEN:
			continue
		if id == "orbitals" and orbitals >= MAX_ORBITALS:
			continue
		if id == "crit_chance" and crit_chance >= MAX_CRIT_CHANCE:
			continue
		result.append(localized)

	if not has_storm_volley and multishot >= MAX_MULTISHOT and ricochet >= MAX_RICOCHET:
		result.append(_localized_synergy(0))

	if not has_heavy_lance and pierce >= MAX_PIERCE and int(state.get("bullet_damage", 15)) >= 27:
		result.append(_localized_synergy(1))
	if not has_vital_aegis and shield >= MAX_SHIELD and regen >= MAX_REGEN:
		result.append(_localized_synergy(2))
	if not has_star_crit and orbitals >= MAX_ORBITALS and crit_chance >= 3:
		result.append(_localized_synergy(3))

	return result

func pick_choices(state: Dictionary, count: int = 3) -> Array[Dictionary]:
	var pool := get_available_upgrades(state)
	pool.shuffle()
	if pool.size() <= count:
		return pool
	return pool.slice(0, count)

func select_upgrade(id: String) -> void:
	upgrade_chosen.emit(id)
