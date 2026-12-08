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
const MAX_COMBAT_ABILITY_LEVEL: int = 3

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
	},
	{
		"id": "chain_lightning",
		"title": "Цепная молния",
		"desc": "Автоматически поражает цепью ближайших врагов (макс. 3)"
	},
	{
		"id": "toxic_spores",
		"title": "Токсичные споры",
		"desc": "Пули отравляют врагов и наносят урон со временем (макс. 3)"
	},
	{
		"id": "explosive_rounds",
		"title": "Взрывные снаряды",
		"desc": "Попадания задевают врагов рядом взрывом (макс. 3)"
	},
	{
		"id": "battle_drone",
		"title": "Боевой дрон",
		"desc": "Орбитальные дроны периодически стреляют по врагам (макс. 3)"
	},
	{
		"id": "frost_rounds",
		"title": "Крио-снаряды",
		"desc": "Замедляют врагов при попадании (макс. 3)"
	},
	{
		"id": "vampiric_rounds",
		"title": "Вампирические пули",
		"desc": "Попадания изредка восстанавливают здоровье (макс. 3)"
	},
	{
		"id": "executioner",
		"title": "Палач",
		"desc": "Наносит повышенный урон ослабленным врагам (макс. 3)"
	},
	{
		"id": "shockwave",
		"title": "Ударная волна",
		"desc": "Периодически наносит урон и отбрасывает врагов рядом (макс. 3)"
	},
	{
		"id": "reinforced_shell",
		"title": "Укреплённый панцирь",
		"desc": "Снижает входящий урон (макс. 3)"
	},
	{
		"id": "homing_rounds",
		"title": "Наводящиеся снаряды",
		"desc": "Пули корректируют курс к ближайшим врагам (макс. 3)"
	},
	{
		"id": "quantum_crystals",
		"title": "Квантовые кристаллы",
		"desc": "Кристаллы дают больше опыта (макс. 3)"
	},
	{
		"id": "thorns",
		"title": "Шипованный панцирь",
		"desc": "Возвращает часть полученного урона близким врагам (макс. 3)"
	},
	{
		"id": "second_wind",
		"title": "Второе дыхание",
		"desc": "Один раз за забег спасает от смертельного удара (макс. 3)"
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
	},
	{
		"id": "synergy_harvest",
		"title": "СИНЕРГИЯ: Живая добыча",
		"title_en": "SYNERGY: Living Harvest",
		"desc": "Сбор кристалла опыта восстанавливает 2 HP",
		"desc_en": "Collecting an XP crystal restores 2 HP"
	},
	{
		"id": "synergy_deadeye",
		"title": "СИНЕРГИЯ: Импульс охотника",
		"title_en": "SYNERGY: Hunter's Focus",
		"desc": "Критический залп ускоряет перезарядку способности",
		"desc_en": "Critical volleys speed up your class ability cooldown"
	}
]


