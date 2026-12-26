extends Node
## Ход пробы: дорога сверху, пейзаж сбоку (менее важные места) и раскрытие взглядом вверх (особые места).

enum Mode { MAP, DIVE, GAZE, RISE, SIDE }

var region: Region
var fog: WarFog = WarFog.new()
var light: Daylight = Daylight.new()
var map: MapView
var ui: Hud
var sound: SoundScape
var mode: Mode = Mode.MAP
var walked: float = 0.0
var going: bool = false
var fast: bool = false
var hour: float = 8.0
var clock: float = 0.0
var overview: bool = false
var hold: bool = false           # проверки двигают время сами
var veil: float = 0.0
var quality: float = 1.0         # доля чёткости, только в браузере
var vista: Dictionary = {}       # особое место, которое сейчас показываем
var vista_time: float = 0.0

var _views: Dictionary = {}      # id особого места → сцена
var _seen: Dictionary = {}
var _veil_to: Dictionary = {}    # место, к которому ведёт завеса
var _look_wait: float = 0.0
var _user_zoom: float = 1.0
var _free: bool = false
var _free_at: Vector2
var _touch: Dictionary = {}
var _slow: float = 0.0
var _page_width: float = 0.0
var _start_cam: Vector2
var _start_zoom: float = 1.0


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
			var g: VistaGaze = VistaGaze.new()
			add_child(g)
			g.setup(region, v)
			g.set_active(false)
			_views[v["id"]] = g
	sound = SoundScape.new()
	add_child(sound)
	ui = Hud.new()
	add_child(ui)
	ui.setup(self)
	RenderingServer.global_shader_parameter_set("g_lamp1", _v3(region.data["lamps"][0]))
	RenderingServer.global_shader_parameter_set("g_lamp2", _v3(region.data["lamps"][1]))
	get_viewport().disable_3d = true
	if OS.has_feature("web"):
		get_viewport().size_changed.connect(_measure_page)
		_measure_page()
	restart(false)


func _measure_page() -> void:
	_page_width = float(JavaScriptBridge.eval("window.innerWidth"))


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func screen() -> Vector2:
	return get_viewport().get_visible_rect().size


## Плотность экрана: на телефоне и HiDPI всё крупнее. В браузере считаем по ширине страницы, чтобы кнопки не менялись вместе с чёткостью.
func density() -> float:
	if _page_width > 0.0:
		return clampf(screen().x / _page_width, 0.3, 4.0)
	return clampf(DisplayServer.screen_get_scale(), 0.5, 3.0)


func restart(go: bool = true) -> void:
	_leave_vista()
	walked = float(region.data["start_at"])
	hour = float(region.data["start_hour"])
	_seen.clear()
	fog.clear()
	_free = false
	going = go
	_look_now()
	fog.settle(3.0)
	_camera(0.0, true)
	ui.refresh()


func _look_now() -> void:
	var p: Vector2 = region.pos_at(walked)
	fog.look(p, region.elevation(p.y), light.night)


func _process(dt: float) -> void:
	if not hold:
		_watch_speed(dt)
		advance(minf(dt, 0.1))
		present()


## Если кадров мало, в браузере снижаем чёткость, а не плавность.
func _watch_speed(dt: float) -> void:
	_slow = maxf(0.0, _slow + (dt if dt > 1.0 / 32.0 else -dt * 2.0))
	if _slow > 2.0 and clock > 4.0:
		_slow = 0.0
		if OS.has_feature("web") and quality > 0.5:
			quality = maxf(0.5, quality * 0.8)
			JavaScriptBridge.eval("window.e7Quality=%f" % quality)


