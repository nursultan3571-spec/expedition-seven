class_name Session
extends RefCounted
## Один запуск игры: текущий поход, его записи, бой на экране и память о прошлых походах.
## Карта и карточки знают поход только через него.

signal began                     # поход начат или загружен: показ собрать заново
signal chose(road: String)       # на развилке присматриваются к дороге
signal fight_began
signal fight_ended

const SLOTS: Array[Array] = [["auto", "Последнее решение", "последнее решение"], ["stop", "Последняя стоянка", "последнюю стоянку"], ["manual", "Своя запись", "свою запись"]]

var trip: JourneyData
var state: JourneyState
var saves: SaveStore
var live: bool = false           # поход идёт; иначе на экране заставка
var chosen: String = ""          # дорога, выбранная на развилке, но ещё не начатая
var battle: Battle               # бой, который сейчас на экране
var report: BattleReport         # отчёт последнего боя
var records: Dictionary = {"runs": 0, "ends": {}, "roads": {}, "scenes": {}}
var view_state: Callable         # показ может приложить к записи своё: что открыто на карте
var loaded_view: Dictionary = {} # это же при загрузке, доступно во время began

var _scene: String = ""          # из-за какой сцены бой
var _option: int = 0


func _init(journey: String, store: SaveStore = SaveStore.new()) -> void:
	trip = JourneyData.load_journey(journey)
	saves = store
	records.merge(saves.take("records"), true)
	state = JourneyState.new(trip)


func begin(leader: Hero, dice_seed: int) -> void:
	_play(JourneyState.begin(trip, leader, dice_seed))
	began.emit()                 # сначала показ собирает новый край, потом запись
	keep("auto")
	keep("stop")


## На заставку. Поход остаётся в записи.
func leave() -> void:
	if live and state.mode != JourneyState.Mode.DEAD:
		keep("auto")
	live = false
	battle = null
	state = JourneyState.new(trip)
	began.emit()


func _play(s: JourneyState) -> void:
	state = s
	live = true
	chosen = ""
	battle = null
	s.checkpoint.connect(keep)
	s.set_out.connect(_on_set_out)
	s.met.connect(_on_met)
	s.arrived.connect(_on_arrived)


# ---- записи ----

func keep(slot: String) -> void:
	if not live or state.mode == JourneyState.Mode.DEAD:
		return
	saves.put(slot, {"about": about(), "ended": state.mode == JourneyState.Mode.END, "state": state.save(), "view": view_state.call() if view_state.is_valid() else {}})


## Коротко о походе, для списка записей.
func about() -> String:
	return "День %d, %s. %s. %s" % [state.day(), Words.clock(state.hour), state.where(), ", ".join(state.party.heroes.map(func(h: Hero) -> String: return h.name))]


## Записи, которые можно загрузить: slot, name, whom (в винительном), about, ended.
func slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q: Array in SLOTS:
		var d: Dictionary = saves.take(q[0])
		if d.has("state"):
			out.append({"slot": q[0], "name": q[1], "whom": q[2], "about": d["about"], "ended": d["ended"]})
	return out


## false, если запись не читается.
func resume(slot: String) -> bool:
	var d: Dictionary = saves.take(slot)
	var s: JourneyState = JourneyState.from(trip, d["state"]) if d.has("state") else null
	if s == null:
		return false
	_play(s)
	loaded_view = d.get("view", {})
	began.emit()
	loaded_view = {}
	return true


func _on_set_out(road: String) -> void:
	chosen = ""
	records["roads"][road] = 1


func _on_met() -> void:
	if state.meetings.pending.has("scene"):
		records["scenes"][state.meetings.pending["scene"]] = 1


func _on_arrived(place: String) -> void:
	if trip.is_exit(place):
		records["runs"] = int(records["runs"]) + 1
		records["ends"][place] = 1
	saves.put("records", records)


# ---- развилка ----

func choose(road: String) -> void:
	chosen = road
	chose.emit(road)


# ---- бой ----

func fight(scene: String, option: int) -> void:
	_scene = scene
	_option = option
	battle = state.fight(scene)
	fight_began.emit()


## Бой досмотрен. Возвращает исход сцены для карточки, пустой — если отряд погиб.
func fight_over() -> Dictionary:
	var r: Dictionary = state.end_fight(battle, _scene, _option)
	battle = null
	report = r["report"]
	fight_ended.emit()
	return r["outcome"]
