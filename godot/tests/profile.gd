extends SceneTree
## Во что обходится каждая часть картинки: godot --path . --disable-vsync -s tests/profile.gd

var main: Node


func _initialize() -> void:
	_run.call_deferred()


func _time(label: String, base: float) -> float:
	for i: int in 3:
		main.present()
		await process_frame
	var t: int = Time.get_ticks_usec()
	for i: int in 24:
		main.advance(1.0 / 60.0)
		main.present()
		await process_frame
	var ms: float = (Time.get_ticks_usec() - t) / 24000.0
	print("%-34s %6.1f мс%s" % [label, ms, "" if base <= 0.0 else "   экономит %.1f" % (base - ms)])
	return ms


func _run() -> void:
	Engine.max_fps = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.hold = true
	root.add_child(main)
	await process_frame
	main.restart(true)
	while main.walked < 700.0:
		main.advance(0.1)
	var base: float = await _time("всё вместе", 0.0)
	var map: MapView = main.map
	var groups: Dictionary = {"пергамент": [map.get_child(1)], "земля": [map.get_child(2)], "всё стоячее (горы, лес, туман)": [map._things], "туман": map._mist, "облака": map._clouds, "кнопки": [main.ui]}
	for k: String in groups:
		for n: Node in groups[k]:
			n.set("visible", false)
		await _time("без: " + k, base)
		for n: Node in groups[k]:
			n.set("visible", true)
	map._shadows.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _time("без: тени", base)
	map._shadows.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var fv: SubViewport = main.fog._soft
	fv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _time("без: сглаживание тумана войны", base)
	fv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	map.visible = false
	map._shadows.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _time("пустой экран", base)
	quit()
