extends SceneTree
## Проходит главу по правилам и на карте: godot --headless --path . -s tests/chapter_walk.gd [-- rules|map [x1|x2]]
## rules — все маршруты, возврат, ночлег, время на развилке, встречи по пути пропускаются.
## map — вся игра на карте кнопками карточек до выхода x1 или x2: бои, лагерь, запись посреди пути.

const FOLDER: String = "user://test_walk"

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
		await _map(a[1] if a.size() > 1 else "")
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


## Идти, пока отряд в дороге. Возвращает секунды.
func _go(s: JourneyState, camp: bool = false) -> float:
	var sec: float = 0.0
	while s.mode == JourneyState.Mode.ROAD or s.mode == JourneyState.Mode.EVENING or s.mode == JourneyState.Mode.CAMP:
		if s.mode == JourneyState.Mode.EVENING:
			if camp:
				_sleep(s)
			else:
				s.walk_on()
		_step(s)
		sec += 0.1
	return sec


## Шаг дороги без встреч и усталости: проверяем только путь и часы.
func _step(s: JourneyState) -> void:
	s.meetings.pending = {}
	for h: Hero in s.party.heroes:
		h.fatigue = 0.0
	s.advance(0.1, 1.0)


func _sleep(s: JourneyState, speed: float = 1.0) -> float:
	var sec: float = 0.0
	s.make_camp()
	s.camp.lie_down()
	while s.camp.asleep:
		s.advance(0.1, speed)
		sec += 0.1
	s.leave_camp()
	return sec


func _start(trip: JourneyData, number: int) -> JourneyState:
	return JourneyState.begin(trip, HeroBook.starters(number)[0], number)


func _rules() -> void:
	var trip: JourneyData = JourneyData.load_journey("chapter_one")
	print("Все маршруты")
	var ways: Array = [[]]            # список выборов на развилках
	var done: Array[Dictionary] = []
	while not ways.is_empty():
		var way: Array = ways.pop_back()
		var s: JourneyState = _start(trip, 1)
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
	var s: JourneyState = _start(trip, 2)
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
	_ok(absf(s.hour - t - 3.5) < 0.1, "обратный путь занимает те же часы, %.2f из 3.50" % (s.hour - t))
	_ok(not s.can_return(), "второго возврата подряд нет")
	s.take("e1b")
	_go(s)
	_ok(s.place == "bridge" and not s.can_return(), "к той же развилке второй раз не вернуться")
	_ok(s.route == (["e0", "e1a", "e1c", "e1b"] as Array[String]), "дороги записаны без повторов")
	print("Ночь")
	s = _start(trip, 3)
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
		_step(s)
	_ok(s.mode == JourneyState.Mode.EVENING and s.hour_of_day() >= 20.5 and s.hour_of_day() < 20.6, "в 20:30 отряд спрашивает о ночлеге")
	t = s.hour
	s.advance(5.0, 1.0)
	_ok(s.hour == t, "пока решаем, часы стоят")
	s.walk_on()
	while s.mode == JourneyState.Mode.ROAD:
		_step(s)
	_ok(absf(s.hour - t - 3.0) < 0.05, "отложили ночлег — вопрос повторится через три часа")
	t = s.hour
	var sec: float = _sleep(s, 10.0)
	_ok(absf(s.hour - t - 8.0) < 0.01 and absf(sec - 15.0) < 0.2, "сон длится 8 часов за 15 секунд на любом темпе")
	_ok(s.mode == JourneyState.Mode.ROAD and s.day() == 2, "утром второго дня отряд снова в пути")
	_go(s, true)
	print("Реплики")
	var said: Array[String] = []
	s = _start(trip, 4)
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


## Игра целиком: сцена с картой, решения — нажатием кнопок карточек.
func _map(only: String) -> void:
	print("Поход на карте")
	var game: Journey = load("res://scenes/journey.tscn").instantiate()
	game.hold = true
	game.saves_folder = FOLDER
	root.add_child(game)
	await process_frame
	_ok(not game.session.live and game.deck.card.title == "Expedition Seven", "игра открывается заставкой")
	for way: Array in [["e1a", "e3b", "e5e", "e7f", "x2"], ["e1b", "e3a", "e5w", "e7a", "x1"]]:
		if only != "" and only != way.back():
			continue
		var number: int = 3
		while not _play(game, way, number) and number < 12:
			print("  отряд с зерном ", number, " погиб или ни разу не сразился, берём следующий")
			number += 1
	game.session.begin(HeroBook.starters(5)[0], 5)
	_ok(game.fog.opened_share() < 0.03 and game.session.state.place == "chamber", "новый поход начинается с чистой карты")
	_ok(game.session.resume("auto") and game.fog.opened_share() < 0.03, "и запись его начала тоже")
	for f: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + "/" + f)