## Один шаг времени.
func advance(dt: float) -> void:
	clock += dt
	var v: float = dt * (3.0 if fast else 1.0)
	match mode:
		Mode.MAP: _advance_map(dt, v)
		Mode.DIVE:
			vista_time += dt
			if vista_time >= float(vista["dive_seconds"]):
				_enter_gaze()
		Mode.GAZE:
			vista_time += dt
			hour = minf(23.0, hour + dt * 0.02)
			if vista_time >= (_views[vista["id"]] as VistaGaze).seconds:
				_leave_gaze()
		Mode.RISE:
			vista_time += dt
			if vista_time >= float(vista["rise_seconds"]):
				mode = Mode.MAP
				going = true
				ui.refresh()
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
	_free = false
	if v["type"] == "side":
		_veil_to = v
		return
	vista = v
	mode = Mode.DIVE
	vista_time = 0.0
	_start_cam = map.cam
	_start_zoom = map.zoom
	sound.duck(true)
	ui.refresh()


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
		fog.look(p, region.elevation(p.y), light.night)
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


func _enter_gaze() -> void:
	mode = Mode.GAZE
	vista_time = 0.0
	map.set_active(false)
	get_viewport().disable_3d = false
	(_views[vista["id"]] as VistaGaze).set_active(true)
	ui.refresh()


func _leave_gaze() -> void:
	(_views[vista["id"]] as VistaGaze).set_active(false)
	get_viewport().disable_3d = true
	# что увидели с уступа, то остаётся на карте раскрашенным
	var r: Dictionary = vista["reveal"]
	fog.look(region.pos_at(walked), float(r["elevation"]), 0.0, float(r["radius"]))
	fog.settle(3.0)
	mode = Mode.RISE
	vista_time = 0.0
	map.set_active(true)
	sound.duck(false)
	ui.refresh()


func _leave_vista() -> void:
	for v: Node in _views.values():
		if v is VistaGaze:
			(v as VistaGaze).set_active(false)
		else:
			(v as VistaSide).visible = false
	get_viewport().disable_3d = true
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
		var keys: Array = vista["camera"]
		vista_time = maxf(vista_time, float(keys[-3]["t"]))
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
			fog.look(p, region.elevation(p.y), light.night)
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
		_free = false
		veil = 1.0
		_look_now()
		_camera(0.0, true)
		ui.refresh()


func _camera(dt: float, snap: bool = false) -> void:
	var sc: Vector2 = screen()
	var d: float = density()
	var p: Vector2 = region.pos_at(walked)
	var to: Vector2
	var z: float
	if overview:
		z = maxf(minf(sc.x / 2500.0, sc.y / 3300.0), sc.x / 3300.0)
		to = Vector2(region.size.x * 0.5, region.size.y * 0.5 if sc.y / z > region.size.y else clampf(p.y - 300.0, sc.y / z * 0.5 - 60.0, region.size.y + 60.0 - sc.y / z * 0.5))
	else:
		var dir: Vector2 = region.dir_at(walked)
		z = clampf(sqrt(sc.x * sc.y) / d / 1000.0, 0.52, 1.25) * d * lerpf(1.0, 1.16, smoothstep(80.0, 300.0, region.elevation(p.y))) * _user_zoom
		to = p + Vector2(dir.x * 60.0, dir.y * 90.0 - 40.0)
	if _free:
		to = _free_at
	var a: float = 1.0 if snap else 1.0 - exp(-dt * (14.0 if not _touch.is_empty() else 1.7))
	map.cam += (to - map.cam) * a
	map.zoom = exp(lerpf(log(map.zoom), log(z), a))


## Нырок и подъём: вид карты плавно сходится с первым кадром раскрытия.
func _dive_camera(u: float) -> void:
	var close: float = screen().y / VistaGaze.map_view(vista, screen())
	var target: Vector2 = region.pos_at(float(vista["s"])) + Vector2(0, -15)
	var k: float = u * u * (3.0 - 2.0 * u)
	map.zoom = exp(lerpf(log(_start_zoom), log(close), k))
	# держим отряд в кадре: сдвиг считаем в экранных единицах
	var w: float = clampf((1.0 / _start_zoom - 1.0 / map.zoom) / (1.0 / _start_zoom - 1.0 / close), 0.0, 1.0)
	map.cam = _start_cam.lerp(target, w)


