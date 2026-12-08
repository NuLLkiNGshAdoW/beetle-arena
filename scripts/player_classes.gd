extends Node

const CLASSES: Array[Dictionary] = [
	{
		"id": "scout",
		"name": "Жук-Разведчик",
		"name_en": "Scout Beetle",
		"desc": "Высокая скорость и радиус магнита, меньше здоровья",
		"desc_en": "High speed and pickup radius, but less health",
		"max_hp": 85,
		"speed": 265.0,
		"fire_interval": 0.34,
		"damage": 14,
		"magnet_radius": 145.0,
		"unlock_cost": 0,
		"color": Color(0.28, 0.82, 0.95, 1.0)
	},
	{
		"id": "rhino",
		"name": "Жук-Носорог",
		"name_en": "Rhino Beetle",
		"desc": "Повышенный запас здоровья и сильные выстрелы, но медленнее",
		"desc_en": "Extra health and powerful shots, but slower",
		"max_hp": 135,
		"speed": 195.0,
		"fire_interval": 0.44,
		"damage": 20,
		"magnet_radius": 95.0,
		"unlock_cost": 400,
		"color": Color(0.92, 0.52, 0.24, 1.0)
	},
	{
		"id": "gunner",
		"name": "Жук-Стрелок",
		"name_en": "Gunner Beetle",
		"desc": "Быстрая стрельба сбалансированным уроном",
		"desc_en": "Fast fire rate with balanced damage",
		"max_hp": 100,
		"speed": 225.0,
		"fire_interval": 0.26,
		"damage": 13,
		"magnet_radius": 110.0,
		"unlock_cost": 250,
		"color": Color(0.45, 0.92, 0.42, 1.0)
	}
]

static func get_class_by_id(class_id: String) -> Dictionary:
	for item in CLASSES:
		if str(item.get("id", "")) == class_id:
			return item.duplicate(true)
	return CLASSES[0].duplicate(true)


static func get_localized(class_id: String, language: String = "ru") -> Dictionary:
	var data := get_class_by_id(class_id)
	if language == "en":
		data["name"] = str(data.get("name_en", data.get("name", class_id)))
		data["desc"] = str(data.get("desc_en", data.get("desc", "")))
	return data
