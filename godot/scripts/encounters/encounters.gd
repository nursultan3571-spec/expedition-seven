class_name Encounters
extends RefCounted
## Встречи: что и где случается, из чего выбирать, чем кончилось. Сцены и числа — в data/encounters.
## Отметка о прохождении ставится вместе с наградой, поэтому второй раз ни сцена, ни награда не выпадут.

signal opened                    # на дороге или в поселении кто-то ждёт решения

var rules: Dictionary
var scenes: Dictionary
var done: Dictionary = {}        # сцена → номер выбора
var passed: Dictionary = {}      # места на дороге, которые уже сработали: "e3a:0"
var missed: Dictionary = {}      # сцена → подклассы, которых не хватило
var recruits: Dictionary = {}    # место или дорога → Array[Hero]
var fair: String = ""            # какая сцена на ярмарке в этот раз
var pending: Dictionary = {}     # {"scene": id} или {"recruit": где, "text": номер}
var fights: int = 0


func _init(chapter: String) -> void:
	rules = Region.read_json("res://data/encounters/%s.json" % chapter)
	scenes = Region.read_json("res://data/encounters/%s_events.json" % chapter)["events"]


## Сцены, которые рисуются на местности дороги, а не на своей.
func ground_of(id: String, s: JourneyState) -> String:
	return s.trip.roads[s.road]["ground"] if s.on_road() and (rules["road_scenes"] as Array).has(id) else str(scenes[id]["ground"])


# ---- на дороге ----

## Отряд дошёл до доли пути along. true — случилась встреча, дальше идти рано.
func walk(s: JourneyState) -> bool:
	var slots: Array = rules["slots"].get(s.road, [])
	for i: int in slots.size():
		var key: String = "%s:%d" % [s.road, i]
		if not passed.has(key) and s.along >= float(slots[i][0]):
			passed[key] = 1
			var met: Dictionary = _what(slots[i][1], s)
			if not met.is_empty():
				open(met)
				return true
	return false


func open(what: Dictionary) -> void:
	pending = what
	opened.emit()


func _what(kind: String, s: JourneyState) -> Dictionary:
	if kind == "recruit_or_peace":
		kind = "recruit" if s.dice.roll() < .5 else "peace"
	match kind:
		"peace": return _peace(s)
		"fight": return _once(rules["fights"][s.road])
		"recruit":
			if not recruits.has(s.road):
				recruits[s.road] = [_recruit(s)]
			return {"recruit": s.road, "text": s.dice.index((rules["recruit_texts"] as Array).size())}
		"courier": return {"scene": "q3"} if s.log.has("q2") and not done.has("q3") else _peace(s)
		"echo":
			for e: Array in rules["echoes"]:
				if s.log.has(e[0]):
					return _once(e[1])
	return {}


func _once(id: String) -> Dictionary:
	return {} if done.has(id) else {"scene": id}


func _peace(s: JourneyState) -> Dictionary:
	var left: Array = (rules["pools"].get(s.road, []) as Array).filter(func(id: String) -> bool: return not done.has(id))
	var weights: Array = left.map(func(id: String) -> float: return weight(id, s))
	var r: float = s.dice.roll() * weights.reduce(func(a: float, w: float) -> float: return a + w, 0.0)
	for i: int in left.size():
		if weights[i] > 0.0:
			r -= weights[i]
			if r <= 0.0:
				return {"scene": left[i]}
	return {}


## Во сколько раз чаще или реже выпадает сцена при нынешнем состоянии отряда.
func weight(id: String, s: JourneyState) -> float:
	var w: float = 1.0
	for q: Dictionary in rules["weights"]:
		if (q["ids"] as Array).has(id):
			var yes: bool
			match q.get("over", q.get("below")):
				"fatigue": yes = s.party.fatigue() > float(q["than"])
				"night": yes = s.night() > float(q["than"])
				"food_per_hero": yes = s.party.food < s.party.heroes.size() * float(q["than"])
			w *= float(q["yes"] if yes else q["no"])
	return w


