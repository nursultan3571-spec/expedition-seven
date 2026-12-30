class_name JourneyState
extends RefCounted
## Правила похода и всё, что с отрядом было. Картинки здесь нет: показ слушает сигналы и читает поля.
## Сам владеет дорогой и временем, остальное держат части: party, log, meetings, camp.
## Время идёт только в пути, во сне и когда решение стоит часов.

signal set_out(road: String)     # вышли на дорогу
signal arrived(place: String)    # пришли на остановку, развилку или к выходу
signal met                       # кто-то ждёт решения, что именно — в meetings.pending
signal evening                   # пора решить, ночевать ли
signal camped
signal rose(note: Dictionary)    # отряд проснулся: title, text, marks
signal left_camp
signal whispered(text: String)   # тихая реплика в пути
signal checkpoint(slot: String)  # пора записать поход: auto — после решения, stop — на стоянке

enum Mode { STOP, FORK, ROAD, EVENING, CAMP, END, DEAD }

const FORMAT: int = 1
const NIGHTFALL: float = 20.5
const STEP: float = 0.04         # часов за один шаг расчёта, как в демке
const PARTY_SPEAKS: float = 0.35

var trip: JourneyData
var dice: Dice = Dice.new()      # всё, что меняет поход
var loose: Dice = Dice.new()     # реплики и зерно боя: на сверку не влияют
var log: Chronicle = Chronicle.new()
var party: Party = Party.new(log)
var meetings: Encounters
var camp: Camp                   # есть только на привале

var mode: Mode = Mode.STOP
var place: String = ""
var road: String = ""
var along: float = 0.0           # доля дороги от начала, 0..1
var back: bool = false           # идём назад, к прошлой развилке
var hour: float = 8.0:           # с полуночи первого дня
	set(v):
		hour = v
		log.hour = v
var route: Array[String] = []    # пройденные дороги по порядку, без повторов
var seen: Array[String] = []     # места, где отряд был
var forks: int = 0
var nights: int = 0              # сколько раз вставали лагерем
var evenings: Array[String] = [] # особые вечера, которые уже были
var last_fork: String = ""
var returned: Array[String] = [] # к этим развилкам уже возвращались
var first_leader: String = ""
var note: String = ""            # что сказать при входе в поселение, один раз

var _trail: Array[String] = []   # дороги после последней развилки
var _way_back: Array[String] = []
var _ask_at: float = NIGHTFALL   # когда спросить о ночлеге
var _tired_ask_at: float = 0.0
var _after_camp: Mode = Mode.ROAD
var _say_in: float = 0.0
var _said: Array[String] = []


## Новый поход с выбранным лидером. dice_seed — зерно, из которого выпали трое на выбор.
static func begin(journey: JourneyData, leader: Hero, dice_seed: int) -> JourneyState:
	var s: JourneyState = JourneyState.new(journey)
	s.dice.state = ((dice_seed ^ 0x55aa) + Dice.STEP) & Dice.WORD
	leader.joined = s.hour
	s.party.heroes.append(leader)
	s.party.hired.append(leader.id)
	s.party.met.append({"name": leader.name, "kind": leader.kind, "hour": s.hour})
	s.first_leader = leader.name
	s.log.write("Поход начинается", "%s, %s, выходит из Северной Палаты Дорог." % [leader.name, leader.title().to_lower()])
	return s


func _init(journey: JourneyData) -> void:
	trip = journey
	place = trip.start
	seen.append(place)
	hour = trip.start_hour
	meetings = Encounters.new(trip.data["id"])
	meetings.opened.connect(met.emit)
	loose.state = randi()


func day() -> int:
	return Words.day(hour)


func hour_of_day() -> float:
	return fposmod(hour, 24.0)


## Насколько темно: 0 днём, 1 глубокой ночью.
func night() -> float:
	var h: float = hour_of_day()
	if h < 4.5 or h > 22.0:
		return 1.0
	if h < 7.0:
		return 1.0 - (h - 4.5) / 2.5
	return (h - 18.5) / 3.5 if h > 18.5 else 0.0


## Отряд сейчас на дороге, даже если стоит лагерем у обочины.
func on_road() -> bool:
	return mode == Mode.ROAD or mode == Mode.EVENING or (mode == Mode.CAMP and _after_camp == Mode.ROAD)


## Местность вокруг: этой дороги или той, по которой пришли.
func ground() -> String:
	return trip.roads[road if on_road() else route.back()]["ground"] if on_road() or not route.is_empty() else "town"


