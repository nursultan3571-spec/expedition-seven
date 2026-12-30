extends Node
## Ход пробы: дорога сверху, пейзаж сбоку (менее важные места) и раскрытие взглядом вверх (особые места).

enum Mode { MAP, DIVE, GAZE, RISE, SIDE }

var region: Region
var fog: WarFog = WarFog.new()
var light: Daylight = Daylight.new()
var map: MapView
var ui: Hud
var sound: SoundScape
var camera: MapCamera = MapCamera.new()
var screen_quality: ScreenQuality = ScreenQuality.new()
var mode: Mode = Mode.MAP
var walked: float = 0.0
var going: bool = false
var fast: bool = false
var hour: float = 8.0
var clock: float = 0.0
var overview: bool = false
var hold: bool = false           # проверки двигают время сами
var veil: float = 0.0
var vista: Dictionary = {}       # особое место, которое сейчас показываем
var vista_time: float:           # секунд от начала показа
	get: return show.time if show.is_on() else _side_time
	set(v):
		if show.is_on():
			show.time = v
		else:
			_side_time = v
var show: VistaShow = VistaShow.new()    # раскрытие взглядом вверх

var _views: Dictionary = {}      # id особого места → сцена
var _seen: Dictionary = {}
var _veil_to: Dictionary = {}    # место, к которому ведёт завеса
var _look_wait: float = 0.0
var _side_time: float = 0.0


func _ready() -> void:
	region = Region.load_region("region_01_pass", "region_01")
	hour = float(region.data["start_hour"])
	light.set_hour(hour)
	fog.setup(region, self)
	map = MapView.new()
	add_child(map)
	map.setup(region, fog)
	for v: Dictionary in region.vistas:
		if v["type"] == "side":
			var s: VistaSide = VistaSide.new()
			add_child(s)
			s.setup(region, v, fog)
			s.visible = false
			_views[v["id"]] = s
		else:
			add_child(show)
			show.setup(map, region, v)
			_stand(v)
			_views[v["id"]] = show.gaze
	show.opened.connect(_set_mode.bind(Mode.GAZE))
	show.closed.connect(_leave_gaze)
	show.finished.connect(_resume)
	sound = SoundScape.new()
	add_child(sound)
	show.theme_due.connect(sound.play_theme)
	ui = Hud.new()
	add_child(ui)
	ui.setup(self)
	RenderingServer.global_shader_parameter_set("g_lamp1", _v3(region.data["lamps"][0]))
	RenderingServer.global_shader_parameter_set("g_lamp2", _v3(region.data["lamps"][1]))
	get_viewport().disable_3d = true
	screen_quality.attach(get_viewport())
	restart(false)
	show.warm()


## Трое на уступе и земля под ними: здесь она нарисована заранее.
func _stand(v: Dictionary) -> void:
	var sheets: Array[Texture2D] = []
	for n: String in region.data["party"]:
		sheets.append(load("res://art/heroes/%s_big.webp" % n))
	var q: Array = v["near"]["rect"]
	var by_road: Callable = func(p: Vector2) -> bool:
		return range(-160, 180, 12).any(func(d: int) -> bool: return region.pos_at(float(v["s"]) + d).distance_to(p) < 22.0)
	show.gaze.stand(region.pos_at(float(v["s"])), region.tex("vista", v["near"]["tex"]), Rect2(q[0], q[1], q[2], q[3]), sheets, v["party"], by_road)


func _set_mode(m: Mode) -> void:
	mode = m
	ui.refresh()


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func density() -> float:
	return screen_quality.density()


func restart(go: bool = true) -> void:
	_leave_vista()
	walked = float(region.data["start_at"])
	hour = float(region.data["start_hour"])
	_seen.clear()
	fog.clear()
	camera.free = false
	going = go
	_look_now()
	fog.settle(3.0)
	_camera(0.0, true)
	ui.refresh()


func _look_now() -> void:
	var p: Vector2 = region.pos_at(walked)
	fog.look(p, region.elevation(p), light.night)


func _process(dt: float) -> void:
	if not hold:
		screen_quality.watch(dt, clock)
		advance(minf(dt, 0.1))
		present()


