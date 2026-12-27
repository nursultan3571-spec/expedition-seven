class_name Party
extends RefCounted
## Отряд: герои, припасы, усталость и настрой. Первый в списке — лидер. Запасных нет.

enum Pace { STAND, WALK, SLEEP }

const MOST: int = 3              # лидер и двое

var log: Chronicle
var heroes: Array[Hero] = []
var coin: int = 0
var food: int = 0
var med: int = 0
var eaten: float = 0.0           # начатая порция, доля
var hungry: bool = false
var prep: String = ""            # к чему готовы в ближайшем бою
var hired: Array[int] = []       # кого уже брали: второй раз не нанять
var met: Array[Dictionary] = []  # name, kind, hour
var left: Array[Dictionary] = [] # name, kind, hour, why
var dead: Array[Dictionary] = [] # name, kind, hour, where
var headless: bool = false       # лидер погиб, нужен новый


func _init(chronicle: Chronicle) -> void:
	log = chronicle


func leader() -> Hero:
	return heroes[0]


func is_full() -> bool:
	return heroes.size() >= MOST


func by_id(id: int) -> Hero:
	for h: Hero in heroes:
		if h.id == id:
			return h
	return null


func fatigue() -> float:
	var sum: float = 0.0
	for h: Hero in heroes:
		sum += h.fatigue
	return sum / maxi(1, heroes.size())


func tire(by: float) -> void:
	for h: Hero in heroes:
		h.tire(by)


func cheer(by: float) -> void:
	for h: Hero in heroes:
		h.cheer(by)


## Всем, кроме лидера: решение принимал он.
func cheer_others(by: float) -> void:
	for i: int in range(1, heroes.size()):
		heroes[i].cheer(by)


## Прошло hours часов. night — глубокая ночь, идти тяжелее.
func pass_time(hours: float, pace: Pace, night: bool) -> void:
	for h: Hero in heroes:
		if pace != Pace.SLEEP:
			h.tire(hours * ((7.5 if night else 4.5) if pace == Pace.WALK else 1.0) * (1.4 if hungry else 1.0) * (1.0 if h.wound.is_empty() else 1.2))
		if pace == Pace.WALK and (h.fatigue > 80.0 or night):
			h.cheer(-hours * 1.4)
	eaten += heroes.size() * hours / 24.0
	while eaten >= 1.0:
		eaten -= 1.0
		if food > 0:
			food -= 1
			hungry = false
		else:
			if not hungry:
				log.write("Припасы кончились", "Дальше идти труднее.")
			hungry = true
			tire(6.0)
			cheer(-5.0)
	if food > 0:
		hungry = false


func has(need: Dictionary) -> bool:
	return need.keys().all(func(k: String) -> bool: return int(get(k)) >= int(need[k]))


## Последствия решения. Возвращает метки для карточки: [к лучшему ли, текст].
func apply(fx: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	for q: Array in [["food", "Провизия"], ["coin", "Казна"], ["med", "Лекарства"]]:
		var v: int = int(fx.get(q[0], 0))
		if v != 0:
			set(q[0], maxi(0, int(get(q[0])) + v))
			out.append([v > 0, "%s %s" % [q[1], _signed(v)]])
	var f: int = int(fx.get("fatigue", 0))
	if f != 0:
		tire(f)
		out.append([f < 0, "Усталость " + _signed(f)])
	var m: int = int(fx.get("mood", 0))
	if m != 0:
		cheer(m)
		out.append([m > 0, "Настрой " + _signed(m)])
	if fx.has("prep"):
		prep = fx["prep"]
		out.append([true, Battle.data()["preps"][prep]["text"]])
	if fx.has("discovery") and log.find(fx["discovery"]):
		out.append([true, "Открытие"])
	for flag: String in fx.get("flags", []):
		log.flags[flag] = 1
	return out


static func _signed(v: int) -> String:
	return ("+%d" if v > 0 else "−%d") % absi(v)


## Единственный вход в отряд. Четвёртый без явной замены не пройдёт, лидера заменить нельзя.
## replace — id того, кто уходит насовсем, -1 — никто.
func hire(h: Hero, where: String, replace: int = -1) -> bool:
	if hired.has(h.id):
		return false
	if replace != -1:
		var out: Hero = by_id(replace)
		if out == null or out == leader():
			return false
		heroes.erase(out)
		left.append({"name": out.name, "kind": out.kind, "why": "отпущен ради замены", "hour": log.hour})
		log.write("%s уходит своей дорогой" % out.name, "Место в отряде занимает другой спутник.")
	if is_full():
		return false
	h.joined = log.hour
	hired.append(h.id)
	heroes.append(h)
	met.append({"name": h.name, "kind": h.kind, "hour": log.hour})
	log.write("%s в отряде" % h.name, "%s. %s." % [h.title(), where])
	return true


## Спутник, у которого кончилось терпение, уходит. Возвращает его или null.
func lose_patience() -> Hero:
	for i: int in range(1, heroes.size()):
		var h: Hero = heroes[i]
		if h.mood <= 6.0:
			heroes.remove_at(i)
			left.append({"name": h.name, "kind": h.kind, "why": "недовольство", "hour": log.hour})
			log.write("%s уходит" % h.name, "Слишком много недовольства на одной дороге.")
			return h
	return null


func bury(h: Hero, where: String) -> void:
	if h == leader():
		headless = true
	heroes.erase(h)
	dead.append({"name": h.name, "kind": h.kind, "hour": log.hour, "where": where})


func lead_by(id: int) -> void:
	var h: Hero = by_id(id)
	if h == null:
		return
	heroes.erase(h)
	heroes.push_front(h)
	headless = false
	log.write("%s принимает грамоту" % h.name, "У отряда новый лидер.")


func save() -> Dictionary:
	return {"heroes": heroes.map(func(h: Hero) -> Dictionary: return h.save()), "coin": coin, "food": food, "med": med, "eaten": eaten, "hungry": hungry, "prep": prep, "hired": hired.duplicate(), "met": met.duplicate(true), "left": left.duplicate(true), "dead": dead.duplicate(true), "headless": headless}


func restore(d: Dictionary) -> void:
	heroes.assign((d["heroes"] as Array).map(func(h: Dictionary) -> Hero: return Hero.from(h)))
	for k: String in ["coin", "food", "med"]:
		set(k, int(d[k]))
	eaten = d["eaten"]
	hungry = d["hungry"]
	prep = d["prep"]
	headless = d["headless"]
	hired.assign((d["hired"] as Array).map(func(v: float) -> int: return int(v)))
	met.assign((d["met"] as Array).duplicate(true))
	left.assign((d["left"] as Array).duplicate(true))
	dead.assign((d["dead"] as Array).duplicate(true))
