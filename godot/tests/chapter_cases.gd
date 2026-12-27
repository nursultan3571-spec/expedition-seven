extends SceneTree
## Отдельные случаи из задания на главу: godot --headless --path . -s tests/chapter_cases.gd
## Отказ каравану и отклик, четвёртый в отряд, одиночка после падения, награда после загрузки, преемник, гибель отряда, игра без хранилища.

const FOLDER: String = "user://test_cases"

var _bad: int = 0
var _game: Session
var _deck: CardDeck


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, text: String) -> void:
	print("  да  " if cond else "  НЕТ ", text)
	_bad += int(not cond)


func _run() -> void:
	_caravan()
	_fourth()
	_reward()
	_loner()
	_heir()
	_death()
	_no_storage()
	_deck.free()
	for f: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + "/" + f)
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


func _begin(heroes: int = 1, number: int = 11, store: SaveStore = SaveStore.new(FOLDER)) -> JourneyState:
	if _deck != null:
		_deck.free()
	_game = Session.new("chapter_one", store)
	_deck = CardDeck.new()
	_deck.setup(_game)
	_game.begin(HeroBook.starters(number)[0], number)
	var s: JourneyState = _game.state
	s.take_grant()
	for i: int in heroes - 1:
		s.party.hire(s.meetings._recruit(s), "Проверка")
	return s


## Встаём на дорогу и открываем на ней сцену.
func _meet(s: JourneyState, road: String, scene: String) -> void:
	s._depart(road)
	s.along = 0.5
	s.meetings.open({"scene": scene})


func _texts() -> Array:
	return _deck.card.buttons().map(func(b: Dictionary) -> String: return str(b["text"]))


## Дерёмся, пока зерно боя не даст нужное. want получает бой, true — подошёл.
func _fight_until(s: JourneyState, group: String, want: Callable) -> Battle:
	for i: int in 600:
		var b: Battle = Battle.new(s.party.heroes, group, "", i)
		while b.end == "":
			b.step(Battle.STEP)
		if want.call(b):
			return b
	return null


func _caravan() -> void:
	print("Караван")
	var s: JourneyState = _begin(2)
	_meet(s, "e5w", "caravan")
	_ok(_texts() == ["Помочь", "Пройти мимо"], "только «Помочь» и «Пройти мимо»")
	var coin: int = s.party.coin
	var hour: float = s.hour
	_deck.press("Пройти мимо")
	_ok(_game.battle == null and s.meetings.pending.is_empty() and s.log.has("carPass"), "отказ принят без боя и запомнен")
	_ok(s.party.coin == coin and s.hour - hour < 1.0, "ни награды, ни ожидания")
	_deck.press("Продолжить путь")
	_ok(_deck.card == null and s.mode == JourneyState.Mode.ROAD, "отряд сразу идёт дальше")
	var met: Dictionary = s.meetings._what("echo", s)
	_ok(met.get("scene", "") == "carPassE", "позже придёт отклик на отказ")
	s.meetings.open(met)
	_deck.press_index(0)
	_ok(s.meetings._what("echo", s).get("scene", "") != "carPassE", "отклик звучит один раз")


func _fourth() -> void:
	print("Четвёртый в отряд")
	var s: JourneyState = _begin(3)
	s._depart("e5w")
	var h: Hero = s.meetings._recruit(s)
	s.meetings.recruits["e5w"] = [h]
	s.meetings.open({"recruit": "e5w", "text": 0})
	var t: Array = _texts()
	_ok(t.has("Отказать") and not t.has("Позвать в отряд") and t.filter(func(x: String) -> bool: return x.begins_with("Заменить")).size() == 2, "мест нет: отказать или заменить одного из двух спутников")
	_ok(not s.party.hire(h, "Проверка") and s.party.heroes.size() == 3, "просто так четвёртый не войдёт")
	var gone: Hero = s.party.heroes[1]
	_deck.press("Заменить")
	_ok(s.party.heroes.has(gone) and _texts().size() == 2, "замену переспрашивают")
	_deck.press("Да, ")
	_ok(s.party.heroes.size() == 3 and s.party.heroes.has(h) and not s.party.heroes.has(gone) and s.party.left.size() == 1, "замена: новый в отряде, прежний ушёл насовсем")
	_ok(not s.party.hire(gone, "Проверка", h.id), "ушедшего второй раз не нанять")


