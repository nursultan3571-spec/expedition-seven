extends SceneTree
## Проходит всю дорогу и проверяет правила показа: godot --headless --path . -s tests/journey.gd

var _bad: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, text: String) -> void:
	print("  да  " if cond else "  НЕТ ", text)
	_bad += int(not cond)


func _walk(main: Node, step: float, skip: bool) -> Dictionary:
	var log: Dictionary = {"order": [], "seconds": 0.0, "opened": [], "hours": [], "max_jump": 0.0}
	var last: int = main.mode
	var pos: float = main.walked
	while main.walked < main.region.length and float(log["seconds"]) < 900.0:
		main.advance(step)
		main.present()
		log["seconds"] += step
		if main.mode != last:
			log["order"].append(main.Mode.keys()[main.mode])
			last = main.mode
			if skip and (main.mode == main.Mode.SIDE or main.mode == main.Mode.GAZE):
				main.skip_vista()
		elif main.mode == main.Mode.MAP:
			log["max_jump"] = maxf(log["max_jump"], main.walked - pos)
		pos = main.walked
	return log


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.hold = true
	root.add_child(main)
	await process_frame
	var start: float = float(main.region.data["start_at"])
	print("Весь путь без пропусков")
	_ok(not main.going and main.walked == start, "отряд ждёт кнопки «В путь»")
	main.toggle_go()
	var a: Dictionary = _walk(main, 0.05, false)
	print("  порядок: ", a["order"], ", секунд ", snappedf(a["seconds"], 0.1), ", час прихода ", snappedf(main.hour, 0.01), ", открыто ", snappedf(main.fog.opened_share() * 100.0, 0.1), "%")
	_ok(a["order"] == ["SIDE", "MAP", "DIVE", "GAZE", "RISE", "MAP"], "ущелье показано сбоку, Белый Старец раскрылся, оба по одному разу")
	_ok(main.walked >= main.region.length and not main.going, "отряд пришёл в стан и остановился")
	_ok(a["max_jump"] < 27.0 * 0.05 * 1.01, "на карте отряд нигде не прыгает")
	_ok(main.hour < 21.0, "приход до ночи")
	var peak: Vector2 = Vector2.ZERO
	for m: Dictionary in main.region.data["massifs"]:
		if m["id"] == "pk":
			peak = Vector2(m["x"], float(m["y"]) - float(m["depth"]) * 0.45)
	_ok(main.fog.opened[int(peak.y / main.fog.cell) * main.fog.w + int(peak.x / main.fog.cell)] > 0.9, "Белый Старец остался раскрашенным на карте")
	print("Снова, ×3 и с пропуском сцен")
	main.toggle_go()
	_ok(main.walked == start and main.going, "кнопка в конце начинает путь заново")
	_ok(main.fog.opened[int(peak.y / main.fog.cell) * main.fog.w + int(peak.x / main.fog.cell)] < 0.1, "карта снова не раскрашена")
	main.fast = true
	var b: Dictionary = _walk(main, 0.05, true)
	print("  порядок: ", b["order"], ", секунд ", snappedf(b["seconds"], 0.1))
	_ok(b["order"] == a["order"], "порядок тот же")
	_ok(b["seconds"] < a["seconds"] * 0.5, "пропуск и ×3 действительно ускоряют")
	print("Переходы кнопками")
	main.fast = false
	for id: String in ["elder", "gorge", "elder"]:
		main.jump_to(id)
		var n: int = 0
		while (main.vista.is_empty() or main.vista["id"] != id or main.mode == main.Mode.MAP) and n < 400:
			main.advance(0.05)
			n += 1
		_ok(n < 400, "кнопка ведёт к месту «%s»" % id)
		for i: int in 60:
			main.advance(0.05)
			main.present()
	main.jump_to("gorge")
	_ok(main.mode == main.Mode.MAP and main.map.visible, "уйти можно прямо из раскрытия, карта на месте")
	print("Туман войны")
	main.restart(true)
	var before: float = main.fog.opened_share()
	for i: int in 200:
		main.advance(0.05)
	_ok(main.fog.opened_share() > before, "в пути карта открывается")
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)