func _recruit(s: JourneyState, also: Array = []) -> Hero:
	var kinds: Array = (s.party.heroes + also).map(func(h: Hero) -> String: return h.kind)
	var names: Array = s.party.met.map(func(d: Dictionary) -> String: return d["name"])
	for list: Array in [also] + recruits.values():
		names.append_array(list.map(func(h: Hero) -> String: return h.name))
	return HeroBook.make(s.dice, kinds, names)


# ---- в поселении ----

## Отряд пришёл в поселение: кто здесь ищет дорогу и что сегодня на ярмарке. Повторный вызов ничего не меняет.
func settle_in(s: JourneyState) -> void:
	var p: Dictionary = s.trip.places[s.place]
	if fair == "" and stop_list(s.place).any(func(q: Dictionary) -> bool: return q["id"] == "fair"):
		fair = s.dice.pick(rules["fair"])
	if p.has("recruits") and not recruits.has(s.place):
		var many: int = int(p["recruits"][0]) + int(s.dice.roll() < float(p["recruits"][1]))
		var list: Array = []
		for i: int in many:
			list.append(_recruit(s, list))
		recruits[s.place] = list


func stop_list(place: String) -> Array:
	return rules["stops"].get(place, [])


## Сцены, доступные в поселении: [имя сцены, подпись].
func at_stop(s: JourneyState) -> Array[Array]:
	var out: Array[Array] = []
	for q: Dictionary in stop_list(s.place):
		var id: String = fair if q["id"] == "fair" else str(q["id"])
		if not done.has(id) and (not q.has("flag") or s.log.has(q["flag"])):
			out.append([id, q.get("text", scenes[id]["title"])])
	return out


func forget_recruit(h: Hero) -> void:
	for k: String in recruits:
		recruits[k] = (recruits[k] as Array).filter(func(c: Hero) -> bool: return c.id != h.id)


# ---- сцена ----

func text_of(id: String, s: JourneyState) -> String:
	var e: Dictionary = scenes[id]
	if e.has("by_night"):
		for q: Array in e["by_night"]:
			if s.night() > float(q[0]):
				return str(e["text"]) % str(q[1])
	return e["text"]


## Кто из спутников отзовётся на встречу: сначала по подклассу, потом по характеру.
func voice_of(id: String, s: JourneyState) -> String:
	var v: Dictionary = scenes[id].get("voices", {})
	var mates: Array[Hero] = s.party.heroes.slice(1)
	for h: Hero in mates:
		if v.has(h.kind):
			return h.says(v[h.kind])
	for h: Hero in mates:
		if v.has(h.temper):
			return h.says(v[h.temper])
	return ""


