class_name HeroBook
extends RefCounted
## Справочник героев и генератор. Тексты и списки лежат в data/heroes/heroes.json, здесь правила выбора билда.

const FRONT_ROLES: Array = ["Перехват", "Охотник", "Помощь фронту"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Region.read_json("res://data/heroes/heroes.json")
	return _data


static func kind(id: String) -> Dictionary:
	return data()["classes"][id]


static func temper(id: String) -> Dictionary:
	return data()["traits"][id]


## Что можно выбрать в билде: [ключ, название, варианты]. Зависимые ветви считаются от уже выбранного.
static func choices(id: String, build: Dictionary) -> Array[Array]:
	var role: String = build.get("role", "")
	match id:
		"guard": return [["wp", "Оружие", ["Меч и щит", "Копьё и щит", "Молот и щит"]]]
		"bers": return [["way", "Нрав в бою", ["Неистовый", "Хладнокровный"]], ["wp", "Оружие", ["Двуручный меч", "Секира"]]]
		"wind", "spell": return [["role", "Роль", FRONT_ROLES]]
		"blade": return [["role", "Роль", FRONT_ROLES], ["way", "Манера", ["Контратака", "Нападение"]]]
		"quiet": return [["role", "Роль", FRONT_ROLES.slice(0, 2)]]
		"pala": return [["role", "Роль", ["Бастион", "Штурмовик"]], ["way", "Путь", ["Каратель", "Вестник"] if role == "Штурмовик" else ["Щит богини", "Вестник"]]]
		"priest":
			var ways: Array = ["Изгоняющий"] if role == "Урон" else ["Целитель", "Благословитель"]
			var first: String = build.get("way", "") if ways.has(build.get("way", "")) else ways[0]
			return [["role", "Роль", ["Поддержка", "Урон"]], ["way", "Первая ветвь", ways], ["way2", "Вторая ветвь", ["Целитель", "Благословитель", "Изгоняющий"].filter(func(w: String) -> bool: return w != first)]]
		"red": return [["role", "Роль", ["Урон", "Поддержка"]], ["way", "Школа", ["Сокрушитель"] if role == "Поддержка" else ["Поджигатель", "Громовержец", "Сокрушитель"]]]
		"frost": return [["role", "Роль", ["Урон", "Поддержка"]], ["way", "Школа", ["Хранитель", "Мастер печатей"] if role == "Поддержка" else ["Ледяной резчик"]]]
	return []


## Исправляет ветви, которые больше не подходят к выбранной роли.
static func fix(id: String, build: Dictionary) -> void:
	for i: int in 3:
		for g: Array in choices(id, build):
			if not (g[2] as Array).has(build.get(g[0], "")):
				build[g[0]] = g[2][0]


## Случайный герой. Порядок бросков тот же, что в демке, менять его нельзя: собьются зёрна походов.
static func make(dice: Dice, no_kinds: Array = [], no_names: Array = []) -> Hero:
	var h: Hero = Hero.new()
	var kinds: Array = data()["classes"].keys().filter(func(k: String) -> bool: return not no_kinds.has(k))
	h.kind = dice.pick(kinds)
	h.people = dice.pick(kind(h.kind)["peoples"])
	h.sex = "m" if dice.roll() < 0.5 else "f"
	var names: Array = data()["names"][h.people][h.sex]
	var free: Array = names.filter(func(n: String) -> bool: return not no_names.has(n))
	h.name = dice.pick(names if free.is_empty() else free)
	for i: int in 3:
		for g: Array in choices(h.kind, h.build):
			if not (g[2] as Array).has(h.build.get(g[0], "")):
				h.build[g[0]] = dice.pick(g[2])
	h.id = int(dice.roll() * 1e9)
	fix(h.kind, h.build)
	h.temper = dice.pick(data()["traits"].keys())
	h.fatigue = 4 + int(dice.roll() * 10.0)
	h.charm = "перчатка" if dice.roll() < 0.5 else "кольцо"
	return h


## Трое на выбор в Палате. Одно зерно — одни и те же трое.
static func starters(dice_seed: int) -> Array[Hero]:
	var dice: Dice = Dice.new(dice_seed)
	var all: Array[Hero] = []
	for i: int in 3:
		all.append(make(dice, all.map(func(h: Hero) -> String: return h.kind), all.map(func(h: Hero) -> String: return h.name)))
	return all