func present() -> void:
	var sc: Vector2 = screen()
	RenderingServer.global_shader_parameter_set("g_time", clock)
	light.set_hour(hour)
	var p: Vector2 = region.pos_at(walked)
	RenderingServer.global_shader_parameter_set("g_lamp0", Vector3(p.x, p.y - 14.0, 150.0 * (1.0 + 0.05 * sin(clock * 9.0) + 0.03 * sin(clock * 23.0))))
	match mode:
		Mode.GAZE:
			(_views[vista["id"]] as VistaGaze).show_at(vista_time, clock, sc)
			if vista_time >= float(vista["theme_at"]):
				sound.play_theme()
		Mode.SIDE:
			(_views[vista["id"]] as VistaSide).show_at(vista_time, clock, sc, light, map.hero_size)
		_:
			if mode == Mode.DIVE:
				_dive_camera(clampf(vista_time / float(vista["dive_seconds"]), 0.0, 1.0))
			elif mode == Mode.RISE:
				_dive_camera(1.0 - clampf(vista_time / float(vista["rise_seconds"]), 0.0, 1.0))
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
	var stand: float = 0.0
	if mode == Mode.DIVE:
		stand = smoothstep(0.0, 1.3, vista_time)
	elif mode == Mode.RISE:
		stand = 1.0 - smoothstep(1.0, 2.2, vista_time)
	for i: int in 3:
		var s: float = clampf(walked + (1 - i) * gap, 0.0, region.length)
		var at: Vector2 = region.pos_at(s)
		var moving: bool = going and mode == Mode.MAP and _veil_to.is_empty() and walked < region.length
		var row: int = 0 if moving else 1
		if mode == Mode.DIVE or mode == Mode.RISE:
			at = at.lerp(region.pos_at(float(vista["s"])) + Region.v2(vista["party"][i]) * VistaGaze.UNIT, stand)
			row = 3 if stand > 0.55 else 0
		var phase: float = clock * (7.0 if row == 0 else 1.8) * (1.4 if fast and row == 0 else 1.0) + i * 1.95
		map.pose_hero(i, at, row, row < 2 and region.dir_at(s).x < -0.12, phase)


func toggle_go() -> void:
	if walked >= region.length:
		restart()
		return
	going = not going
	_free = false
	if going:
		overview = false
	ui.refresh()


func toggle_overview() -> void:
	overview = not overview
	_free = false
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
	if e is InputEventMouseButton:
		var b: InputEventMouseButton = e
		if b.button_index == MOUSE_BUTTON_WHEEL_UP and b.pressed:
			_user_zoom = clampf(_user_zoom * 1.10, 0.55, 2.6)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN and b.pressed:
			_user_zoom = clampf(_user_zoom / 1.10, 0.55, 2.6)
		elif b.button_index == MOUSE_BUTTON_LEFT and _touch.size() < 2:
			if b.pressed:
				_touch[-1] = b.position
			else:
				_touch.erase(-1)
	elif e is InputEventMouseMotion and _touch.has(-1) and _touch.size() == 1:
		_drag((e as InputEventMouseMotion).relative)
	elif e is InputEventScreenTouch:
		var q: InputEventScreenTouch = e
		_touch.erase(-1)
		if q.pressed:
			_touch[q.index] = q.position
		else:
			_touch.erase(q.index)
	elif e is InputEventScreenDrag:
		var g: InputEventScreenDrag = e
		_touch.erase(-1)
		if _touch.size() == 2 and _touch.has(g.index):
			var ks: Array = _touch.keys()
			var was: float = (_touch[ks[0]] as Vector2).distance_to(_touch[ks[1]])
			_touch[g.index] = g.position
			var now: float = (_touch[ks[0]] as Vector2).distance_to(_touch[ks[1]])
			_user_zoom = clampf(_user_zoom * now / maxf(was, 1.0), 0.55, 2.6)
		else:
			_touch[g.index] = g.position
			_drag(g.relative)
	elif e.is_action_pressed("ui_accept"):
		toggle_go()


func _drag(by: Vector2) -> void:
	if by.is_zero_approx():
		return
	if not _free:
		_free = true
		_free_at = map.cam
	_free_at = (_free_at - by / map.zoom).clamp(Vector2.ZERO, region.size)