## false — отряд погиб по дороге или обошёлся без боя.
func _play(game: Journey, way: Array, number: int) -> bool:
	game.session.begin(HeroBook.starters(number)[0], number)
	game.session.state.loose.state = number
	game.set_speed(10.0)
	var dice: Dice = Dice.new(number)
	var steps: int = 0
	var jump: float = 0.0
	var apart: float = 0.0
	var hidden: int = 0
	var fights: int = 0
	var loads: int = 0
	var most: int = 0
	var night: bool = false
	var last: Vector2 = game.party_at()
	while game.session.state.mode != JourneyState.Mode.END and steps < 20000:
		var s: JourneyState = game.session.state
		if s.mode == JourneyState.Mode.DEAD:
			return false
		if game.stage != null:
			game.stage.set_speed(4)
		elif game.deck.card != null:
			fights += int(_press(game, way, dice) and game.stage != null)
		game.advance(0.05)
		game.present()
		steps += 1
		night = night or game.light.night > 0.9
		most = maxi(most, game.map.heroes.size())
		var p: Vector2 = game.party_at()
		jump = maxf(jump, p.distance_to(last))
		last = p
		if game._sit <= 0.0 and s.mode == JourneyState.Mode.ROAD:
			apart = maxf(apart, game.map.heroes.back().pos.distance_to(p))
		if not game.fog.is_open(p):
			hidden += 1
			print("  закрыто под ногами: шаг ", steps, ", ", s.road, " ", snappedf(s.along, 0.01), ", ", JourneyState.Mode.keys()[s.mode])
		if steps % 700 == 0 and game.stage == null and s.mode != JourneyState.Mode.DEAD and not (s.camp != null and s.camp.asleep):
			loads += 1
			var share: float = game.fog.opened_share()
			var base: bool = game.deck.base            # карточка итога после загрузки не повторяется: решение уже принято
			var title: String = game.deck.card.title if game.deck.card != null else "дорога"
			game.session.keep("manual")
			game.session.leave()
			game.present()
			_ok(game.session.resume("manual"), "запись загрузилась: %s, %s" % [s.where(), title])
			game.session.state.loose.state = number * 100 + loads      # в игре после загрузки бои другие, проверке нужен один и тот же поход
			game.present()
			var now: String = game.deck.card.title if game.deck.card != null else "дорога"
			_ok(game.party_at().distance_to(p) < 0.5 and game.map.heroes.size() == s.party.heroes.size(), "после загрузки отряд тот же и там же")
			_ok(absf(game.fog.opened_share() - share) < 0.01, "и открыто столько же: %.3f из %.3f" % [game.fog.opened_share(), share])
			_ok(now == title or not base, "и карточка та же: %s, была %s" % [now, title])
	if fights == 0:
		return false
	var s: JourneyState = game.session.state
	print("  ", way, ": шагов ", steps, ", боёв ", fights, ", загрузок ", loads, ", час ", snappedf(s.hour, 0.1), ", открыто ", snappedf(game.fog.opened_share() * 100.0, 0.1), "%")
	_ok(s.mode == JourneyState.Mode.END and s.place == ("ex2" if way.back() == "x2" else "ex1"), "отряд вышел из края: %s" % s.where())
	_ok(jump < 30.0 * 10.0 * 0.05, "отряд нигде не прыгает")
	_ok(most > 1 and most <= 3 and apart < MapView.HERO_GAP * 2.0 + 2.0, "спутники не отстают, фигурок не больше трёх")
	_ok(hidden < 3, "под ногами отряда карта всегда открыта, закрыто шагов: %d" % hidden)
	_ok(night and s.nights > 0 and fights > 0 and loads > 0, "по дороге были ночь, ночлег, бой и загрузка")
	return true


## Нажимает одну кнопку карточки. На развилке идёт по заданному пути, назад не поворачивает.
func _press(game: Journey, way: Array, dice: Dice) -> bool:
	var s: JourneyState = game.session.state
	if s.mode == JourneyState.Mode.FORK and game.deck.base:
		for id: String in s.trip.choices(s.place):
			if way.has(id):
				game._on_tapped(game.region.roads[id].pos_at(300.0))
				_ok(game.session.chosen == id, "касание дороги на карте выбирает её: %s" % id)
		return game.deck.press("Выйти из края навсегда" if s.trip.is_last_fork(s.place) else "В путь")
	var open: Array = game.deck.card.buttons().filter(func(b: Dictionary) -> bool: return not b["off"] and not str(b["text"]).begins_with("Вернуться на") and not str(b["text"]).begins_with("На заставку"))
	var main: Array = open.filter(func(b: Dictionary) -> bool: return b["main"])
	((main[0] if not main.is_empty() and dice.roll() < 0.7 else open[dice.index(open.size())])["do"] as Callable).call()
	return true