func _reward() -> void:
	print("Награда после загрузки")
	var s: JourneyState = _begin(1)
	_meet(s, "e1a", "cart")
	_deck.press("Помочь перегрузить")
	var food: int = s.party.food
	_ok(food > 6 and s.meetings.done.has("cart"), "награда получена, встреча отмечена")
	_game.resume("auto")
	s = _game.state
	_ok(s.party.food == food and s.meetings.pending.is_empty() and s.meetings.done.has("cart"), "после загрузки награда та же, сцена не повторяется")
	_ok(s.meetings._once("cart").is_empty(), "и открыть её снова нельзя")
	s.take_grant()
	_ok(s.party.food == food and s.party.coin == 40, "грамоту второй раз не выдают")


func _loner() -> void:
	print("Одиночка")
	var s: JourneyState = _begin(1)
	var b: Battle = _fight_until(s, "toll", func(q: Battle) -> bool: return q.end == "win" and q.ours[0].falls == 1)
	_ok(b != null and b.events.any(func(e: Array) -> bool: return e[0] == "rise" and e[2] == null), "упал один раз, встал сам и победил")
	b = _fight_until(s, "boar", func(q: Battle) -> bool: return q.end == "loss")
	_ok(b != null and b.ours[0].falls == 2 and b.ours[0].st == BattleUnit.DEAD, "после второго падения помочь некому")


func _heir() -> void:
	print("Преемник")
	var s: JourneyState = _begin(3)
	_meet(s, "e3a", "alder")
	# в бою так бывает раз на сотню походов, это сверено по записям демки; здесь важно, что будет после
	var b: Battle = _fight_until(s, "alder", func(q: Battle) -> bool: return q.end == "win")
	b.ours[0].falls = 2
	b.ours[0].st = BattleUnit.DEAD
	var next: Hero = s.party.heroes.back()
	_game.fight("alder", 0)
	_game.battle = b
	_deck.deal(SceneCards.after_fight(_deck))
	_deck.press("Дальше")
	_deck.press("Продолжить путь")
	_ok(s.party.headless and _deck.card != null, "дорога ждёт, пока выжившие не выберут нового лидера")
	var along: float = s.along
	s.advance(1.0, 1.0)
	_ok(s.along == along, "без лидера отряд не идёт")
	_ok(_deck.press("Передать грамоту %s" % next.case_of("dat")) and s.party.leader() == next and not s.party.headless and s.party.heroes[0] == next, "лидером стал выбранный: %s" % next.name)
	_ok(s.party.dead.size() >= 1 and _deck.card == null, "погибший записан, отряд идёт дальше")


func _death() -> void:
	print("Гибель отряда")
	var s: JourneyState = _begin(1)
	_meet(s, "e7e", "boar")
	_game.keep("auto")
	var b: Battle = _fight_until(s, "boar", func(q: Battle) -> bool: return q.end == "loss")
	_game.fight("boar", 0)
	_game.battle = b
	_deck.deal(SceneCards.after_fight(_deck))
	_ok(s.mode == JourneyState.Mode.DEAD and _texts() == ["Загрузить последнее решение", "Загрузить последнюю стоянку", "Новая попытка"], "загрузка или новая попытка")
	_deck.press("Загрузить последнее решение")
	_ok(_game.state.party.heroes.size() == 1 and _game.state.meetings.pending.get("scene", "") == "boar", "загрузка возвращает к решению перед боем")


func _no_storage() -> void:
	print("Без хранилища")
	var store: SaveStore = SaveStore.new(FOLDER + "_none")
	store.lasting = false
	var s: JourneyState = _begin(2, 12, store)
	s.go_on()
	_game.keep("manual")
	var where: String = s.where()
	_game.leave()
	_ok(_game.resume("manual") and _game.state.where() == where and _game.state.party.heroes.size() == 2, "запись живёт в памяти")
	_deck.deal(MenuCards.menu(_deck))
	_ok(_deck.card.text.begins_with("Хранилище недоступно"), "меню предупреждает об этом")
	DirAccess.remove_absolute(FOLDER + "_none")
