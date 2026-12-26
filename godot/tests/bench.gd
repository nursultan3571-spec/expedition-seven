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
	root.add_child(game)
	await process_frame
	print("загрузка: ", Time.get_ticks_msec() - t, " мс")
	for id: String in ["e0", "e1b", "e2", "e3a", "e4"]:
		game.state._depart(id)
		while game.state.mode == JourneyState.Mode.ROAD:
			game.state.advance(1.0, 10.0)
	game.state._ask_at = INF
	game.state._depart("e5e")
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
