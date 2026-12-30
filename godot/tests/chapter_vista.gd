extends SceneTree
## Раскрытие Белого Старца в главе: godot --headless --path . -s tests/chapter_vista.gd [-- 0|1|2]
## Число — треть проверок, чтобы запускать их рядом. Без числа идут все.
## На каждой дороге к стану показ открывается один раз, часы при этом стоят, запись и загрузка его не повторяют.

const FOLDER: String = "user://test_vista"
const STEP: float = 0.05

var _bad: int = 0
var _steps: int = 0
var _game: Journey


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, text: String) -> void:
	print("  да  " if cond else "  НЕТ ", text)
	_bad += int(not cond)


func _run() -> void:
	_game = load("res://scenes/journey.tscn").instantiate()
	_game.hold = true
	_game.saves_folder = FOLDER + "_".join([""] + Array(OS.get_cmdline_user_args()))
	root.add_child(_game)
	await process_frame
	var place: Dictionary = _game.region.vistas[0]
	var roads: Array = place["roads"].keys()
	_ok(roads.size() == 6 and roads.all(func(r: String) -> bool: return _game.region.roads.has(r)), "место привязано ко всем шести дорогам к стану")
	var part: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	for i: int in roads.size():
		if part != "" and i % 3 != int(part):
			continue
		var speed: float = [1.0, 3.0, 10.0][i % 3]
		print(roads[i], ", отряд из ", i % 3 + 1, ", скорость ×", speed)
		_put(roads[i], float(place["roads"][roads[i]]) - 0.12, i % 3, speed)
		var hour: float = await _until(func() -> bool: return _game.vista.is_on())
		_ok(_game.vista.is_on(), "раскрытие началось")
		_ok(absf(_state().along - float(place["roads"][roads[i]])) < 0.03, "отряд стоит у уступа: %.3f" % _state().along)
		var opened: bool = false
		var sec: float = 0.0
		var turned: bool = false
		while _game.vista.is_on() and sec < 60.0:
			opened = opened or _game.vista.is_open()
			turned = turned or _game.vista._backs
			if i == 1 and _game.vista.is_open() and _game.vista.show.time > 3.0:
				_tap()
			await _step()
			sec += STEP
		_ok(opened and turned, "был пейзаж, отряд повернулся к нему спиной к нам")
		_ok(sec < 60.0, "закончилось само за %.1f с" % sec if i != 1 else "касание закрывает раньше: %.1f с" % sec)
		_ok(i != 1 or sec < 10.0, "пропуск сработал")
		_ok(absf(_state().hour - hour) < 0.35, "часы стояли")
		_ok(not _game.vista._backs, "отряд снова идёт лицом по дороге")
		await _until(func() -> bool: return _game.vista.is_on() or _state().along > 0.97 or not _state().on_road())
		_ok(not _game.vista.is_on(), "второй раз не началось")
	if part == "" or part == "0":
		await _saves()
		await _slow()
	for f: String in DirAccess.get_files_at(_game.saves_folder):
		DirAccess.remove_absolute(_game.saves_folder.path_join(f))
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


## Медленное устройство: полсекунды на кадр, ×10. Отряд ждёт у уступа, пока пейзаж не готов.
func _slow() -> void:
	print("Медленное устройство")
	_put("e7d", 0.70, 2, 10.0)
	var early: bool = false
	for i: int in 200:
		_state().meetings.pending = {}
		_game.advance(0.5)
		_game.present()
		await process_frame
		if _game.vista.is_on():
			early = _game.vista._ready_road != "e7d"
			break
	_ok(_game.vista.is_on() and not early, "раскрытие ждёт, пока готова земля")
	_ok(_state().along < 0.97, "отряд не прошёл мимо: %.3f" % _state().along)


func _saves() -> void:
	print("Запись и загрузка")
	_put("e7c", 0.80, 1, 1.0)
	await _until(func() -> bool: return _game.vista.show != null and _state().along > 0.84)
	_game.session.keep("manual")
	_ok(_game.session.resume("manual"), "запись до уступа читается")
	await _until(func() -> bool: return _game.vista.is_on())
	_ok(_game.vista.is_on(), "после загрузки до уступа показ впереди")
	_game.session.keep("manual")
	_ok(_game.session.resume("manual"), "запись во время показа читается")
	_ok(not _game.vista.is_on(), "загрузка закрывает показ")
	await _until(func() -> bool: return _game.vista.is_on() or _state().along > 0.97 or not _state().on_road())
	_ok(not _game.vista.is_on(), "после загрузки показ не повторяется")
	_game.session.begin(HeroBook.starters(5)[0], 5)
	_ok(_game.vista.seen.is_empty(), "в новом походе всё сначала")


func _state() -> JourneyState:
	return _game.session.state


func _put(road: String, share: float, friends: int, speed: float) -> void:
	_game.vista.reset([])
	_game.session.begin(HeroBook.starters(3)[0], 3)
	var s: JourneyState = _state()
	s.take_grant()
	for i: int in friends:
		s.party.hire(s.meetings._recruit(s), "Проверка")
	s.place_at(road, share, 36.0)
	_game.speed = speed
	_game._set_out()
	_game.deck.resume()


## Шаги, пока не случится. Возвращает час перед последним шагом.
func _until(done: Callable) -> float:
	var hour: float = _state().hour
	for i: int in 2400:
		if done.call():
			break
		hour = _state().hour
		await _step()
	return hour


func _step() -> void:
	_state().meetings.pending = {}
	_game.advance(STEP)
	_game.present()
	_steps += 1
	if not _game.vista._to_load.is_empty() or _steps % 6 == 0:      # земля и рисунки приходят с кадрами
		await process_frame


func _tap() -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	_game.vista.input(e)
