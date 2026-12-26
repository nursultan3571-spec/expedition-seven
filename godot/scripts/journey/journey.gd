class_name Journey
extends Node
## Сцена похода: связывает правила (JourneyState), карту края и кнопки. Сама правил не знает.

const SPEEDS: Array[float] = [1.0, 3.0, 10.0]
const GATHER: float = 1.4        # за сколько секунд отряд рассаживается у костра

var trip: JourneyData
var state: JourneyState
var region: Region
var fog: WarFog = WarFog.new()
var light: Daylight = Daylight.new()
var map: MapView
var signs: RoadSigns
var ui: JourneyHud
var sound: SoundScape
var camera: MapCamera = MapCamera.new()
var screen_quality: ScreenQuality = ScreenQuality.new()
var speed: float = 1.0
var overview: bool = false
var chosen: String = ""          # дорога, выбранная на развилке, но ещё не начатая
var clock: float = 0.0
var hold: bool = false           # проверки двигают время сами

var _steps: PackedVector2Array = []      # следы ведущего: спутники идут по ним
var _dir: Vector2 = Vector2.UP
var _look_wait: float = 0.0
var _camp: Node2D
var _camp_at: Vector2
var _sit: float = 0.0


func _ready() -> void:
	trip = JourneyData.load_journey("chapter_one")
	region = Region.load_region(trip.data["region"], trip.data["region"])
	var party: Array = trip.data["party"].map(func(h: Dictionary) -> String: return h["sprite"])
	region.data["party"] = party
	region.data["labels"] = _place_labels()
	light.set_hour(trip.start_hour)
	fog.setup(region, self)
	map = MapView.new()
	add_child(map)
	map.setup(region, fog)
	signs = RoadSigns.new()
	map.add_child(signs)
	signs.setup(region)
	sound = SoundScape.new()
	add_child(sound)
	ui = JourneyHud.new()
	add_child(ui)
	ui.setup(self)
	camera.tapped.connect(_on_tapped)
	get_viewport().disable_3d = true
	screen_quality.attach(get_viewport())
	restart()


func _place_labels() -> Array:
	var all: Array = []
	for id: String in trip.places:
		var at: Array = region.data["places"][id]["label"]
		all.append({"text": trip.places[id]["name"], "x": at[0], "y": at[1], "size": 46 if trip.is_exit(id) else (38 if trip.places[id]["type"] == "stop" else 28), "angle": 0.0})
	return all


func restart(dice: int = 0) -> void:
	state = JourneyState.new(trip, dice)
	state.set_out.connect(func(_r: String) -> void: _leave_place())
	state.arrived.connect(func(_p: String) -> void: refresh())
	state.evening.connect(refresh)
	state.woke.connect(_strike_camp)
	state.whispered.connect(func(t: String) -> void: ui.say(t))
	fog.clear()
	chosen = ""
	overview = false
	camera.free = false
	_strike_camp()
	_sit = 0.0
	var p: Vector2 = party_at()
	_steps = [p + Vector2(-70, 62), p + Vector2(-34, 30), p]
	_look_now()
	fog.settle(3.0)
	light.set_hour(state.hour_of_day())
	refresh()
	_camera(0.0, true)


func screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func party_at() -> Vector2:
	if state.mode == JourneyState.Mode.ROAD or state.mode == JourneyState.Mode.EVENING or (state.mode == JourneyState.Mode.CAMP and state.along > 0.0 and state.along < 1.0):
		var path: RoadPath = region.roads[state.road]
		return path.pos_at(state.along * path.length)
	return region.places[state.place]


func _process(dt: float) -> void:
	if not hold:
		screen_quality.watch(dt, clock)
		advance(minf(dt, 0.1))
		present()


## Один шаг времени.
func advance(dt: float) -> void:
	clock += dt
	state.advance(dt, speed)
	_track()
	_look_wait -= dt
	if _look_wait <= 0.0:
		_look_wait = 0.4
		_look_now()
	fog.update(dt * minf(speed, 4.0) if state.mode == JourneyState.Mode.ROAD else dt)
	_sit = move_toward(_sit, 1.0 if state.mode == JourneyState.Mode.CAMP else 0.0, dt / GATHER)
	_camera(dt)
	signs.animate(dt)


func _track() -> void:
	var p: Vector2 = party_at()
	var by: Vector2 = p - _steps[-1]
	if by.length() < 3.0:
		return
	_dir = _dir.lerp(by.normalized(), 0.12)
	_steps.append(p)
	if _steps.size() > 120:
		_steps = _steps.slice(60)


## Место на следах ведущего, отстающее на gap. Возвращает точку и направление шага.
func _behind(gap: float) -> Array[Vector2]:
	var from: Vector2 = party_at()
	var way: Vector2 = _dir
	for i: int in range(_steps.size() - 1, -1, -1):
		var to: Vector2 = _steps[i]
		var d: float = from.distance_to(to)
		if d > 0.01:
			way = (from - to) / d
		if d >= gap:
			return [from.lerp(to, gap / maxf(d, 0.001)), way]
		gap -= d
		from = to
	return [from, way]


func _look_now() -> void:
	var p: Vector2 = party_at()
	fog.look(p, region.elevation(p), light.night)


