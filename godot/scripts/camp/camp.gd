class_name Camp
extends RefCounted
## Привал: лечение, разговоры, особый вечер и сон. Пока отряд не лёг, часы стоят.

const SLEEP_HOURS: float = 8.0
const SLEEP_SECONDS: float = 15.0

static var _data: Dictionary = {}

var roof: bool = false           # под крышей спится лучше
var talked: Array[int] = []
var cured: bool = false          # лекарь уже помог в этот привал
var slept: float = 0.0
var evening: String = ""         # особый вечер, который ждёт решения
var asleep: bool = false
var sleep_time: float = 0.0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Region.read_json("res://data/camp/evenings.json")
	return _data


static func pitch(under_roof: bool, s: JourneyState) -> Camp:
	var c: Camp = Camp.new()
	c.roof = under_roof
	var grief: bool = not s.party.dead.is_empty() and not s.log.has("eveEmpty")
	if grief or (data()["camps"] as Array).any(func(n: float) -> bool: return int(n) == s.nights):
		var fit: Array = data()["evenings"].keys().filter(func(k: String) -> bool: return not s.evenings.has(k) and _fits(data()["evenings"][k]["when"], s))
		if not fit.is_empty() and s.evenings.size() < int(data()["most"]):
			c.evening = "empty" if fit[0] == "empty" else str(s.dice.pick(fit))
	return c


static func _fits(when: Dictionary, s: JourneyState) -> bool:
	return not ((when.has("dead") and s.party.dead.is_empty())
		or (when.has("not_flag") and s.log.has(when["not_flag"]))
		or (when.has("alone") and s.party.heroes.size() != 1)
		or (when.has("company") and s.party.heroes.size() < 2)
		or (when.has("road") and not s.route.any(func(r: String) -> bool: return r.begins_with(when["road"]))))


## Решение в особый вечер. Возвращает title, text, marks.
func choose_evening(index: int, s: JourneyState) -> Dictionary:
	if evening == "":
		return {}
	var e: Dictionary = data()["evenings"][evening]
	var o: Dictionary = e["options"][index]
	s.evenings.append(evening)
	evening = ""
	var marks: Array[Array] = s.party.apply(o["effects"])
	if e.has("flag"):
		s.log.flags[e["flag"]] = 1
	s.log.write(e["title"], o["result"])
	return {"title": e["title"], "text": o["result"], "marks": marks}


func can_talk(h: Hero) -> bool:
	return h.talks < 3 and not talked.has(h.id)


func talk(h: Hero, s: JourneyState) -> String:
	var line: String = h.voice(HeroBook.temper(h.temper)["talks"][h.talks])
	h.talks += 1
	talked.append(h.id)
	h.cheer(8.0)
	s.log.write("Разговор с " + h.case_of("ins"), line)
	return line


static func healer(s: JourneyState) -> Hero:
	for h: Hero in s.party.heroes:
		if h.is_healer():
			return h
	return null


## by_healer — без лекарств, один раз за привал.
func cure(h: Hero, by_healer: bool, s: JourneyState) -> void:
	if h.wound.is_empty() or (cured if by_healer else s.party.med < 1):
		return
	if by_healer:
		cured = true
	else:
		s.party.med -= 1
	h.wound["need"] = int(h.wound["need"]) - 1
	if int(h.wound["need"]) <= 0:
		h.wound = {}
		s.log.write("У %s больше нет ран" % h.case_of("gen"))


func lie_down() -> void:
	asleep = true
	sleep_time = 0.0


## Сон идёт одним темпом на любой скорости дороги. true — выспались.
func rest(seconds: float, s: JourneyState) -> bool:
	var h: float = minf(seconds * SLEEP_HOURS / SLEEP_SECONDS, SLEEP_HOURS - sleep_time)
	sleep_time += h
	s.spend(h, Party.Pace.SLEEP)
	s.party.tire(-(12.0 if roof else 10.0) * h * (.7 if s.party.hungry else 1.0))
	return sleep_time >= 7.999


## Подъём, полный или ранний. Возвращает title, text, marks.
func get_up(s: JourneyState) -> Dictionary:
	var h: float = sleep_time
	asleep = false
	slept += h
	var full: bool = h > 5.9
	var marks: Array[Array] = []
	for p: Hero in s.party.heroes:
		p.cheer(4.0 if full else -3.0)
		if full and not p.wound.is_empty():
			p.wound["nights"] = int(p.wound["nights"]) - 1
			if int(p.wound["nights"]) <= 0:
				p.wound = {}
				marks.append([true, "У %s затянулась рана" % p.case_of("gen")])
	var text: String = "Ночь прошла спокойно. Роса, холодный котелок, хорошая дорога впереди." if full else "Подняли рано. Кто-то ищет второй сапог и молчит."
	if full and not roof and s.party.food > 1 and s.dice.roll() < .07:
		s.party.food -= 1
		text = "Ночью приходила лиса. Следы ведут к мешку с провизией и обратно, уже увереннее."
		marks.append([false, "Провизия −1"])
	s.log.write("Утро" if full else "Ранний подъём", "Сон %s." % Words.hours(h))
	marks.push_front([s.party.fatigue() < 40.0, "Усталость %d" % int(floorf(s.party.fatigue() + .5))])
	marks.push_front([full, "Сон " + Words.hours(h)])
	return {"title": "Отряд проснулся" if full else "Ранний подъём", "text": text, "marks": marks}


func save() -> Dictionary:
	return {"roof": roof, "talked": talked.duplicate(), "cured": cured, "slept": slept, "evening": evening}


static func from(d: Dictionary) -> Camp:
	var c: Camp = Camp.new()
	c.roof = d["roof"]
	c.talked.assign((d["talked"] as Array).map(func(v: float) -> int: return int(v)))
	c.cured = d["cured"]
	c.slept = d["slept"]
	c.evening = d["evening"]
	return c