func where() -> String:
	return str(trip.roads[road]["name"] if on_road() else trip.places[place]["name"])


func spend(hours: float, pace: Party.Pace = Party.Pace.STAND) -> void:
	hour += hours
	party.pass_time(hours, pace, night() > .6)


## speed — ускорение дороги. Сон всегда идёт одним темпом.
func advance(seconds: float, speed: float) -> void:
	if mode == Mode.CAMP:
		if camp.asleep and camp.rest(seconds, self):
			get_up()
	elif mode == Mode.ROAD and meetings.pending.is_empty() and not party.headless:
		_walk(seconds * speed / trip.seconds_per_hour, speed)


func _walk(hours: float, speed: float) -> void:
	var total: float = float(trip.roads[road]["hours"])
	var left: float = hours
	while left > 0.0:
		var h: float = minf(STEP, left)
		left -= h
		spend(h, Party.Pace.WALK)
		along += h / total * (-1.0 if back else 1.0) * (.72 if party.fatigue() > 88.0 else 1.0)
		if not back and meetings.walk(self):
			checkpoint.emit("auto")
			return
		if along >= 1.0 or along <= 0.0:
			_arrive()
			return
		if hour >= _ask_at or (party.fatigue() > 82.0 and hour > _tired_ask_at):
			_ask_at = hour + 3.0
			_tired_ask_at = hour + 4.0
			mode = Mode.EVENING
			evening.emit()
			return
	_say_in -= hours
	if _say_in <= 0.0:
		# на ускорении реплики реже, иначе их не успеть прочитать
		_say_in = float(trip.data["whisper_every"]) * (4.0 if speed > 3.0 else (2.0 if speed > 1.0 else 1.0))
		whispered.emit(_whisper())


func _whisper() -> String:
	if party.heroes.size() > 1 and loose.roll() < PARTY_SPEAKS:
		var h: Hero = party.heroes[1 + loose.index(party.heroes.size() - 1)]
		var line: String = "%s %s" % [h.name, HeroBook.temper(h.temper)["whisper"]]
		if not _said.has(line):
			return _remember(line)
	var all: Array = trip.data["whispers"][trip.roads[road]["ground"]]
	if night() > .3:
		all = all.filter(func(t: String) -> bool: return not (trip.data["day_only"] as Array).has(t))
	var fresh: Array = all.filter(func(t: String) -> bool: return not _said.has(t))
	if fresh.is_empty():      # всё уже звучало: повторяем, но не последнюю реплику
		fresh = all.filter(func(t: String) -> bool: return all.size() == 1 or t != _said.back())
	return _remember(loose.pick(fresh))


func _remember(line: String) -> String:
	_said.append(line)
	if _said.size() > 5:
		_said.pop_front()
	return line


func _arrive() -> void:
	var at: String = trip.roads[road]["from" if back else "to"]
	if back and not _way_back.is_empty():
		_set_road(_way_back.pop_front(), true)
		return
	place = at
	var first: bool = not seen.has(at)
	if first:
		seen.append(at)
	var p: Dictionary = trip.places[at]
	if trip.is_exit(at):
		mode = Mode.END
		if log.has(p["letter"]):
			log.finds.append("Письмо доставлено адресату лично")
		log.write("Граница региона", "Впереди %s." % p["name"])
		checkpoint.emit("auto")
		arrived.emit(at)
		return
	var stop: bool = p["type"] == "stop"
	if first and stop:
		log.write(p["name"], "Отряд на месте.")
	mode = Mode.STOP if stop else Mode.FORK
	if stop and at != trip.start:
		var gone: Hero = party.lose_patience()
		if gone != null:
			note = "%s прощается и остаётся здесь. Дорога с вами оказалась слишком тяжёлой." % gone.name
	if back:
		returned.append(at)
		last_fork = ""
		_trail.clear()
		log.write(p["name"], "Отряд вернулся. Второго возврата сюда не будет.")
	if stop:
		meetings.settle_in(self)
	checkpoint.emit("auto")
	checkpoint.emit("stop")
	arrived.emit(at)


func _set_road(id: String, backwards: bool) -> void:
	road = id
	back = backwards
	along = 1.0 if backwards else 0.0
	mode = Mode.ROAD
	_say_in = float(trip.data["whisper_first"])
	set_out.emit(id)


