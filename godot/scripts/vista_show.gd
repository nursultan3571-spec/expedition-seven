class_name VistaShow
extends Node
## Раскрытие особого места одним движением камеры: карта → взгляд вверх → снова карта. Нигде не останавливается:
## скорость, с которой камера падает по карте, переходит в пейзаж (VistaGaze.SWAP_SPEED).
## Общее для похода и шоукейса. Кто идёт и куда, не знает.

signal opened       # карта сменилась пейзажем
signal closed       # пейзаж сменился картой
signal finished     # камера вернулась, можно идти дальше
signal theme_due    # пора играть тему

enum Phase { NONE, DIVE, GAZE, RISE }

var phase: Phase = Phase.NONE
var time: float = 0.0            # секунд от начала части
var info: Dictionary
var gaze: VistaGaze

var _map: MapView
var _spot: Vector2
var _cam: Vector2                # откуда и куда возвращаемся
var _zoom: float = 1.0
var _drift: Vector2              # с какой скоростью камера шла за отрядом
var _theme_done: bool = false
var _haste: float = 1.0          # после касания возвращаемся быстрее


## home — край, которому принадлежат рисунки места.
func setup(map: MapView, home: Region, place: Dictionary) -> void:
	_map = map
	info = place
	gaze = VistaGaze.new()
	add_child(gaze)
	gaze.setup(home, place)
	gaze.set_active(false)


## Рисует пейзаж несколько кадров под картой: видеокарта готовит всё заранее, и на подмене нет рывка.
func warm() -> void:
	if phase == Phase.GAZE:
		return
	gaze.show_at(0.0, 0.0, get_viewport().get_visible_rect().size)
	gaze.set_active(true)
	get_viewport().disable_3d = false
	for i: int in 3:
		await get_tree().process_frame
	if phase != Phase.GAZE:
		gaze.set_active(false)
		get_viewport().disable_3d = true


func is_on() -> bool:
	return phase != Phase.NONE


func start(spot: Vector2, drift: Vector2 = Vector2.ZERO) -> void:
	_spot = spot
	_cam = _map.cam
	_zoom = _map.zoom
	_drift = drift
	_theme_done = false
	_haste = 1.0
	_go(Phase.DIVE)


func _go(to: Phase) -> void:
	phase = to
	time = 0.0


func advance(dt: float) -> void:
	time += dt * _haste
	match phase:
		Phase.DIVE:
			if time >= float(info["dive_seconds"]):
				_go(Phase.GAZE)
				_map.set_active(false)
				get_viewport().disable_3d = false
				gaze.set_active(true)
				opened.emit()
		Phase.GAZE:
			if not _theme_done and time >= float(info["theme_at"]):
				_theme_done = true
				theme_due.emit()
			if time >= gaze.seconds:
				_hide_gaze()
				_go(Phase.RISE)
				closed.emit()
		Phase.RISE:
			if time >= float(info["rise_seconds"]):
				_go(Phase.NONE)
				finished.emit()


func present(clock: float, screen: Vector2) -> void:
	match phase:
		Phase.DIVE: _fly(time, float(info["dive_seconds"]), _drift, screen)
		Phase.GAZE: gaze.show_at(time, clock, screen)
		Phase.RISE: _fly(float(info["rise_seconds"]) - time, float(info["rise_seconds"]), Vector2.ZERO, screen)


## Камера карты: t секунд от спокойного вида, на total она совпадает с первым кадром пейзажа и по месту, и по скорости.
func _fly(t: float, total: float, drift: Vector2, screen: Vector2) -> void:
	t = clampf(t, 0.0, total)
	var u: float = t / total
	var close: float = screen.y / VistaGaze.map_view(info, screen)
	_map.zoom = _zoom * exp(log(close / _zoom) * u * u * (3.0 - 2.0 * u) + VistaGaze.SWAP_SPEED * total * u * u * (u - 1.0))
	# сдвиг считаем в экранных единицах, чтобы отряд не ушёл из кадра
	var w: float = clampf((1.0 / _zoom - 1.0 / _map.zoom) / (1.0 / _zoom - 1.0 / close), 0.0, 1.0) if absf(close - _zoom) > 0.01 else u
	_map.cam = (_cam + drift * (t - t * t / (2.0 * total))).lerp(_spot + Vector2(0, float(info["camera"][0]["pos"][2]) * VistaGaze.UNIT), w * (2.0 - w))


## Насколько отряд уже перешёл с дороги на уступ, 0..1.
func stand() -> float:
	match phase:
		Phase.DIVE: return smoothstep(0.0, 1.3, time)
		Phase.RISE: return 1.0 - smoothstep(1.0, 2.2, time)
	return 1.0 if phase == Phase.GAZE else 0.0


## Место героя на карте: from — где он шёл, spot — его место на уступе.
func hero_at(from: Vector2, spot: Array) -> Vector2:
	return from.lerp(_spot + Region.v2(spot) * VistaGaze.UNIT, stand())


## Касание сразу ведёт к возвращению.
func skip() -> void:
	if phase == Phase.GAZE:
		time = maxf(time, float(info["camera"][-3]["t"]))
		_theme_done = true
		_haste = 1.9


## Уйти немедленно.
func stop() -> void:
	if phase == Phase.GAZE:
		_hide_gaze()
	_go(Phase.NONE)


func _hide_gaze() -> void:
	gaze.set_active(false)
	get_viewport().disable_3d = true
	_map.set_active(true)
