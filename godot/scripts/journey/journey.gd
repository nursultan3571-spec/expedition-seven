class_name Journey
extends Node
## Сцена похода: связывает поход (Session), карточки (CardDeck), карту края, бой на экране и звук. Сама правил не знает.

const SPEEDS: Array[float] = [1.0, 3.0, 10.0]
const GATHER: float = 1.4        # за сколько секунд отряд рассаживается у костра
const SEATS: Array[Vector2] = [Vector2(-40, 4), Vector2(-4, 34), Vector2(38, 10)]

var session: Session
var deck: CardDeck = CardDeck.new()
var region: Region
var fog: WarFog = WarFog.new()
var light: Daylight = Daylight.new()
var map: MapView
var signs: RoadSigns
var ui: JourneyHud
var stage: BattleStage           # есть только во время боя
var vista: JourneyVista = JourneyVista.new()     # раскрытие особых мест
var sound: SoundScape
var camera: MapCamera = MapCamera.new()
var screen_quality: ScreenQuality = ScreenQuality.new()
var speed: float = 1.0
var volume: float = 0.8
var overview: bool = false
var clock: float = 0.0
var hold: bool = false           # проверки двигают время сами
var saves_folder: String = "user://journey"

var _steps: PackedVector2Array = []      # следы ведущего: спутники идут по ним
var _dir: Vector2 = Vector2.UP
var _look_wait: float = 0.0
var _looks: Array = []           # чьи фигурки сейчас на карте
var _others: Array[Dictionary] = []      # встречные: figure, at, art — рисунок врага или "" для кандидата
var _camp: Node2D
var _camp_at: Vector2
var _sit: float = 0.0
var _picture_clock: float = 0.0
var _picture: CampPicture        # привал во весь экран, пока отряд сидит


func _ready() -> void:
	session = Session.new("chapter_one", SaveStore.new(saves_folder))
	session.view_state = func() -> Dictionary: return {"fog": fog.pack(), "vistas": vista.seen}
	region = Region.load_region(session.trip.data["region"], session.trip.data["region"])
	region.data["labels"] = _place_labels()
	light.set_hour(session.trip.start_hour)
	fog.setup(region, self)
	map = MapView.new()
	add_child(map)
	map.setup(region, fog)
	signs = RoadSigns.new()
	map.add_child(signs)
	signs.setup(region)
	sound = SoundScape.new()
	add_child(sound)
	add_child(vista)
	vista.setup(self)
	ui = JourneyHud.new()
	add_child(ui)
	ui.setup(self)
	set_volume(float(session.saves.take("settings").get("volume", volume)))
	camera.tapped.connect(_on_tapped)
	get_viewport().disable_3d = true
	screen_quality.attach(get_viewport())
	add_child(deck)
	session.began.connect(_set_out)      # карта готова раньше карточки
	deck.setup(session)
	session.chose.connect(func(id: String) -> void:
		camera.free = false
		signs.choose(id))
	session.fight_began.connect(_open_stage)
	deck.dealt.connect(_on_dealt)
	deck.looked_around.connect(toggle_overview)
	deck.samples_asked.connect(func() -> void: get_tree().change_scene_to_file.call_deferred("res://scenes/samples.tscn"))
	ui.cards.clicked.connect(sound.play.bind("click"))
	_set_out()
	deck.resume()


func _place_labels() -> Array:
	var all: Array = []
	var trip: JourneyData = session.trip
	for id: String in trip.places:
		var at: Array = region.data["places"][id]["label"]
		all.append({"text": trip.places[id]["name"], "x": at[0], "y": at[1], "size": 46 if trip.is_exit(id) else (38 if trip.places[id]["type"] == "stop" else 28), "angle": 0.0})
	return all


## Поход начат, загружен или закончен: карта, следы и камера собираются заново.
func _set_out() -> void:
	if not session.state.whispered.is_connected(ui.say):
		session.state.whispered.connect(ui.say)
	fog.clear()
	fog.unpack(session.loaded_view.get("fog", ""))
	vista.reset(session.loaded_view.get("vistas", []))
	overview = false
	camera.free = false
	_strike_camp()
	if stage != null:
		stage.queue_free()
		stage = null
	var p: Vector2 = party_at()
	_steps = [p + Vector2(-70, 62), p + Vector2(-34, 30), p]
	if session.state.on_road():
		_steps.clear()
		var path: RoadPath = region.roads[session.state.road]
		var s: float = session.state.along * path.length
		for back: float in [90.0, 60.0, 30.0, 0.0]:
			_steps.append(path.pos_at(clampf(s + (back if session.state.back else -back), 0.0, path.length)))
		_dir = _steps[-2].direction_to(p) if _steps[-2] != p else _dir
	_look_now()
	fog.settle(3.0)
	light.set_hour(session.state.hour_of_day())
	_sync_party()
	_sync_camp()
	_sit = 1.0 if session.state.camp != null else 0.0
	_camera(0.0, true)


func screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func party_at() -> Vector2:
	var s: JourneyState = session.state
	if s.on_road():
		var path: RoadPath = region.roads[s.road]
		return path.pos_at(s.along * path.length)
	return region.places[s.place]


func _process(dt: float) -> void:
	if not hold:
		screen_quality.watch(dt, clock)
		advance(minf(dt, 0.1))
		present()


## Один шаг времени. Пока на столе карточка, поход стоит.
func advance(dt: float) -> void:
	clock += dt
	var s: JourneyState = session.state
	if vista.is_on():                # отряд смотрит на гору, поход стоит
		vista.advance(dt)
		fog.update(dt)
		return
	if stage != null:
		stage.advance(dt)
	elif deck.card == null and not vista.holds():
		s.advance(dt, speed)
	_track()
	_look_wait -= dt
	if _look_wait <= 0.0:
		_look_wait = 0.4 if speed < 5.0 else 0.2      # на ×10 отряд успевает уйти дальше
		_look_now()
	fog.update(dt * minf(speed, 4.0) if s.mode == JourneyState.Mode.ROAD else dt)
	vista.watch(dt)
	_sit = move_toward(_sit, 1.0 if s.mode == JourneyState.Mode.CAMP else 0.0, dt / GATHER)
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


## Скорость отряда по карте, точек в секунду.
func pace() -> Vector2:
	var s: JourneyState = session.state
	return _dir * region.roads[s.road].length / (float(s.trip.roads[s.road]["hours"]) * s.trip.seconds_per_hour) * speed if s.on_road() else Vector2.ZERO


## Место на следах ведущего, отстающее на gap. Возвращает точку и направление шага.
func behind(gap: float) -> Array[Vector2]:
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
	var s: JourneyState = session.state
	var sc: Vector2 = screen()
	var z: float = MapCamera.base_zoom(sc, screen_quality.density()) * camera.user_zoom
	var to: Vector2 = party_at()
	var low: float = 0.0 if overview or ui.covered() <= 0.0 else (ui.covered() - ui.header()) * 0.5      # кадр держим между кнопками и карточкой
	if overview:
		z = maxf(sc.x / (region.size.x + 200.0), sc.y / (region.size.y + 200.0))
		var half: float = sc.y / z * 0.5
		to = Vector2(region.size.x * 0.5, clampf(to.y, minf(half - 100.0, region.size.y * 0.5), maxf(region.size.y + 100.0 - half, region.size.y * 0.5)))
	elif stage != null:
		z *= 1.5
	else:
		match s.mode:
			JourneyState.Mode.ROAD, JourneyState.Mode.EVENING:
				to += Vector2(_dir.x * 60.0, _dir.y * 90.0 - 40.0) if s.meetings.pending.is_empty() else _dir * 60.0
			JourneyState.Mode.FORK:
				var box: Rect2 = Rect2(to, Vector2.ZERO)
				for id: String in s.trip.choices(s.place):
					box = box.expand(region.roads[id].pos_at(minf(430.0, region.roads[id].length)))
				box = box.grow(90.0)
				z = clampf(minf(sc.x / box.size.x, (sc.y - ui.covered() - ui.header()) / box.size.y), z * 0.45, z)
				to = box.get_center()
			JourneyState.Mode.CAMP:
				to = _camp_at + Vector2(0, -20)
				z *= 2.2
			_:
				to.y -= 50.0
		to.y += low / z
	camera.follow(map, to, z, dt, snap)