func _rarity_for(id: String) -> Dictionary:
	match id:
		"shield", "regen", "orbitals", "crit_chance", "chain_lightning", "toxic_spores", "explosive_rounds", "battle_drone", "frost_rounds", "vampiric_rounds", "executioner", "shockwave", "reinforced_shell", "homing_rounds", "quantum_crystals", "thorns", "second_wind":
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
	var chain_lightning: int = int(state.get("chain_lightning", 0))
	var toxic_spores: int = int(state.get("toxic_spores", 0))
	var explosive_rounds: int = int(state.get("explosive_rounds", 0))
	var battle_drone: int = int(state.get("battle_drone", 0))
	var frost_rounds: int = int(state.get("frost_rounds", 0))
	var vampiric_rounds: int = int(state.get("vampiric_rounds", 0))
	var executioner: int = int(state.get("executioner", 0))
	var shockwave: int = int(state.get("shockwave", 0))
	var reinforced_shell: int = int(state.get("reinforced_shell", 0))
	var homing_rounds: int = int(state.get("homing_rounds", 0))
	var quantum_crystals: int = int(state.get("quantum_crystals", 0))
	var thorns: int = int(state.get("thorns", 0))
	var second_wind: int = int(state.get("second_wind", 0))
	var second_wind_used: bool = bool(state.get("second_wind_used", false))
	var magnet_radius: float = float(state.get("magnet_radius", 0.0))
	var has_storm_volley: bool = bool(state.get("synergy_storm_volley", false))
	var has_heavy_lance: bool = bool(state.get("synergy_heavy_lance", false))
	var has_vital_aegis: bool = bool(state.get("synergy_vital_aegis", false))
	var has_star_crit: bool = bool(state.get("synergy_star_crit", false))
	var has_harvest: bool = bool(state.get("synergy_harvest", false))
	var has_deadeye: bool = bool(state.get("synergy_deadeye", false))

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
			"chain_lightning": ["Цепная молния", "Chain lightning"],
			"toxic_spores": ["Токсичные споры", "Toxic spores"],
			"explosive_rounds": ["Взрывные снаряды", "Explosive rounds"],
			"battle_drone": ["Боевой дрон", "Battle drone"],
			"frost_rounds": ["Крио-снаряды", "Cryo rounds"],
			"vampiric_rounds": ["Вампирические пули", "Vampiric rounds"],
			"executioner": ["Палач", "Executioner"],
			"shockwave": ["Ударная волна", "Shockwave"],
			"reinforced_shell": ["Укреплённый панцирь", "Reinforced shell"],
			"homing_rounds": ["Наводящиеся снаряды", "Homing rounds"],
			"quantum_crystals": ["Квантовые кристаллы", "Quantum crystals"],
			"thorns": ["Шипованный панцирь", "Thorned shell"],
			"second_wind": ["Второе дыхание", "Second wind"],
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
			"chain_lightning": ["Периодически поражает цепью ближайших врагов", "Periodically chains damage through nearby enemies"],
			"toxic_spores": ["Пули отравляют врагов и наносят урон со временем", "Shots poison enemies, dealing damage over time"],
			"explosive_rounds": ["Попадания наносят урон врагам рядом", "Hits damage nearby enemies"],
			"battle_drone": ["Дроны вращаются вокруг и стреляют по врагам", "Drones orbit you and fire at enemies"],
			"frost_rounds": ["Замедляют врагов при попадании", "Hits slow enemies"],
			"vampiric_rounds": ["Попадания изредка восстанавливают здоровье", "Hits occasionally restore health"],
			"executioner": ["Наносит повышенный урон ослабленным врагам", "Deals bonus damage to weakened enemies"],
			"shockwave": ["Периодически наносит урон и отбрасывает врагов рядом", "Periodically damages and knocks back nearby enemies"],
			"reinforced_shell": ["Снижает входящий урон", "Reduces incoming damage"],
			"homing_rounds": ["Пули корректируют курс к ближайшим врагам", "Bullets steer toward nearby enemies"],
			"quantum_crystals": ["Кристаллы дают больше опыта", "Crystals grant more experience"],
			"thorns": ["Возвращает часть полученного урона близким врагам", "Reflects part of damage to nearby enemies"],
			"second_wind": ["Один раз за забег спасает от смертельного удара", "Prevents death once per run"],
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
		if id == "chain_lightning" and chain_lightning >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "toxic_spores" and toxic_spores >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "explosive_rounds" and explosive_rounds >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "battle_drone" and battle_drone >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "frost_rounds" and frost_rounds >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "vampiric_rounds" and vampiric_rounds >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "executioner" and executioner >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "shockwave" and shockwave >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "reinforced_shell" and reinforced_shell >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "homing_rounds" and homing_rounds >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "quantum_crystals" and quantum_crystals >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "thorns" and thorns >= MAX_COMBAT_ABILITY_LEVEL:
			continue
		if id == "second_wind" and (
			second_wind >= MAX_COMBAT_ABILITY_LEVEL or second_wind_used
		):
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
	if not has_harvest and magnet_radius >= 200.0 and regen >= 1:
		result.append(_localized_synergy(4))
	if not has_deadeye and crit_chance >= 2 and int(state.get("bullet_damage", 15)) >= 27:
		result.append(_localized_synergy(5))

	return result

func pick_choices(
	state: Dictionary,
	count: int = 3,
	excluded_ids: Array[String] = [],
	preferred_ids: Array[String] = []
) -> Array[Dictionary]:
	var pool := get_available_upgrades(state)
	pool.shuffle()
	var fresh_pool: Array[Dictionary] = []
	var excluded_pool: Array[Dictionary] = []
	for item in pool:
		if str(item.get("id", "")) in excluded_ids:
			excluded_pool.append(item)
		else:
			fresh_pool.append(item)
	var result: Array[Dictionary] = []
	for item in fresh_pool:
		if result.size() >= count:
			break
		if str(item.get("id", "")) in preferred_ids:
			result.append(item)
	for item in fresh_pool:
		if result.size() >= count:
			break
		var id := str(item.get("id", ""))
		if _contains_upgrade_id(result, id):
			continue
		result.append(item)
	if result.size() < count:
		for item in excluded_pool:
			if result.size() >= count:
				break
			var id := str(item.get("id", ""))
			if _contains_upgrade_id(result, id):
				continue
			result.append(item)
	return result


func _contains_upgrade_id(upgrades: Array[Dictionary], id: String) -> bool:
	for upgrade in upgrades:
		if str(upgrade.get("id", "")) == id:
			return true
	return false

func select_upgrade(id: String) -> void:
	upgrade_chosen.emit(id)