func _depart(id: String) -> void:
	_trail.append(id)
	if not route.has(id):
		route.append(id)
	_set_road(id, false)
	checkpoint.emit("auto")


## Поставить отряд прямо на дорогу, минуя путь до неё: для образцов рисунков и проверок.
func place_at(id: String, share: float, at_hour: float) -> void:
	place = trip.roads[id]["from"]
	route = [id]
	road = id
	back = false
	along = share
	mode = Mode.ROAD
	hour = at_hour
	_ask_at = 1e9
	_tired_ask_at = 1e9
	for i: int in 9:
		meetings.passed["%s:%d" % [id, i]] = 1


## Палата выдаёт грамоту, казну и припасы. Второй раз не выдаёт.
func take_grant() -> void:
	var g: Dictionary = trip.places[place].get("grant", {})
	if mode != Mode.STOP or g.is_empty() or log.has("grant"):
		return
	log.flags["grant"] = 1
	party.coin += int(g["coin"])
	party.food += int(g["food"])
	party.med += int(g["med"])
	log.write("Грамота Палаты", "Получены казна и припасы.")


## С остановки: дальше по единственной дороге или к выбору, если дорог несколько.
func go_on() -> void:
	if mode != Mode.STOP:
		return
	take_grant()
	if trip.choices(place).is_empty():
		_depart(trip.places[place]["next"])
	else:
		mode = Mode.FORK
		checkpoint.emit("auto")


## От последней развилки обратно в стан.
func stay() -> void:
	if mode == Mode.FORK and trip.places[place]["type"] == "stop":
		mode = Mode.STOP


func take(id: String) -> void:
	if mode != Mode.FORK or not trip.choices(place).has(id):
		return
	last_fork = "" if trip.is_last_fork(place) else place
	_trail.clear()
	forks += 1
	log.write(trip.roads[id]["name"], "Дорога выбрана.")
	_depart(id)


func can_return() -> bool:
	return (mode == Mode.STOP or mode == Mode.FORK) and last_fork != "" and last_fork != place and not returned.has(last_fork)


## Назад на одну развилку, вторая попытка туда же не даётся.
func go_back() -> void:
	if not can_return():
		return
	_way_back.assign(_trail)
	_way_back.reverse()
	_trail.clear()
	log.write("Отряд поворачивает назад")
	_set_road(_way_back.pop_front(), true)
	checkpoint.emit("auto")


# ---- люди и лавка ----

## Взять в отряд. replace — id того, кто уйдёт насовсем.
func hire(h: Hero, replace: int = -1) -> bool:
	if not party.hire(h, str(trip.places[place]["name"]) if mode == Mode.STOP else "Встреча на дороге", replace):
		return false
	meetings.forget_recruit(h)
	_road_talk_done()
	return true


func decline(h: Hero) -> void:
	if meetings.pending.has("recruit"):
		log.write("%s остаётся на дороге" % h.name, "Вы разошлись.")
	_road_talk_done()


func _road_talk_done() -> void:
	if meetings.pending.has("recruit"):
		meetings.pending = {}
	checkpoint.emit("auto")


## Цена товара goods[index] из данных похода. Беженцы, которым помогли, договорятся о скидке в стане.
func price(index: int) -> int:
	return ceili(float(trip.data["goods"][index][2]) / (2.0 if is_friend_price() else 1.0))


func is_friend_price() -> bool:
	return place == "k5" and log.has("disc50")


func buy(index: int) -> bool:
	if party.coin < price(index):
		return false
	var g: Array = trip.data["goods"][index]
	party.coin -= price(index)
	party.set(g[0], int(party.get(g[0])) + int(g[1]))
	checkpoint.emit("auto")
	return true


func roof_price() -> int:
	return 0 if place == "k5" and log.has("freeRoof") else party.heroes.size() * 2


# ---- встречи и бой ----

## Выбор в сцене. Возвращает исход для карточки.
func decide(scene: String, option: int) -> Dictionary:
	var r: Dictionary = meetings.settle(scene, option, self)
	checkpoint.emit("auto")
	return r


func fight(scene: String, dice_seed: int = -1) -> Battle:
	return Battle.new(party.heroes, meetings.scenes[scene]["fight"], party.prep, int(loose.roll() * 1e9) if dice_seed < 0 else dice_seed)