## Доступные варианты: index, option, hero — кто открыл вариант, poor — не хватает запасов.
func options(id: String, s: JourneyState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Array = scenes[id]["options"]
	for i: int in all.size():
		var o: Dictionary = all[i]
		var who: Hero = _who(o, s)
		if o.has("for") and who == null:
			missed[id] = o["for"]
			continue
		out.append({"index": i, "option": o, "hero": who, "poor": not s.party.has(o.get("need", {}))})
	return out


func _who(o: Dictionary, s: JourneyState) -> Hero:
	if o.has("for"):
		for h: Hero in s.party.heroes:
			if (o["for"] as Array).has(h.kind):
				return h
	return null


## Цена решения словами, для подписи на кнопке.
static func price(o: Dictionary) -> String:
	var p: PackedStringArray = []
	var fx: Dictionary = o.get("effects", {})
	if o.has("hours"):
		p.append(Words.hours(o["hours"]))
	for k: String in o.get("need", {}):
		var v: int = int(o["need"][k])
		p.append(Words.coins(v) if k == "coin" else ("лекарства: %d" % v if k == "med" else Words.portions(v)))
	if float(fx.get("fatigue", 0)) > 0.0:
		p.append("усталость +%d" % int(fx["fatigue"]))
	if float(fx.get("mood", 0)) < 0.0:
		p.append("испортит настрой")
	if o.has("risk"):
		p.append("есть риск")
	return Words.capital(", ".join(p))


## Решение принято. fight — чем кончился бой: "" без боя, "win" или "retreat".
## Возвращает title, text, says — реплика спутника, marks — метки [к лучшему ли, текст].
func settle(id: String, index: int, s: JourneyState, fight: String = "") -> Dictionary:
	if done.has(id):
		return {}
	var o: Dictionary = scenes[id]["options"][index]
	var who: Hero = _who(o, s)
	var bad: bool = fight == "" and o.has("risk") and s.dice.roll() < float(o["risk"]["chance"])
	var fx: Dictionary = o["risk"]["effects"] if bad else o.get("effects", {})
	done[id] = index
	pending = {}
	var hours: float = float(o.get("hours", 0.0)) + (0.0 if fight != "" else float(fx.get("hours", 0.0)))
	if hours > 0.0:
		s.spend(hours)
	var text: String = o["risk"]["result"] if bad else o["result"]
	if who != null:
		text = who.fill(text)
	var marks: Array[Array]
	if fight == "retreat":
		text = o["retreat_result"]
		var lost: Dictionary = (o.get("retreat", {}) as Dictionary).duplicate()
		lost.merge({"fatigue": 10, "food": -mini(2, s.party.food), "mood": -5}, true)
		marks = s.party.apply(lost)
	else:
		marks = s.party.apply(o.get("win", {}) if fight == "win" else fx)
	var echo: Dictionary = _react(o.get("leaning", ""), s)
	if hours > 0.0:
		marks.push_front([not bad, "Прошло " + Words.hours(hours)])
	s.log.write(scenes[id]["title"], "%s. %s" % [o["text"], text])
	marks.append_array(echo["marks"])
	return {"title": scenes[id]["title"], "text": text, "says": echo["says"], "marks": marks, "good": not bad and fight != "retreat"}


## Спутникам нравится или не нравится решение.
func _react(leaning: String, s: JourneyState) -> Dictionary:
	var marks: Array[Array] = []
	var says: PackedStringArray = []
	if leaning != "":
		for h: Hero in s.party.heroes.slice(1):
			var t: Dictionary = HeroBook.temper(h.temper)
			var glad: bool = t["likes"] == leaning
			if glad or t["dislikes"] == leaning:
				h.cheer(6.0 if glad else -6.0)
				marks.append([glad, h.name + (" одобряет" if glad else " не одобряет")])
				says.append(h.says(s.loose.pick(t["says_like" if glad else "says_dislike"])))
	return {"marks": marks, "says": says[s.loose.index(says.size())] if not says.is_empty() else ""}


func save() -> Dictionary:
	var list: Dictionary = {}
	for k: String in recruits:
		list[k] = (recruits[k] as Array).map(func(h: Hero) -> Dictionary: return h.save())
	return {"done": done.duplicate(), "passed": passed.duplicate(), "missed": missed.duplicate(true), "recruits": list, "fair": fair, "pending": pending.duplicate(), "fights": fights}


func restore(d: Dictionary) -> void:
	for k: String in ["done", "passed", "missed"]:
		set(k, (d[k] as Dictionary).duplicate(true))
	recruits = {}
	for k: String in d["recruits"]:
		recruits[k] = (d["recruits"][k] as Array).map(func(h: Dictionary) -> Hero: return Hero.from(h))
	fair = d["fair"]
	pending = (d["pending"] as Dictionary).duplicate()
	fights = int(d["fights"])
	# запись могла быть сделана до правки данных: сцены, которых больше нет, пропускаем
	if not scenes.has(fair):
		fair = ""
	if pending.has("scene") and not scenes.has(pending["scene"]):
		pending = {}
	for k: String in missed.keys():
		if not scenes.has(k):
			missed.erase(k)
