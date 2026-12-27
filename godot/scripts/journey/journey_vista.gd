class_name JourneyVista
extends Node
## Раскрытие особого места в походе: на какой дороге, когда, кто стоит на уступе. Полёт камеры — VistaShow, пейзаж — VistaGaze.
## Правил похода не касается: пока отряд смотрит, часы стоят.

const PIECE: Rect2 = Rect2(-310, -260, 620, 440)     # земля вокруг отряда, которую берём с карты
const DENSE: float = 3.0
const SPOTS: Array[int] = [1, 2, 0]                  # ведущий посередине
const HINT: float = 420.0                            # за сколько точек дороги крепнет ветер
const SETTLE: float = 0.8                            # пейзаж готовим, когда карточка развилки уже лежит

var seen: Array = []             # id мест, уже показанных в этом походе
var show: VistaShow              # есть, пока раскрытие впереди или идёт

var _game: Journey
var _place: Dictionary = {}
var _road: String = ""           # для какой дороги снята земля
var _ground: Texture2D
var _ready_road: String = ""     # дорога, для которой земля уже снята
var _home: Region                # край, чьи рисунки у этого места
var _info: Dictionary
var _to_load: PackedStringArray = []     # рисунки берём по одному за кадр, чтобы игра не замирала
var _loaded: Array[Resource] = []
var _wait: float = SETTLE
var _backs: bool = false         # на карте фигурки со спины


func setup(game: Journey) -> void:
	_game = game


## Поход начат или загружен.
func reset(shown: Array) -> void:
	seen = shown.duplicate()
	_drop()


func is_on() -> bool:
	return show != null and show.is_on()


## Вместо карты сейчас пейзаж.
func is_open() -> bool:
	return is_on() and show.phase == VistaShow.Phase.GAZE


## Насколько близко особое место, 0..1.
func nearness() -> float:
	var s: JourneyState = _game.session.state
	if _place.is_empty() or is_on() or s.road != _road or not s.on_road() or s.back:
		return 0.0
	return clampf(1.0 - (float(_place["roads"][_road]) - s.along) * _game.region.roads[_road].length / HINT, 0.0, 1.0)


## Отряд у уступа, а пейзаж ещё готовится: на медленном устройстве или на ×10 надо подождать несколько кадров.
func holds() -> bool:
	return _at_ledge() and (show == null or _ready_road != _game.session.state.road)


func _at_ledge() -> bool:
	var s: JourneyState = _game.session.state
	return not _place.is_empty() and not is_on() and s.on_road() and not s.back and _place["roads"].has(s.road) and s.along >= float(_place["roads"][s.road])


## Каждый кадр похода: готовит пейзаж заранее и открывает его, когда отряд дошёл.
func watch(dt: float) -> void:
	var s: JourneyState = _game.session.state
	if not _game.session.live:
		return
	if not _to_load.is_empty():
		_loaded.append(load(_to_load[-1]))
		_to_load.remove_at(_to_load.size() - 1)
		if _to_load.is_empty():
			_build(s)
	elif show == null:
		_wait -= dt
		if _wait <= 0.0:
			_wait = SETTLE
			_look_ahead(s)
	elif s.on_road() and not s.back and _place["roads"].has(s.road):
		if _road != s.road:
			_take_ground(s.road)
		elif _at_ledge() and _ready_road == s.road and s.mode == JourneyState.Mode.ROAD and s.meetings.pending.is_empty() and _game.deck.card == null and _game.stage == null:
			_start()


## Дороги, которые сейчас перед отрядом.
func _ahead(s: JourneyState) -> Array:
	return [s.road] if s.on_road() else (s.trip.choices(s.place) if s.mode == JourneyState.Mode.FORK else [])


func _look_ahead(s: JourneyState) -> void:
	var near: Array = _ahead(s)
	for v: Dictionary in _game.region.vistas:
		if seen.has(v["id"]) or not near.any(func(r: String) -> bool: return v["roads"].has(r)) or (s.on_road() and s.along > float(v["roads"][s.road])):
			continue
		_place = v
		_home = Region.load_region(v["from"][0], v["from"][1])
		_info = (_home.vistas.filter(func(q: Dictionary) -> bool: return q["id"] == v["id"])[0] as Dictionary).duplicate()
		_info.merge(v, true)
		_to_load = VistaGaze.pictures(_home, _info)
		return