## Бой кончился: переносим итог на отряд. Возвращает report и outcome — исход сцены, его нет, если отряд погиб.
func end_fight(battle: Battle, scene: String, option: int) -> Dictionary:
	var r: BattleReport = BattleReport.settle(battle, party, dice, where(), meetings.scenes[scene]["title"])
	meetings.fights += 1
	if party.heroes.is_empty():
		mode = Mode.DEAD
		return {"report": r, "outcome": {}}
	var o: Dictionary = meetings.settle(scene, option, self, "win" if r.won else "retreat")
	checkpoint.emit("auto")
	return {"report": r, "outcome": o}


func lead_by(id: int) -> void:
	party.lead_by(id)
	checkpoint.emit("auto")


# ---- привал ----

func can_camp() -> bool:
	return mode == Mode.EVENING or mode == Mode.FORK or (mode == Mode.STOP and place != trip.start)


func make_camp(roof: bool = false) -> void:
	if not can_camp():
		return
	if roof:
		if party.coin < roof_price():
			return
		party.coin -= roof_price()
	_after_camp = Mode.ROAD if mode == Mode.EVENING else mode
	nights += 1
	mode = Mode.CAMP
	camp = Camp.pitch(roof, self)
	log.write("Ночлег под крышей" if roof else "Лагерь")
	checkpoint.emit("auto")
	camped.emit()


func get_up() -> void:
	if mode != Mode.CAMP or not camp.asleep:
		return
	var n: Dictionary = camp.get_up(self)
	checkpoint.emit("auto")
	rose.emit(n)


func leave_camp() -> void:
	if mode != Mode.CAMP or camp.asleep:
		return
	var h: float = hour_of_day()
	_ask_at = hour - h + NIGHTFALL if h > 4.5 and h < 19.5 else hour + 3.0
	if camp.slept < 2.0 and not (h > 5.0 and h < 17.0):
		party.cheer_others(-3.0)
	mode = _after_camp
	camp = null
	checkpoint.emit("auto")
	if mode != Mode.ROAD:
		checkpoint.emit("stop")
	left_camp.emit()


## Вечером решили идти дальше: усталость и недовольство.
func walk_on() -> void:
	if mode != Mode.EVENING:
		return
	mode = Mode.ROAD
	party.cheer_others(-5.0)
	log.write("Отряд идёт дальше", "Ночлег отложен." if night() > .3 else "Привал отложен.")
	checkpoint.emit("auto")


# ---- запись ----

func save() -> Dictionary:
	return {"format": FORMAT, "chapter": trip.data["id"], "dice": dice.state, "mode": Mode.keys()[mode], "place": place, "road": road, "along": along, "back": back, "hour": hour,
		"route": route.duplicate(), "seen": seen.duplicate(), "forks": forks, "nights": nights, "evenings": evenings.duplicate(), "last_fork": last_fork, "returned": returned.duplicate(),
		"first_leader": first_leader, "note": note, "trail": _trail.duplicate(), "way_back": _way_back.duplicate(), "ask_at": _ask_at, "tired_ask_at": _tired_ask_at, "after_camp": Mode.keys()[_after_camp],
		"party": party.save(), "log": log.save(), "meetings": meetings.save(), "camp": camp.save() if camp != null else {}}


## null, если запись от другой главы или повреждена.
static func from(journey: JourneyData, d: Dictionary) -> JourneyState:
	if int(d.get("format", 0)) != FORMAT or d.get("chapter", "") != journey.data["id"] or not journey.places.has(d["place"]) or not (d["road"] == "" or journey.roads.has(d["road"])):
		return null
	var s: JourneyState = JourneyState.new(journey)
	s.dice.state = int(d["dice"])
	for k: String in ["place", "road", "along", "back", "last_fork", "first_leader", "note"]:
		s.set(k, d[k])
	s.log.restore(d["log"])
	s.hour = d["hour"]
	s.forks = int(d["forks"])
	s.nights = int(d["nights"])
	for q: Array in [["route", s.route], ["seen", s.seen], ["evenings", s.evenings], ["returned", s.returned], ["trail", s._trail], ["way_back", s._way_back]]:
		(q[1] as Array[String]).assign(d[q[0]])
	s._ask_at = d["ask_at"]
	s._tired_ask_at = d["tired_ask_at"]
	s.mode = Mode[d["mode"]]
	s._after_camp = Mode[d["after_camp"]]
	s.party.restore(d["party"])
	s.meetings.restore(d["meetings"])
	if not (d["camp"] as Dictionary).is_empty():
		s.camp = Camp.from(d["camp"])
	return s