func present() -> void:
	var s: JourneyState = session.state
	var sc: Vector2 = screen()
	var p: Vector2 = party_at()
	RenderingServer.global_shader_parameter_set("g_time", clock)
	light.set_hour(s.hour_of_day())
	var flicker: float = 1.0 + 0.05 * sin(clock * 9.0) + 0.03 * sin(clock * 23.0)
	RenderingServer.global_shader_parameter_set("g_lamp0", Vector3(p.x, p.y - 14.0, 150.0 * flicker))
	RenderingServer.global_shader_parameter_set("g_lamp1", Vector3(_camp_at.x, _camp_at.y, maxf(1.0, 210.0 * flicker * _sit)))
	if vista.is_on():
		vista.present(sc)
	else:
		_sync_party()
		_sync_camp()
		_pose_party()
	_pose_others()
	_show_camp()
	map.animate(clock, p, light)
	map.show_clouds = not overview
	map.apply_camera(sc)
	var top: float = ui.header()
	var d: float = screen_quality.density()
	signs.keep_in(Rect2(map.cam + Vector2(-sc.x * 0.5, top - sc.y * 0.5) / map.zoom, (sc - Vector2(0, top)) / map.zoom), d / map.zoom)
	ui.present(sc, d)
	if stage != null:
		stage.light = light
		stage.place(sc / d, ui.header() / d)
	sound.around = "battle" if stage != null else ("camp" if s.mode == JourneyState.Mode.CAMP else "")
	sound.present(vista.is_open(), vista.nearness(), s.mode == JourneyState.Mode.ROAD and deck.card == null and not vista.is_on())


# ---- фигурки ----

func _sync_party() -> void:
	var now: Array = session.state.party.heroes.map(func(h: Hero) -> String: return LookSheet.hero_path(h))
	if now == _looks:
		return
	_looks = now
	var sheets: Array[Texture2D] = []
	for path: String in now:
		sheets.append(load(path))
	map.set_party(sheets, LookSheet.HERO_GRID)


func _pose_party() -> void:
	var s: JourneyState = session.state
	var walking: bool = s.mode == JourneyState.Mode.ROAD and deck.card == null and stage == null
	for i: int in map.heroes.size():
		var f: MapFigure = map.heroes[i]
		var at: Array[Vector2] = behind(MapView.HERO_GAP * map.hero_size * i)
		var seat: Vector2 = SEATS[i % SEATS.size()]
		var left: bool = seat.x > 0.0 if _sit > 0.6 else at[1].x < -0.12       # у костра лицом к огню
		var frame: int = f.phase_frame(0, clock * 7.0 * (1.0 if speed <= 1.0 else 1.4) + i * 1.95) if walking else LookSheet.idle(clock + i * 1.1)
		if _sit > 0.95:
			frame = LookSheet.LIE if s.camp != null and s.camp.asleep else LookSheet.SIT + int(clock * 0.5 + i * 0.7) % 2
		f.pose(at[0].lerp(_camp_at + seat, smoothstep(0.0, 1.0, _sit)), frame, left, map.hero_size)
		f.visible = stage == null and not (s.camp != null and s.camp.asleep and s.camp.roof)


## Кто стоит на дороге, пока отряд решает: кандидат или противник.
func _meet() -> void:
	for q: Dictionary in _others:
		(q["figure"] as MapFigure).remove()
	_others.clear()
	var met: Dictionary = session.state.meetings.pending
	if met.has("recruit") and session.state.on_road():
		var h: Hero = session.state.meetings.recruits[met["recruit"]][0]
		_others.append({"figure": map.figure(load(LookSheet.hero_path(h)), LookSheet.HERO_GRID, LookSheet.HERO_FOOT), "at": _ahead(64.0, 0.0), "art": ""})
	elif met.has("scene") and session.state.meetings.scenes[met["scene"]].has("fight"):
		var group: Array = Battle.data()["groups"][session.state.meetings.scenes[met["scene"]]["fight"]]
		for i: int in group.size():
			var art: String = Battle.data()["foes"][group[i]]["art"]
			var row: int = i / 3
			var many: int = mini(3, group.size() - row * 3)
			_others.append({"figure": map.figure(load(LookSheet.foe_path(art)), LookSheet.FOE_GRID, LookSheet.FOE_FOOT), "art": art,
				"at": _ahead(112.0 + row * 40.0, (i % 3 - (many - 1) * 0.5) * 44.0)})


## Точка на дороге впереди отряда, side — в сторону от неё.
func _ahead(by: float, side: float) -> Vector2:
	var s: JourneyState = session.state
	if not s.on_road():
		return party_at() + Vector2(side, -by)
	var path: RoadPath = region.roads[s.road]
	var way: float = -1.0 if s.back else 1.0
	var at: float = clampf(s.along * path.length + by * way, 0.0, path.length)
	var here: Vector2 = path.pos_at(at)
	return here + path.pos_at(clampf(at - 12.0 * way, 0.0, path.length)).direction_to(here).orthogonal() * side


