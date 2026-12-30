class_name MapCamera
extends RefCounted
## Камера карты: плавно идёт за целью, слушает колесо, перетаскивание и щипок.

signal tapped(at: Vector2)       # касание без перетаскивания, точка на карте

const NEAREST: float = 2.6
const FARTHEST: float = 0.55

var user_zoom: float = 1.0
var free: bool = false           # игрок утащил карту, за отрядом не следим

var _free_at: Vector2
var _touch: Dictionary = {}
var _moved: float = 0.0


## Масштаб, при котором отряд одинаково заметен на телефоне и на большом экране.
static func base_zoom(screen: Vector2, density: float) -> float:
	return clampf(sqrt(screen.x * screen.y) / density / 1000.0, 0.52, 1.25) * density


func follow(map: MapView, to: Vector2, z: float, dt: float, snap: bool = false) -> void:
	if free:
		to = _free_at
	var a: float = 1.0 if snap else 1.0 - exp(-dt * (14.0 if not _touch.is_empty() else 1.7))
	map.cam += (to - map.cam) * a
	map.zoom = exp(lerpf(log(map.zoom), log(z), a))


func input(e: InputEvent, map: MapView, screen: Vector2) -> void:
	if e is InputEventMouseButton:
		var b: InputEventMouseButton = e
		if b.button_index == MOUSE_BUTTON_WHEEL_UP and b.pressed:
			_scale(1.10)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN and b.pressed:
			_scale(1.0 / 1.10)
		elif b.button_index == MOUSE_BUTTON_LEFT and _touch.size() < 2:
			if b.pressed:
				_touch[-1] = b.position
				_moved = 0.0
			else:
				_release(-1, b.position, map, screen)
	elif e is InputEventMouseMotion and _touch.has(-1) and _touch.size() == 1:
		_drag((e as InputEventMouseMotion).relative, map)
	elif e is InputEventScreenTouch:
		var q: InputEventScreenTouch = e
		_touch.erase(-1)
		if q.pressed:
			_touch[q.index] = q.position
			_moved = 0.0 if _touch.size() == 1 else INF
		else:
			_release(q.index, q.position, map, screen)
	elif e is InputEventScreenDrag:
		var g: InputEventScreenDrag = e
		_touch.erase(-1)
		if _touch.size() == 2 and _touch.has(g.index):
			var ks: Array = _touch.keys()
			var was: float = (_touch[ks[0]] as Vector2).distance_to(_touch[ks[1]])
			_touch[g.index] = g.position
			var now: float = (_touch[ks[0]] as Vector2).distance_to(_touch[ks[1]])
			_scale(now / maxf(was, 1.0))
		else:
			_touch[g.index] = g.position
			_drag(g.relative, map)


func _release(index: int, at: Vector2, map: MapView, screen: Vector2) -> void:
	if _touch.erase(index) and _touch.is_empty() and _moved < screen.length() * 0.008:
		tapped.emit(map.cam + (at - screen * 0.5) / map.zoom)


func _scale(k: float) -> void:
	user_zoom = clampf(user_zoom * k, FARTHEST, NEAREST)


func _drag(by: Vector2, map: MapView) -> void:
	if by.is_zero_approx():
		return
	_moved += by.length()
	if not free:
		free = true
		_free_at = map.cam
	_free_at = (_free_at - by / map.zoom).clamp(Vector2.ZERO, map.region.size)