func _build(s: JourneyState) -> void:
	show = VistaShow.new()
	add_child(show)
	show.setup(_game.map, _home, _info)
	show.opened.connect(_on_opened)
	show.closed.connect(_on_closed)
	show.finished.connect(_on_finished)
	show.theme_due.connect(_game.sound.play_theme)
	var near: Array = _ahead(s).filter(func(r: String) -> bool: return _place["roads"].has(r))
	_stand(near[0] if not near.is_empty() else _place["roads"].keys()[0], null)
	show.warm()


## Земля под ногами — та же, что на карте: снимаем её, как только выбрана дорога.
func _take_ground(road: String) -> void:
	_road = road
	_ready_road = ""
	_ground = null
	var v: SubViewport = _game.map.ground_piece(_piece(road), DENSE)
	add_child(v)
	for i: int in 3:                 # не frame_post_draw: без экрана он не приходит, и отряд ждал бы вечно
		await get_tree().process_frame
	var shot: Image = v.get_texture().get_image()
	if shot != null and not shot.is_empty() and _road == road:
		shot.generate_mipmaps()
		_ground = ImageTexture.create_from_image(shot)
	if _road == road:
		_ready_road = road
	v.queue_free()


func _piece(road: String) -> Rect2:
	return Rect2(_game.region.ledge(_place, road) + PIECE.position, PIECE.size)


func _stand(road: String, ground: Texture2D) -> void:
	var sheets: Array[Texture2D] = []
	var spots: Array = []
	for h: Hero in _game.session.state.party.heroes:
		spots.append(show.info["party"][SPOTS[sheets.size() % 3]])
		sheets.append(load(LookSheet.back_path(h)))
	var path: RoadPath = _game.region.roads[road]
	var at: float = float(_place["roads"][road]) * path.length
	var near_road: PackedVector2Array = []
	for d: int in range(-330, 340, 14):
		near_road.append(path.pos_at(clampf(at + d, 0.0, path.length)))
	show.gaze.stand(_game.party_at() if _game.session.state.on_road() else _game.region.ledge(_place, road), ground, _piece(road), sheets, spots,
		func(p: Vector2) -> bool: return Array(near_road).any(func(q: Vector2) -> bool: return q.distance_squared_to(p) < 484.0))


func _start() -> void:
	seen.append(_place["id"])
	_stand(_road, _ground)
	_game.overview = false
	_game.camera.free = false
	_game.sound.duck(true)
	show.start(_game.party_at(), _game.pace())


func advance(dt: float) -> void:
	show.advance(dt)


func present(screen: Vector2) -> void:
	show.present(_game.clock, screen)
	if show.phase == VistaShow.Phase.GAZE or not show.is_on():
		return
	var turned: bool = show.stand() > 0.55
	if turned != _backs:
		_turn(turned)
	var map: MapView = _game.map
	for i: int in map.heroes.size():
		var from: Array[Vector2] = _game.behind(MapView.HERO_GAP * map.hero_size * i)
		var f: MapFigure = map.heroes[i]
		var frame: int = f.phase_frame(0, _game.clock * (1.8 if turned else 7.0) + i * 1.95)
		f.pose(show.hero_at(from[0], show.info["party"][SPOTS[i % 3]]), frame, not turned and from[1].x < -0.12, map.hero_size)


## Лицом по дороге или спиной к нам, к пейзажу.
func _turn(backs: bool) -> void:
	_backs = backs
	var sheets: Array[Texture2D] = []
	for h: Hero in _game.session.state.party.heroes:
		sheets.append(load(LookSheet.back_path(h) if backs else LookSheet.hero_path(h)))
	if backs:
		_game.map.set_party(sheets, LookSheet.BACK_GRID, LookSheet.BACK_DENSITY)
	else:
		_game.map.set_party(sheets, LookSheet.HERO_GRID)


func input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (e is InputEventKey and (e as InputEventKey).pressed):
		if is_open():
			show.skip()
			_game.sound.stop_theme()


func _on_opened() -> void:
	_game.ui.refresh()


## Что увидели с уступа, остаётся на карте раскрашенным.
func _on_closed() -> void:
	_game.fog.look(_game.party_at(), float(_place["reveal"]["elevation"]), 0.0, float(_place["reveal"]["radius"]))
	_game.fog.settle(3.0)
	_game.sound.duck(false)


func _on_finished() -> void:
	_drop()
	_game.ui.refresh()


func _drop() -> void:
	if show != null:
		show.stop()
		show.queue_free()
		show = null
	if _backs:
		_turn(false)
	_place = {}
	_road = ""
	_ready_road = ""
	_ground = null
	_to_load.clear()
	_loaded.clear()
	_wait = SETTLE