func _pose_others() -> void:
	var p: Vector2 = party_at()
	for i: int in _others.size():
		var q: Dictionary = _others[i]
		var f: MapFigure = q["figure"]
		var right: bool = (q["at"] as Vector2).x > p.x
		if q["art"] == "":
			f.pose(q["at"], LookSheet.idle(clock + 2.0), right, map.hero_size)
		else:
			f.pose(q["at"], LookSheet.foe_idle(clock + i * 1.3, q["art"]), not right, map.hero_size * LookSheet.FOE_SCALE)
		f.visible = stage == null


func _sync_camp() -> void:
	var c: Camp = session.state.camp
	if c == null or _camp != null:
		if c == null and _camp != null:
			_strike_camp()
		return
	_camp_at = region.free_spot(party_at())
	_camp = map.pitch([["fire", Vector2.ZERO, 0.5]] if c.roof else [["tent1", Vector2(58, -46), 0.62], ["fire", Vector2.ZERO, 0.5]], _camp_at)
	overview = false
	camera.free = false


## Когда отряд расселся, карта сменяется картиной привала. Под крышей пока остаёмся на карте.
func _show_camp() -> void:
	var c: Camp = session.state.camp
	if _picture == null and c != null and not c.roof and _sit >= 1.0:
		_picture = CampPicture.new(session.state.ground(), session.state.party.heroes, session.state.hour_of_day())
		ui.add_picture(_picture)
	if _picture != null and c != null:
		_picture.visible = not overview
		_picture.size = screen() / screen_quality.density()
		_picture.present(c, session.state.hour_of_day(), ui.free_area(), clock - _picture_clock)
	_picture_clock = clock
	map.visible = not vista.is_open() and (_picture == null or overview or not _picture.is_full())


func _strike_camp() -> void:
	if _picture != null:
		_picture.queue_free()
		_picture = null
	if _camp != null:
		_camp.queue_free()
		_camp = null


# ---- карточки и бой ----

func _on_dealt(c: Card) -> void:
	var s: JourneyState = session.state
	ui.cards.deal(c)
	if s.mode == JourneyState.Mode.FORK and deck.base and c != null:
		var names: Dictionary = {}
		for id: String in s.trip.choices(s.place):
			names[id] = s.trip.roads[id]["name"]
		signs.show_fork(region.places[s.place], s.trip.choices(s.place), names)
		signs.choose(session.chosen)
	else:
		signs.clear()
	if deck.base:
		camera.free = false
		overview = false
	_meet()
	ui.refresh()


func _open_stage() -> void:
	stage = BattleStage.new(session.battle)
	var e: Dictionary = session.state.meetings.scenes[session.scene]
	stage.picture = SceneryView.new(Scenery.new(session.state.meetings.ground_of(session.scene, session.state), e["props"], true), session.state.hour_of_day())
	stage.finished.connect(_close_stage)
	stage.sounded.connect(sound.play)
	ui.add_stage(stage)


func _close_stage() -> void:
	stage.queue_free()
	stage = null
	deck.deal(SceneCards.after_fight(deck))


func open_party() -> void:
	if deck.is_free():
		deck.deal(HeroCards.party(deck))


func open_menu() -> void:
	if deck.is_free():
		deck.deal(MenuCards.menu(deck, ui.menu_blocks()))


func set_speed(k: float) -> void:
	speed = k
	ui.refresh()


func set_volume(v: float) -> void:
	volume = v
	SoundScape.set_volume(v)
	session.saves.put("settings", {"volume": v})


func toggle_overview() -> void:
	overview = not overview
	camera.free = false
	signs.show_route(session.state.route if overview else [])
	ui.refresh()


func _on_tapped(at: Vector2) -> void:
	if session.state.mode == JourneyState.Mode.FORK and deck.base and not overview:
		var id: String = signs.road_at(at)
		if id != "":
			session.choose(id)
			deck.resume()


func _unhandled_input(e: InputEvent) -> void:
	if vista.is_on():
		vista.input(e)
		return
	if e is InputEventKey:
		_key(e)
	elif stage == null:
		camera.input(e, map, screen())


func _key(e: InputEventKey) -> void:
	if not e.pressed or e.echo:
		return
	if e.keycode >= KEY_1 and e.keycode <= KEY_9 and stage == null and not overview:
		deck.press_index(e.keycode - KEY_1)
	elif e.physical_keycode == KEY_M and session.live and stage == null:
		toggle_overview()
	elif e.keycode == KEY_ESCAPE:
		open_menu()
