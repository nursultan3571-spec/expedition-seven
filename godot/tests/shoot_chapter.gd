extends SceneTree
## Снимает поход первой главы: godot --path . -s tests/shoot_chapter.gd -- <папка> <ширина>x<высота> имя:дороги[:параметр]...
## дороги — через запятую, на развилках берём те, что названы, иначе первую. Снимок в конце списка: последняя дорога пройдена на at.
## Параметры: at=0..1 доля последней дороги (без at — следующая остановка или развилка), hour=, pick= выбранная дорога, wide, camp, more, say.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wh: PackedStringArray = args[1].split("x")
	root.size = Vector2i(int(wh[0]), int(wh[1]))
	var game: Journey = load("res://scenes/journey.tscn").instantiate()
	game.hold = true
	root.add_child(game)
	await process_frame
	for a: String in args.slice(2):
		var q: PackedStringArray = a.split(":")
		var opt: Dictionary = {}
		for o: String in q.slice(2):
			opt[o.get_slice("=", 0)] = o.get_slice("=", 1)
		game.restart(7)
		game.speed = 10.0
		var way: Array = Array(q[1].split(",", false))
		var at: float = float(opt.get("at", -1.0))
		if not way.is_empty():
			var last: String = way.back()
			while not (game.state.road == last and (game.state.along >= at if at >= 0.0 else game.state.mode != JourneyState.Mode.ROAD and game.state.mode != JourneyState.Mode.EVENING)):
				match game.state.mode:
					JourneyState.Mode.STOP: game.go_on()
					JourneyState.Mode.EVENING: game.walk_on()
					JourneyState.Mode.FORK:
						var c: Array = game.trip.choices(game.state.place).filter(func(r: String) -> bool: return way.has(r))
						game.state.take(c[0] if not c.is_empty() else game.trip.choices(game.state.place)[0])
				game.advance(0.05)
		game.speed = 1.0
		if opt.has("hour"):
			game.state.hour = floorf(game.state.hour / 24.0) * 24.0 + float(opt["hour"])
			game.state._ask_at = INF
		if opt.has("fork") and game.state.mode == JourneyState.Mode.STOP:
			game.go_on()
		if opt.has("pick"):
			game.choose(opt["pick"])
		game.overview = opt.has("wide")
		game.refresh()
		if opt.has("camp"):
			game.state.mode = JourneyState.Mode.EVENING
			game.make_camp()
		game.ui._more.visible = opt.has("more")
		for i: int in 60:
			if game.state.mode != JourneyState.Mode.ROAD:
				game.advance(0.05)
			else:
				game._camera(0.1)
			game.present()
			if i % 10 == 0:
				await process_frame
		for i: int in 5:
			if opt.has("say"):
				game.ui.say(game.state._whisper() if i == 0 else game.ui._say.text)
				game.ui._say_left = 2.5
			game._camera(0.0, true)
			game.present()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], q[0]])
		print(q[0], ": ", JourneyState.Mode.keys()[game.state.mode], " ", game.state.place, " ", game.state.road, " ", snappedf(game.state.along, 0.01), ", час ", snappedf(game.state.hour, 0.01))
	quit()