## Один шаг времени.
func advance(dt: float) -> void:
	clock += dt
	var v: float = dt * (3.0 if fast else 1.0)
	match mode:
		Mode.MAP: _advance_map(dt, v)
		Mode.DIVE, Mode.RISE:
			show.advance(dt)
		Mode.GAZE:
			hour = minf(23.0, hour + dt * 0.02)
			show.advance(dt)
		Mode.SIDE:
			vista_time += v
			hour = minf(23.0, hour + v * float(vista["hour_speed"]))
			var total: float = float(vista["seconds"])
			veil = maxf(1.0 - vista_time / 1.6, smoothstep(total - 1.4, total - 0.1, vista_time))
			if vista_time >= total:
				_leave_side()
	fog.update(v if mode == Mode.MAP else dt)


func _advance_map(dt: float, v: float) -> void:
	if not _veil_to.is_empty():
		veil = minf(1.0, veil + dt / 1.1)
		if veil >= 1.0:
			_enter_side(_veil_to)
			return
	else:
		veil = maxf(0.0, veil - dt / 1.5)
	if going and _veil_to.is_empty():
		walked = minf(region.length, walked + v * float(region.data["walk_speed"]))
		hour = minf(23.0, hour + v * float(region.data["hour_speed"]))
		for q: Dictionary in region.vistas:
			if not _seen.has(q["id"]) and walked >= float(q["s"]):
				_approach(q)
				break
		if walked >= region.length:
			going = false
			ui.refresh()
	_camera(dt)
	_look_wait -= dt
	if _look_wait <= 0.0:
		_look_wait = 0.4
		_look_now()


func _approach(v: Dictionary) -> void:
	_seen[v["id"]] = true
	walked = float(v["s"])
	overview = false
	camera.free = false
	if v["type"] == "side":
		_veil_to = v
		return
	vista = v
	show.start(region.pos_at(walked), region.dir_at(walked) * float(region.data["walk_speed"]) * (3.0 if fast else 1.0))
	sound.duck(true)
	_set_mode(Mode.DIVE)


func _enter_side(v: Dictionary) -> void:
	_veil_to = {}
	vista = v
	mode = Mode.SIDE
	vista_time = 0.0
	veil = 1.0
	map.set_active(false)
	(_views[v["id"]] as VistaSide).visible = true
	RenderingServer.global_shader_parameter_set("g_fog_on", 0.0)
	ui.refresh()


func _leave_side() -> void:
	(_views[vista["id"]] as VistaSide).visible = false
	# по дороге через ущелье отряд видел всё, мимо чего прошёл
	var s: float = float(vista["s"])
	while s < float(vista["s_end"]):
		var p: Vector2 = region.pos_at(s)
		fog.look(p, region.elevation(p), light.night)
		fog.settle(1.2)
		s += 90.0
	walked = maxf(walked, float(vista["s_end"]))
	mode = Mode.MAP
	map.set_active(true)
	RenderingServer.global_shader_parameter_set("g_fog_on", 1.0 if ui.fog_on else 0.0)
	veil = 1.0
	_look_now()
	_camera(0.0, true)
	ui.refresh()


func _leave_gaze() -> void:
	# что увидели с уступа, то остаётся на карте раскрашенным
	var r: Dictionary = vista["reveal"]
	fog.look(region.pos_at(walked), float(r["elevation"]), 0.0, float(r["radius"]))
	fog.settle(3.0)
	sound.duck(false)
	_set_mode(Mode.RISE)


func _resume() -> void:
	going = true
	_set_mode(Mode.MAP)


func _leave_vista() -> void:
	show.stop()
	for v: Node in _views.values():
		if v is VistaSide:
			(v as VistaSide).visible = false
	mode = Mode.MAP
	_veil_to = {}
	veil = 0.0
	map.set_active(true)
	sound.duck(false)
	RenderingServer.global_shader_parameter_set("g_fog_on", 1.0 if ui == null or ui.fog_on else 0.0)


## Касание во время особого места сразу ведёт к возвращению.
func skip_vista() -> void:
	if mode == Mode.SIDE:
		vista_time = maxf(vista_time, float(vista["seconds"]) - 1.4)
	elif mode == Mode.GAZE:
		show.skip()
		sound.stop_theme()


