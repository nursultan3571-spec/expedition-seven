extends SceneTree
## Снимает ролик с настоящим ходом времени: godot --path . --write-movie x.avi --fixed-fps 24 -s tests/film.gd -- <место> <секунд>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	if a[0] == "start":
		main.toggle_go()
	else:
		main.jump_to(a[0])
	await create_timer(float(a[1])).timeout
	quit()
