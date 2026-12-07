extends Node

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
		"desc": "Рикошет пули выпускает 2 доп. снаряда в стороны"
	},
	{
		"id": "synergy_heavy_lance",
		"title": "СИНЕРГИЯ: Пронзающий разряд",
		"desc": "Пробивание усиливает урон следующих целей"
	}
]

func get_available_upgrades(state: Dictionary) -> Array[Dictionary]:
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

	var result: Array[Dictionary] = []
	for item in BASE_DEFS:
		var id: String = str(item.get("id", ""))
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
		result.append(item.duplicate(true))

	if not has_storm_volley and multishot >= MAX_MULTISHOT and ricochet >= MAX_RICOCHET:
		result.append(SYNERGY_DEFS[0].duplicate(true))

	if not has_heavy_lance and pierce >= MAX_PIERCE and int(state.get("bullet_damage", 15)) >= 27:
		result.append(SYNERGY_DEFS[1].duplicate(true))

	return result

func pick_choices(state: Dictionary, count: int = 3) -> Array[Dictionary]:
	var pool := get_available_upgrades(state)
	pool.shuffle()
	if pool.size() <= count:
		return pool
	return pool.slice(0, count)

func select_upgrade(id: String) -> void:
	upgrade_chosen.emit(id)
