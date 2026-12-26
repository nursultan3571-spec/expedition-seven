extends SceneTree
## Проходит главу по правилам и на карте: godot --headless --path . -s tests/chapter_walk.gd [-- rules|map]
## rules — все маршруты, возврат, ночлег, время на развилке. map — сцена целиком, оба выхода.

var _bad: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, text: String) -> void:
	print("  да  " if cond else "  НЕТ ", text)
	_bad += int(not cond)


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if a.is_empty() or a[0] == "rules":
		_rules()
	if a.is_empty() or a[0] == "map":
		await _map()
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


## Идти, пока отряд в дороге. Возвращает секунды.
func _go(s: JourneyState, camp: bool = false) -> float:
	var sec: float = 0.0
	while s.mode == JourneyState.Mode.ROAD or s.mode == JourneyState.Mode.EVENING or s.mode == JourneyState.Mode.CAMP:
		if s.mode == JourneyState.Mode.EVENING:
			if camp:
				s.camp()
			else:
				s.walk_on()
		s.advance(0.1, 1.0)
		sec += 0.1
	return sec


func _rules() -> void:
	var trip: JourneyData = JourneyData.load_journey("chapter_one")
	print("Все маршруты")
	var ways: Array = [[]]            # список выборов на развилках
	var done: Array[Dictionary] = []
	while not ways.is_empty():
		var way: Array = ways.pop_back()
		var s: JourneyState = JourneyState.new(trip, 1)
		var left: Array = way.duplicate()
		var sec: float = 0.0
		while s.mode != JourneyState.Mode.END:
			if s.mode == JourneyState.Mode.STOP:
				s.go_on()
			elif s.mode == JourneyState.Mode.FORK:
				if left.is_empty():
					for id: String in trip.choices(s.place):
						ways.append(way + [id])
					break
				s.take(left.pop_front())
			sec += _go(s)
		if s.mode == JourneyState.Mode.END:
			done.append({"end": s.place, "sec": sec, "hours": s.hour - trip.start_hour, "roads": s.route, "forks": s.forks})
	var ends: Dictionary = {}
	var used: Dictionary = {}
	var low: float = INF
	var high: float = 0.0
	for d: Dictionary in done:
		ends[d["end"]] = true
		low = minf(low, d["sec"])
		high = maxf(high, d["sec"])
		for id: String in d["roads"]:
			used[id] = true
	print("  маршрутов ", done.size(), ", ходьбы %.1f–%.1f мин, часов %.1f–%.1f" % [low / 60.0, high / 60.0, done.map(func(d: Dictionary) -> float: return d["hours"]).min(), done.map(func(d: Dictionary) -> float: return d["hours"]).max()])
	_ok(done.size() == 2 * 2 * 3 * 2 * 2, "каждый набор выборов доводит до конца")
	_ok(ends.size() == 2, "достижимы оба выхода")
	_ok(used.size() == trip.roads.size(), "пройдены все дороги")
	_ok(done.all(func(d: Dictionary) -> bool: return d["forks"] == 5), "в походе пять развилок")
	_ok(low > 630.0 and high < 735.0, "ходьбы 10,5–12,2 минуты: часы дорог те же, что в HTML-демке")
	print("Развилка и возврат")
	var s: JourneyState = JourneyState.new(trip, 2)
	s.go_on()
	_go(s)
	var t: float = s.hour
	for i: int in 100:
		s.advance(0.1, 10.0)
	_ok(s.mode == JourneyState.Mode.FORK and s.hour == t, "на развилке часы стоят")
	s.take("e7a")
	_ok(s.mode == JourneyState.Mode.FORK, "чужую дорогу выбрать нельзя")
	_ok(not s.can_return(), "с первой развилки возвращаться некуда")
	s.take("e1a")
	_go(s)
	s.go_on()
	_go(s)
	_ok(s.place == "bridge" and s.can_return(), "от моста можно вернуться к путевому камню")
	t = s.hour
	s.go_back()
	_go(s)
	_ok(s.place == "k1" and s.mode == JourneyState.Mode.FORK, "возврат проходит обе улицы и приводит к развилке")
	_ok(is_equal_approx(s.hour - t, 3.5), "обратный путь занимает те же часы")
	_ok(not s.can_return(), "второго возврата подряд нет")
	s.take("e1b")
	_go(s)
	_ok(s.place == "bridge" and not s.can_return(), "к той же развилке второй раз не вернуться")
	_ok(s.route == (["e0", "e1a", "e1c", "e1b"] as Array[String]), "дороги записаны без повторов")
	print("Ночь")
	s = JourneyState.new(trip, 3)
	var asked: Array[float] = []
	s.evening.connect(func() -> void: asked.append(s.hour))
	s.go_on()
	_go(s)
	s.take("e1b")
	_go(s)
	s.go_on()
	_go(s)
	s.take("e3a")
	_go(s)
	s.go_on()
	_go(s)
	s.take("e5m")
	while s.mode == JourneyState.Mode.ROAD:
		s.advance(0.1, 1.0)
	_ok(s.mode == JourneyState.Mode.EVENING and s.hour_of_day() >= 20.5 and s.hour_of_day() < 20.6, "в 20:30 отряд спрашивает о ночлеге")
	t = s.hour
	s.advance(5.0, 1.0)
	_ok(s.hour == t, "пока решаем, часы стоят")
	s.walk_on()
	while s.mode == JourneyState.Mode.ROAD:
		s.advance(0.1, 1.0)
	_ok(absf(s.hour - t - 3.0) < 0.05, "отложили ночлег — вопрос повторится через три часа")
	s.camp()
	t = s.hour
	var sec: float = 0.0
	while s.mode == JourneyState.Mode.CAMP:
		s.advance(0.1, 10.0)
		sec += 0.1
	_ok(absf(s.hour - t - 8.0) < 0.01 and absf(sec - 15.0) < 0.2, "сон длится 8 часов за 15 секунд на любом темпе")
	_ok(s.mode == JourneyState.Mode.ROAD and s.day() == 2, "утром второго дня отряд снова в пути")
	_go(s, true)
	print("Реплики")
	var said: Array[String] = []
	s = JourneyState.new(trip, 4)
	s.whispered.connect(func(x: String) -> void: said.append(x))
	while s.mode != JourneyState.Mode.END:
		if s.mode == JourneyState.Mode.FORK:
			s.take(trip.choices(s.place)[0])
		s.go_on()
		_go(s)
	var twice: int = 0
	for i: int in range(1, said.size()):
		twice += int(said[i] == said[i - 1])
	print("  реплик за поход ", said.size())
	_ok(said.size() >= 20 and said.size() <= 40 and twice == 0, "тихие реплики звучат всю дорогу и не повторяются подряд")