## Перенести отряд чуть раньше особого места.
func jump_to(id: String) -> void:
	for v: Dictionary in region.vistas:
		if v["id"] != id:
			continue
		_leave_vista()
		var to: float = maxf(0.0, float(v["s"]) - 45.0)
		var s: float = minf(walked, to)
		while s < to:
			var p: Vector2 = region.pos_at(s)
			fog.look(p, region.elevation(p), light.night)
			fog.settle(1.5)
			s += 90.0
		for q: Dictionary in region.vistas:
			if float(q["s"]) < to:
				_seen[q["id"]] = true
			else:
				_seen.erase(q["id"])
		walked = to
		if hour < 13.0 or hour > 17.5:
			hour = 15.0
		going = true
		overview = false
		camera.free = false
		veil = 1.0
		_look_now()
		_camera(0.0, true)
		ui.refresh()


func _camera(dt: float, snap: bool = false) -> void:
	var sc: Vector2 = screen()
	var p: Vector2 = region.pos_at(walked)
	var to: Vector2
	var z: float
	if overview:
		z = maxf(minf(sc.x / 2500.0, sc.y / 3300.0), sc.x / 3300.0)
		to = Vector2(region.size.x * 0.5, region.size.y * 0.5 if sc.y / z > region.size.y else clampf(p.y - 300.0, sc.y / z * 0.5 - 60.0, region.size.y + 60.0 - sc.y / z * 0.5))
	else:
		var dir: Vector2 = region.dir_at(walked)
		z = MapCamera.base_zoom(sc, density()) * lerpf(1.0, 1.16, smoothstep(80.0, 300.0, region.elevation(p))) * camera.user_zoom
		to = p + Vector2(dir.x * 60.0, dir.y * 90.0 - 40.0)
	camera.follow(map, to, z, dt, snap)


func present() -> void:
	var sc: Vector2 = screen()
	RenderingServer.global_shader_parameter_set("g_time", clock)
	light.set_hour(hour)
	var p: Vector2 = region.pos_at(walked)
	RenderingServer.global_shader_parameter_set("g_lamp0", Vector3(p.x, p.y - 14.0, 150.0 * (1.0 + 0.05 * sin(clock * 9.0) + 0.03 * sin(clock * 23.0))))
	match mode:
		Mode.GAZE:
			show.present(clock, sc)
		Mode.SIDE:
			(_views[vista["id"]] as VistaSide).show_at(vista_time, clock, sc, light, map.hero_size)
		_:
			show.present(clock, sc)
			_pose_party()
			map.animate(clock, p, light)
			map.show_clouds = not overview
			map.apply_camera(sc)
	ui.present(sc, density())
	sound.present(mode == Mode.GAZE, _hint(), going and mode == Mode.MAP)


## Насколько близко ещё не увиденное особое место.
func _hint() -> float:
	for v: Dictionary in region.vistas:
		if v.has("hint") and not _seen.has(v["id"]):
			return clampf(1.0 - (float(v["s"]) - walked) / float(v["hint"]), 0.0, 1.0)
	return 0.0


func _pose_party() -> void:
	var gap: float = MapView.HERO_GAP * map.hero_size
	for i: int in 3:
		var s: float = clampf(walked + (1 - i) * gap, 0.0, region.length)
		var at: Vector2 = region.pos_at(s)
		var moving: bool = going and mode == Mode.MAP and _veil_to.is_empty() and walked < region.length
		var row: int = 0 if moving else 1
		if mode == Mode.DIVE or mode == Mode.RISE:
			at = show.hero_at(at, vista["party"][i])
			row = 3 if show.stand() > 0.55 else 0
		var phase: float = clock * (7.0 if row == 0 else 1.8) * (1.4 if fast and row == 0 else 1.0) + i * 1.95
		map.pose_hero(i, at, row, row < 2 and region.dir_at(s).x < -0.12, phase)


func toggle_go() -> void:
	if walked >= region.length:
		restart()
		return
	going = not going
	camera.free = false
	if going:
		overview = false
	ui.refresh()


func toggle_overview() -> void:
	overview = not overview
	camera.free = false
	ui.refresh()


func set_hour(h: float) -> void:
	hour = h
	_look_wait = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if mode == Mode.GAZE or mode == Mode.SIDE:
		if (e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (e is InputEventKey and (e as InputEventKey).pressed):
			skip_vista()
		return
	if mode != Mode.MAP:
		return
	camera.input(e, map, screen())
	if e.is_action_pressed("ui_accept"):
		toggle_go()
