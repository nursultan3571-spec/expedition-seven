extends SceneTree
## Сколько времени процессора уходит на один шаг: godot --headless --path . -s tests/bench.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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