func _map() -> void:
	print("Поход на карте")
	var game: Journey = load("res://scenes/journey.tscn").instantiate()
	game.hold = true
	root.add_child(game)
	await process_frame
	for way: Array in [["e1a", "e3b", "e5e", "e7f", "x2"], ["e1b", "e3a", "e5w", "e7a", "x1"]]:
		game.restart(5)
		game.set_speed(10.0)
		var steps: int = 0
		var jump: float = 0.0
		var apart: float = 0.0
		var hidden: int = 0
		var last: Vector2 = game.party_at()
		var night: bool = false
		while game.state.mode != JourneyState.Mode.END and steps < 9000:
			match game.state.mode:
				JourneyState.Mode.STOP: game.go_on()
				JourneyState.Mode.EVENING: game.make_camp()
				JourneyState.Mode.FORK:
					for id: String in game.trip.choices(game.state.place):
						if way.has(id):
							game.choose(id)
					game.take_chosen()
			game.advance(0.05)
			game.present()
			night = night or game.light.night > 0.9
			var p: Vector2 = game.party_at()
			jump = maxf(jump, p.distance_to(last))
			last = p
			if game._sit <= 0.0:
				apart = maxf(apart, game.map.hero_pos[2].distance_to(p))
			hidden += int(not game.fog.is_open(p))
			steps += 1
		print("  ", way, ": шагов ", steps, ", час ", snappedf(game.state.hour, 0.1), ", открыто ", snappedf(game.fog.opened_share() * 100.0, 0.1), "%")
		_ok(game.state.mode == JourneyState.Mode.END and game.state.place == ("ex2" if way.back() == "x2" else "ex1"), "отряд вышел из края: %s" % game.trip.places[game.state.place]["name"])
		_ok(jump < 30.0 * 10.0 * 0.05, "отряд нигде не прыгает")
		_ok(apart < MapView.HERO_GAP * 2.0 + 2.0, "спутники не отстают")
		_ok(hidden < 3, "под ногами отряда карта всегда открыта, закрыто шагов: %d" % hidden)
		_ok(night and game.state.nights > 0, "по дороге были ночь и ночлег")
	game.restart(5)
	_ok(game.fog.opened_share() < 0.03 and game.state.place == "chamber", "новый поход начинается с чистой карты")
