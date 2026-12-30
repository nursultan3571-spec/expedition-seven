extends SceneTree
## Снимает кадры по списку: godot --path . -s tests/shoot.gd -- <папка> <ширина>x<высота> имя:команда[:число]...
## Команды: walk (px дороги), gaze (секунда), side (секунда), dive, rise (доля 0..1); hour=, wide, more (панель «Ещё»).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wh: PackedStringArray = args[1].split("x")
	root.size = Vector2i(int(wh[0]), int(wh[1]))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.hold = true
	root.add_child(main)
	await process_frame
	for a: String in args.slice(2):
		var q: PackedStringArray = a.split(":")
		var val: float = float(q[2]) if q.size() > 2 else 0.0
		var hour: float = 0.0
		for o: String in q.slice(3):
			if o.begins_with("hour="):
				hour = float(o.trim_prefix("hour="))
		match q[1]:
			"walk":
				main.restart(true)
				main.fast = false
				while main.walked < val:
					main.advance(0.1)
					if main.mode != main.Mode.MAP:
						main.skip_vista()
				main.overview = q.has("wide")
				if hour > 0.0:
					main.hour = hour
				for i: int in 12:
					main.advance(0.1)
			"swap":                      # последний кадр карты и первый кадр сцены, потом обратно
				main.jump_to("elder")
				main.hour = 15.0
				while main.mode != main.Mode.DIVE:
					main.advance(0.05)
				main.vista_time = float(main.vista["dive_seconds"]) - 0.001
				await _save(main, args[0], q[0] + "_a")
				main.advance(0.002)
				await _save(main, args[0], q[0] + "_b")
				main.vista_time = main._views["elder"].seconds - 0.001
				await _save(main, args[0], q[0] + "_c")
				main.advance(0.002)
				await _save(main, args[0], q[0] + "_d")
			"gaze", "dive", "rise", "side":
				var id: String = "gorge" if q[1] == "side" else "elder"
				main.jump_to(id)
				if hour > 0.0:
					main.hour = hour
				while main.vista.is_empty() or main.vista["id"] != id or main.mode == main.Mode.MAP:
					main.advance(0.05)
				if q[1] == "side":
					main.vista_time = 0.0
					while main.vista_time < val:
						main.advance(0.1)
				elif q[1] == "dive":
					while main.vista_time < val * float(main.vista["dive_seconds"]):
						main.advance(0.03)
				else:
					while main.mode == main.Mode.DIVE:
						main.advance(0.05)
					main.vista_time = val if q[1] == "gaze" else 99.0
					if q[1] == "rise":
						main.advance(0.01)
						while main.vista_time < val * float(main.vista["rise_seconds"]):
							main.advance(0.03)
		main.ui._more.visible = q.has("more")
		if q[1] != "swap":
			await _save(main, args[0], q[0])
		print(q[0], ": пройдено ", int(main.walked), " из ", int(main.region.length), ", час ", snappedf(main.hour, 0.01))
	quit()


func _save(main: Node, dir: String, file: String) -> void:
	for i: int in 5:
		main.present()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, file])
