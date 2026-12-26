class_name RoadSigns
extends Node2D
## Знаки на развилке: имена дорог у их начала и золотой след вдоль выбранной.

const SHOW: float = 900.0        # какой кусок дороги отмечаем
const SIGN_AT: float = 330.0
const REACH: float = 70.0        # насколько близко к дороге нужно коснуться

var _region: Region
var _roads: Array = []
var _labels: Dictionary[String, Label] = {}
var _home: Dictionary[String, Vector2] = {}
var _line: Line2D
var _chosen: String = ""
var _t: float = 0.0


func setup(region: Region) -> void:
	_region = region
	z_index = 2
	_line = Line2D.new()
	_line.width = 11.0
	_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.7, 1.0])
	g.colors = PackedColorArray([Color(UiLook.GOLD, 0.0), Color(0.93, 0.62, 0.20), Color(0.93, 0.62, 0.20), Color(UiLook.GOLD, 0.0)])
	_line.gradient = g
	add_child(_line)
	visible = false


func show_fork(place: Vector2, roads: Array, names: Dictionary) -> void:
	clear()
	_roads = roads
	visible = true
	for id: String in roads:
		var path: RoadPath = _region.roads[id]
		var at: Vector2 = path.pos_at(minf(SIGN_AT, path.length * 0.4))
		var l: Label = Label.new()
		l.text = names[id]
		l.add_theme_font_override("font", load(UiLook.TITLE_FONT))
		l.add_theme_font_size_override("font_size", 64)
		l.add_theme_color_override("font_color", UiLook.INK)
		l.add_theme_color_override("font_outline_color", Color(UiLook.PAPER, 0.92))
		l.add_theme_constant_override("outline_size", 18)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.scale = Vector2(0.5, 0.5)
		add_child(l)
		l.size = l.get_minimum_size()
		var side: float = signf(at.x - place.x) if absf(at.x - place.x) > 60.0 else 0.0
		l.position = at + Vector2((side - 1.0) * l.size.x * 0.25 + side * 26.0, -l.size.y * 0.25 - (0.0 if side != 0.0 else 34.0))
		_labels[id] = l
		_home[id] = l.position
	choose("")


func clear() -> void:
	for l: Label in _labels.values():
		l.queue_free()
	_labels.clear()
	_roads = []
	_chosen = ""
	visible = false


func choose(id: String) -> void:
	_chosen = id
	_line.clear_points()
	for k: String in _labels:
		_labels[k].modulate.a = 1.0 if id == "" or id == k else 0.55
	if id == "":
		return
	var path: RoadPath = _region.roads[id]
	var s: float = 20.0
	while s < minf(SHOW, path.length):
		_line.add_point(path.pos_at(s))
		s += 14.0


## На узком экране имя дороги не уходит за край кадра.
func keep_in(frame: Rect2) -> void:
	for id: String in _labels:
		var room: float = frame.size.x - _labels[id].size.x * 0.5 - 20.0
		_labels[id].position.x = clampf(_home[id].x, frame.position.x + 10.0, frame.position.x + 10.0 + maxf(0.0, room))
		_labels[id].position.y = maxf(_home[id].y, frame.position.y)


## Дорога под касанием или пустая строка.
func road_at(p: Vector2) -> String:
	var best: String = ""
	var near: float = REACH
	for id: String in _roads:
		var d: float = _region.roads[id].distance_to(p, SHOW)
		if Rect2(_labels[id].position, _labels[id].size * 0.5).grow(10.0).has_point(p):
			d = 0.0
		if d < near:
			near = d
			best = id
	return best


func animate(dt: float) -> void:
	_t += dt
	_line.modulate.a = 0.62 + 0.18 * sin(_t * 3.2)
