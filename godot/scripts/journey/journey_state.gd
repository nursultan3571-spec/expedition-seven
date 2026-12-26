class_name JourneyState
extends RefCounted
## Правила похода и всё, что с отрядом было. Картинки здесь нет: показ слушает сигналы и читает поля.
## Время идёт только в пути и во сне. Поля простые, чтобы их можно было сохранить.

signal set_out(road: String)     # вышли на дорогу
signal arrived(place: String)    # пришли на остановку, развилку или к выходу
signal evening                   # пора решить, ночевать ли
signal woke
signal whispered(text: String)   # тихая реплика в пути

enum Mode { STOP, FORK, ROAD, EVENING, CAMP, END }

const SLEEP_HOURS: float = 8.0
const SLEEP_SECONDS: float = 15.0
const NIGHTFALL: float = 20.5
const ASK_AGAIN: float = 3.0     # отложили ночлег — спросим через столько часов
const PARTY_SPEAKS: float = 0.35

var trip: JourneyData
var mode: Mode = Mode.STOP
var place: String = ""
var road: String = ""
var along: float = 0.0           # доля дороги от начала, 0..1
var back: bool = false           # идём назад, к прошлой развилке
var hour: float = 8.0            # с полуночи первого дня
var route: Array[String] = []    # пройденные дороги по порядку, без повторов
var forks: int = 0
var nights: int = 0
var last_fork: String = ""
var returned: Array[String] = [] # к этим развилкам уже возвращались

var _trail: Array[String] = []   # дороги после последней развилки
var _way_back: Array[String] = []
var _ask_at: float = NIGHTFALL
var _say_in: float = 0.0
var _said: Array[String] = []
var _slept: float = 0.0
var _after_camp: Mode = Mode.ROAD
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(journey: JourneyData, dice: int = 0) -> void:
	trip = journey
	place = trip.start
	hour = trip.start_hour
	if dice == 0:
		_rng.randomize()
	else:
		_rng.seed = dice


func day() -> int:
	return int(hour / 24.0) + 1


func hour_of_day() -> float:
	return fposmod(hour, 24.0)


## speed — ускорение дороги. Сон всегда идёт одним темпом.
func advance(seconds: float, speed: float) -> void:
	if mode == Mode.CAMP:
		var h: float = minf(seconds * SLEEP_HOURS / SLEEP_SECONDS, SLEEP_HOURS - _slept)
		_slept += h
		hour += h
		if _slept >= SLEEP_HOURS - 0.0001:
			wake()
	elif mode == Mode.ROAD:
		_walk(seconds * speed / trip.seconds_per_hour, speed)


func _walk(hours: float, speed: float) -> void:
	var total: float = float(trip.roads[road]["hours"])
	var left: float = total * (along if back else 1.0 - along)
	var h: float = minf(hours, left)
	hour += h
	along = clampf(along + h / total * (-1.0 if back else 1.0), 0.0, 1.0)
	if hours >= left:
		_arrive()
		return
	_say_in -= h
	if _say_in <= 0.0:
		# на ускорении реплики реже, иначе их не успеть прочитать
		_say_in = float(trip.data["whisper_every"]) * (4.0 if speed > 3.0 else (2.0 if speed > 1.0 else 1.0))
		whispered.emit(_whisper())
	if hour >= _ask_at:
		mode = Mode.EVENING
		evening.emit()


func _whisper() -> String:
	var party: Array = trip.data["party"]
	if party.size() > 1 and _rng.randf() < PARTY_SPEAKS:
		var who: Dictionary = party[_rng.randi_range(1, party.size() - 1)]
		var line: String = "%s %s" % [who["name"], trip.data["party_whispers"][who["trait"]]]
		if not _said.has(line):
			return _remember(line)
	var all: Array = trip.data["whispers"][trip.roads[road]["ground"]]
	var fresh: Array = all.filter(func(t: String) -> bool: return not _said.has(t))
	if fresh.is_empty():      # всё уже звучало: повторяем, но не последнюю реплику
		fresh = all.filter(func(t: String) -> bool: return t != _said.back())
	return _remember(fresh[_rng.randi_range(0, fresh.size() - 1)])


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
	if back:
		returned.append(at)
		last_fork = ""
		_trail.clear()
	if trip.is_exit(at):
		mode = Mode.END
	else:
		mode = Mode.FORK if trip.places[at]["type"] == "fork" else Mode.STOP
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


## С остановки: дальше по единственной дороге или к выбору, если дорог несколько.
func go_on() -> void:
	if mode != Mode.STOP:
		return
	if trip.choices(place).is_empty():
		_depart(trip.places[place]["next"])
	else:
		mode = Mode.FORK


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
	_depart(id)


func can_return() -> bool:
	return (mode == Mode.STOP or mode == Mode.FORK) and last_fork != "" and last_fork != place and not returned.has(last_fork)


## Назад на одну развилку, вторая попытка туда же не даётся.
func go_back() -> void:
	if not can_return():
		return
	_way_back.assign(_trail)
	_way_back.reverse()
	_set_road(_way_back.pop_front(), true)


func can_camp() -> bool:
	return mode == Mode.EVENING or ((mode == Mode.STOP or mode == Mode.FORK) and (hour_of_day() > 18.0 or hour_of_day() < 4.0))


func camp() -> void:
	if not can_camp():
		return
	_after_camp = Mode.ROAD if mode == Mode.EVENING else mode
	mode = Mode.CAMP
	_slept = 0.0
	nights += 1


func wake() -> void:
	if mode != Mode.CAMP:
		return
	mode = _after_camp
	_ask_at = NIGHTFALL + 24.0 * ceilf((hour + 1.0 - NIGHTFALL) / 24.0)
	woke.emit()


func walk_on() -> void:
	if mode == Mode.EVENING:
		mode = Mode.ROAD
		_ask_at = hour + ASK_AGAIN
