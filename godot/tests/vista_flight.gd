extends SceneTree
## Проверяет, что камера летит к особому месту без остановок и без рывка на подмене карты пейзажем:
## godot --headless --path . -s tests/vista_flight.gd
## Скорость складываем из трёх движений: приближение, наклон и сдвиг в долях кадра за секунду.

const STEP: float = 0.02

var _bad: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, text: String) -> void:
	print("  да  " if cond else "  НЕТ ", text)
	_bad += int(not cond)


func _run() -> void:
	var home: Region = Region.load_region("region_01_pass", "region_01")
	var fog: WarFog = WarFog.new()
	fog.setup(home, root)
	var map: MapView = MapView.new()
	root.add_child(map)
	map.setup(home, fog)
	var show: VistaShow = VistaShow.new()
	root.add_child(show)
	show.setup(map, home, home.vistas.filter(func(v: Dictionary) -> bool: return v["type"] == "gaze")[0])
	var spot: Vector2 = home.pos_at(float(show.info["s"]))
	show.gaze.stand(spot, PlaceholderTexture2D.new(), Rect2(spot - Vector2(310, 260), Vector2(620, 440)), [], [], func(_p: Vector2) -> bool: return false)
	for screen: Vector2 in [Vector2(1280, 760), Vector2(390, 780), Vector2(1920, 1080)]:
		for zoom: float in [1.0, 1.8]:
			_fly(show, map, spot, screen, MapCamera.base_zoom(screen, 1.0) * zoom)
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


## Кадр камеры: логарифм видимой высоты, наклон, место на земле в долях кадра.
func _frame(show: VistaShow, map: MapView, screen: Vector2) -> Array:
	if show.phase == VistaShow.Phase.GAZE:
		var c: Camera3D = show.gaze._cam
		var view: float = 2.0 * maxf(c.position.y, 0.3) * tan(deg_to_rad(c.fov * 0.5))
		return [log(view), -c.rotation.x, Vector2(c.position.x, c.position.z), view]
	var h: float = screen.y / map.zoom / VistaGaze.UNIT
	return [log(h), PI * 0.5, (map.cam - show._spot) / VistaGaze.UNIT, h]


func _fly(show: VistaShow, map: MapView, spot: Vector2, screen: Vector2, zoom: float) -> void:
	map.zoom = zoom
	map.cam = spot + Vector2(40, -70)
	show.start(spot, Vector2(20, -18))
	var speeds: Array[Vector2] = []      # секунда, скорость
	var fall: Array[float] = []          # скорость приближения у подмены: до и после
	var was: Array = []
	var clock: float = 0.0
	var dive: float = float(show.info["dive_seconds"])
	while show.phase != VistaShow.Phase.GAZE or show.time < 10.6:
		show.present(clock, screen)
		var now: Array = _frame(show, map, screen)
		if not was.is_empty():
			var v: float = (absf(now[0] - was[0]) + absf(now[1] - was[1]) + (now[2] as Vector2).distance_to(was[2]) / float(now[3])) / STEP
			speeds.append(Vector2(clock, v))
			if absf(clock - dive) < STEP * 3.5:
				fall.append((now[0] - was[0]) / STEP)
		was = now
		clock += STEP
		show.advance(STEP)
	var slow: Vector2 = Vector2(0, INF)
	var jerk: float = 0.0
	for i: int in range(1, speeds.size()):
		if speeds[i].x > 0.4 and speeds[i].y < slow.y:
			slow = speeds[i]
		jerk = maxf(jerk, absf(speeds[i].y - speeds[i - 1].y))
	print("Экран %dx%d, масштаб %.2f: медленнее всего на %.1f с — %.2f, скачок скорости за кадр не больше %.2f, падение у подмены от %.2f до %.2f" % [screen.x, screen.y, zoom, slow.x, slow.y, jerk, fall.min(), fall.max()])
	_ok(slow.y > 0.08, "камера не останавливается до самой вершины")
	_ok(jerk < 0.08, "скорость меняется плавно, подмена не видна")
	_ok(fall.max() < -0.25, "сквозь подмену камера пролетает на ходу")
	show.stop()