func _camera(dt: float, snap: bool = false) -> void:
	var sc: Vector2 = screen()
	var z: float = MapCamera.base_zoom(sc, screen_quality.density()) * camera.user_zoom
	var to: Vector2 = party_at()
	var low: float = ui.covered() * 0.5          # карточка закрывает низ: середину кадра поднимаем
	if overview:
		z = maxf(sc.x / (region.size.x + 200.0), sc.y / (region.size.y + 200.0))
		var half: float = sc.y / z * 0.5
		to = Vector2(region.size.x * 0.5, clampf(to.y, minf(half - 100.0, region.size.y * 0.5), maxf(region.size.y + 100.0 - half, region.size.y * 0.5)))
	else:
		match state.mode:
			JourneyState.Mode.ROAD, JourneyState.Mode.EVENING:
				to += Vector2(_dir.x * 60.0, _dir.y * 90.0 - 40.0)
			JourneyState.Mode.FORK:
				var box: Rect2 = Rect2(to, Vector2.ZERO)
				for id: String in trip.choices(state.place):
					box = box.expand(region.roads[id].pos_at(minf(430.0, region.roads[id].length)))
				box = box.grow(90.0)
				z = clampf(minf(sc.x / box.size.x, (sc.y - low * 2.0 - ui.header()) / box.size.y), z * 0.45, z)
				to = box.get_center() - Vector2(0, ui.header() * 0.5 / z)
			JourneyState.Mode.CAMP:
				to = _camp_at + Vector2(0, -20)
				z *= 1.35
			_:
				to.y -= 50.0
		to.y += low / z
	camera.follow(map, to, z, dt, snap)


func present() -> void:
	var sc: Vector2 = screen()
	var p: Vector2 = party_at()
	RenderingServer.global_shader_parameter_set("g_time", clock)
	light.set_hour(state.hour_of_day())
	var flicker: float = 1.0 + 0.05 * sin(clock * 9.0) + 0.03 * sin(clock * 23.0)
	RenderingServer.global_shader_parameter_set("g_lamp0", Vector3(p.x, p.y - 14.0, 150.0 * flicker))
	RenderingServer.global_shader_parameter_set("g_lamp1", Vector3(_camp_at.x, _camp_at.y, maxf(1.0, 210.0 * flicker * _sit)))
	_pose_party()
	map.animate(clock, p, light)
	map.show_clouds = not overview
	map.apply_camera(sc)
	var top: float = ui.header()
	signs.keep_in(Rect2(map.cam + Vector2(-sc.x * 0.5, top - sc.y * 0.5) / map.zoom, (sc - Vector2(0, top)) / map.zoom))
	ui.present(sc, screen_quality.density())
	sound.present(false, 0.0, state.mode == JourneyState.Mode.ROAD)


func _pose_party() -> void:
	const SEATS: Array[Vector2] = [Vector2(-40, 4), Vector2(-4, 34), Vector2(38, 10)]
	var walking: bool = state.mode == JourneyState.Mode.ROAD
	for i: int in map.hero_pos.size():
		var at: Array[Vector2] = _behind(MapView.HERO_GAP * map.hero_size * i)
		var row: int = 0 if walking else 1
		var pos: Vector2 = at[0].lerp(_camp_at + SEATS[i % SEATS.size()], smoothstep(0.0, 1.0, _sit))
		var left: bool = at[1].x < -0.12
		if _sit > 0.6:
			left = SEATS[i % SEATS.size()].x > 0.0       # лицом к костру
		var phase: float = clock * (7.0 * (1.0 if speed <= 1.0 else 1.4) if row == 0 else 1.8) + i * 1.95
		map.pose_hero(i, pos, row, left, phase)


## Что показать после смены состояния.
func refresh() -> void:
	if state.mode == JourneyState.Mode.FORK:
		var names: Dictionary = {}
		for id: String in trip.choices(state.place):
			names[id] = trip.roads[id]["name"]
		signs.show_fork(region.places[state.place], trip.choices(state.place), names)
		signs.choose(chosen)
	else:
		signs.clear()
	ui.refresh()


func _leave_place() -> void:
	chosen = ""
	camera.free = false
	overview = false
	refresh()


func go_on() -> void:
	state.go_on()
	refresh()


func choose(id: String) -> void:
	chosen = id
	camera.free = false
	signs.choose(id)
	ui.refresh()


func take_chosen() -> void:
	if chosen != "":
		state.take(chosen)


func stay() -> void:
	state.stay()
	chosen = ""
	refresh()


func walk_on() -> void:
	state.walk_on()
	refresh()


func make_camp() -> void:
	if not state.can_camp():
		return
	var p: Vector2 = party_at()
	state.camp()
	overview = false
	camera.free = false
	_camp_at = region.free_spot(p)
	_strike_camp()
	_camp = map.pitch([["tent1", Vector2(58, -46), 0.62], ["fire", Vector2.ZERO, 0.5]], _camp_at)
	refresh()


func _strike_camp() -> void:
	if _camp != null:
		_camp.queue_free()
		_camp = null
	if ui != null and state != null and state.mode != JourneyState.Mode.CAMP:
		refresh()


func set_speed(k: float) -> void:
	speed = k
	ui.refresh()


func toggle_overview() -> void:
	overview = not overview
	camera.free = false
	ui.refresh()


func _on_tapped(at: Vector2) -> void:
	if state.mode == JourneyState.Mode.FORK and not overview:
		var id: String = signs.road_at(at)
		if id != "":
			choose(id)


func _unhandled_input(e: InputEvent) -> void:
	camera.input(e, map, screen())
