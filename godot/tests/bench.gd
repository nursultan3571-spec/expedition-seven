extends SceneTree
## Сколько времени процессора уходит на один шаг: godot --headless --path . -s tests/bench.gd [-- chapter]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("chapter"):
		await _chapter()
		quit()
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.hold = true
	root.add_child(main)
	await process_frame
	main.restart(true)
	for part: String in ["advance", "present", "fog"]:
		var worst: int = 0
		var t: int = Time.get_ticks_usec()
		for i: int in 600:
			var a: int = Time.get_ticks_usec()
			if part == "advance":
				main.advance(1.0 / 60.0)
			elif part == "present":
				main.present()
			else:
				main.fog.update(1.0 / 60.0)
				if i % 24 == 0:
					main.fog.look(main.region.pos_at(1500.0), 300.0, 0.0)
			worst = maxi(worst, Time.get_ticks_usec() - a)
		print(part, ": в среднем ", snappedf((Time.get_ticks_usec() - t) / 600000.0, 0.01), " мс, худший ", snappedf(worst / 1000.0, 0.01), " мс")
	quit()


## Большой край: загрузка и шаг в самом густом лесу, обычный темп и ×10.
func _chapter() -> void:
	var t: int = Time.get_ticks_msec()
	var game: Journey = load("res://scenes/journey.tscn").instantiate()
	game.hold = true
	game.saves_folder = "user://test_bench"
	root.add_child(game)
	await process_frame
	print("загрузка: ", Time.get_ticks_msec() - t, " мс")
	game.session.begin(HeroBook.starters(3)[0], 3)
	var state: JourneyState = game.session.state
	for id: String in ["e0", "e1b", "e2", "e3a", "e4"]:
		state._depart(id)
		_walk(state)
	for i: int in 2:
		state.party.hire(state.meetings._recruit(state), "Проверка")
	t = Time.get_ticks_usec()
	game.session.keep("auto")
	print("запись: ", (Time.get_ticks_usec() - t) / 1000, " мс")
	t = Time.get_ticks_usec()
	game.session.resume("auto")
	print("загрузка записи: ", (Time.get_ticks_usec() - t) / 1000, " мс")
	state = game.session.state
	state._ask_at = 1e9
	state._tired_ask_at = 1e9
	state._depart("e5e")
	for k: int in 9:
		state.meetings.passed["e5e:%d" % k] = 1
	for speed: float in [1.0, 10.0]:
		game.set_speed(speed)
		for part: String in ["advance", "present"]:
			var worst: int = 0
			t = Time.get_ticks_usec()
			for i: int in 600:
				var a: int = Time.get_ticks_usec()
				if part == "advance":
					game.advance(1.0 / 60.0)
				else:
					game.present()
				worst = maxi(worst, Time.get_ticks_usec() - a)
			print("×%d %s: в среднем " % [int(speed), part], snappedf((Time.get_ticks_usec() - t) / 600000.0, 0.01), " мс, худший ", snappedf(worst / 1000.0, 0.01), " мс")


func _walk(s: JourneyState) -> void:
	while s.mode == JourneyState.Mode.ROAD or s.mode == JourneyState.Mode.EVENING:
		s.meetings.pending = {}
		s.walk_on()
		s.advance(1.0, 10.0)
