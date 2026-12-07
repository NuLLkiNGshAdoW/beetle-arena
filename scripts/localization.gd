extends RefCounted

const DICTIONARY := {
	"ru": {
		"play": "ИГРАТЬ",
		"records": "Рекорды",
		"shop": "Магазин",
		"achievements": "Достижения",
		"settings": "Настройки",
		"profiles": "Профили",
		"back": "Назад",
		"pause": "ПАУЗА",
		"resume": "Продолжить",
		"restart": "Заново",
		"menu": "В меню",
		"game_over": "ИГРА ОКОНЧЕНА",
	},
	"en": {
		"play": "PLAY",
		"records": "Records",
		"shop": "Shop",
		"achievements": "Achievements",
		"settings": "Settings",
		"profiles": "Profiles",
		"back": "Back",
		"pause": "PAUSED",
		"resume": "Resume",
		"restart": "Restart",
		"menu": "Main menu",
		"game_over": "GAME OVER",
	},
}


static func text(key: String, language: String = "ru") -> String:
	var lang := language if DICTIONARY.has(language) else "ru"
	return str(DICTIONARY[lang].get(key, key))
