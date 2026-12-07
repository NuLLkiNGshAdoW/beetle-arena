extends Node

const CLASSES: Array[Dictionary] = [
	{
		"id": "scout",
		"name": "Жук-Разведчик",
		"desc": "Высокая скорость и радиус магнита, меньше здоровья",
		"max_hp": 85,
		"speed": 265.0,
		"fire_interval": 0.34,
		"damage": 14,
		"magnet_radius": 145.0,
		"color": Color(0.28, 0.82, 0.95, 1.0)
	},
	{
		"id": "rhino",
		"name": "Жук-Носорог",
		"desc": "Повышенный запас здоровья и сильные выстрелы, но медленнее",
		"max_hp": 135,
		"speed": 195.0,
		"fire_interval": 0.44,
		"damage": 20,
		"magnet_radius": 95.0,
		"color": Color(0.92, 0.52, 0.24, 1.0)
	},
	{
		"id": "gunner",
		"name": "Жук-Стрелок",
		"desc": "Быстрая стрельба сбалансированным уроном",
		"max_hp": 100,
		"speed": 225.0,
		"fire_interval": 0.26,
		"damage": 13,
		"magnet_radius": 110.0,
		"color": Color(0.45, 0.92, 0.42, 1.0)
	}
]

static func get_class_by_id(class_id: String) -> Dictionary:
	for item in CLASSES:
		if str(item.get("id", "")) == class_id:
			return item.duplicate(true)
	return CLASSES[0].duplicate(true)
