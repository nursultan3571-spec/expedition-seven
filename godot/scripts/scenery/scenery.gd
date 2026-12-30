class_name Scenery
extends Node2D
## Картина сцены: небо, даль, земля, предметы и фигурки. Горизонт на y = 0, середина на x = 0, человек ростом около 126.
## Что где стоит, решают data/scenery/grounds.json и props.json. О встречах, бое и лагере этот файл не знает.

const FULL: float = 235.0        # глубина, на которой человек в полный рост; к горизонту всё мельчает
const FAR_PX: float = 0.8        # единиц картины в точке рисунка: земля и дали
const THING_PX: float = 1.0 / 1.5
const MAN: float = 2.1           # единиц картины в единице фигурки
const LAND_TOP: float = 21.0     # запас рисунка земли над горизонтом
const HEROES_AT: Array[Vector2] = [Vector2(-330, 244), Vector2(-412, 262), Vector2(-468, 236)]
const FOES_AT: Array[Vector2] = [Vector2(120, 240), Vector2(215, 262), Vector2(300, 236), Vector2(385, 258), Vector2(160, 214), Vector2(260, 210)]

static var _data: Dictionary = {}

var light: Daylight = Daylight.new()
var fire_power: float = 0.0      # 1 — костёр горит, 0 — погас
var fire_at: Vector2 = Vector2.ZERO
var foes_at: Array[Vector2] = FOES_AT

var _ground: Dictionary
var _sky: Sprite2D
var _clouds: Array[Sprite2D] = []
var _bands: Array[Dictionary] = []       # sprites, w — ширина куска, x, once
var _mist: Array[Sprite2D] = []
var _shadows: Node2D = Node2D.new()
var _stage: Node2D = Node2D.new()
var _air: Node2D = Node2D.new()
var _pieces: Array[Dictionary] = []      # sprite, shadow, k, flip, frame
var _smokes: Array[Dictionary] = []      # at, size, puffs
var _flame: Sprite2D
var _mat: ShaderMaterial = _material("scene_piece")
var _shadow_mat: ShaderMaterial = _material("scene_shadow")
var _view: Rect2


static func data(file: String, key: String) -> Dictionary:
	if not _data.has(file):
		_data[file] = Region.read_json("res://data/scenery/%s.json" % file)[key]
	return _data[file]


## Нарисованы ли все предметы сцены. Без них картину не показываем.
static func can_paint(props: Array) -> bool:
	return props.all(func(p: String) -> bool: return data("props", "props").has(p))


static func _material(shader: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	return m


static func _white() -> Texture2D:
	var i: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	i.fill(Color.WHITE)
	return ImageTexture.create_from_image(i)


static func _art(file: String) -> Texture2D:
	return load(("res://art/scenery/%s.webp" % file).simplify_path())


## behind — картина за спинами бойцов: предметы отодвинуты вглубь, людей и переднего плана нет.
func _init(ground: String, props: Array = [], behind: bool = false) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ground = ground_of(ground)
	_sky = _quad("scene_sky")
	for i: int in 4:
		var c: Sprite2D = _sprite(self, _art("cloud%d" % (i % 2)))
		c.self_modulate = Color(0.0, 0, 0, 0.8 - i * 0.12)
		_clouds.append(c)
	for f: Dictionary in _ground["far"]:
		_band(f["tex"], float(f.get("x", 0.0)), float(f.get("sink", 0.0)), float(f["size"]), Color(float(f["haze"]), 0, 0, 1), f.has("once"))
	_add_mist(-92.0, 130.0, 0.62)
	var land: Texture2D = _art(_ground["land"])
	_band(_ground["land"], 0.0, land.get_height() * FAR_PX - LAND_TOP, 1.0, Color(0, 1, 0, 1), false)
	_band(_ground["land"], 0.0, land.get_height() * FAR_PX * 2.0 - LAND_TOP - 2.0, 1.0, Color(0, 1, 0, 1), false, true)
	add_child(_shadows)
	_stage.y_sort_enabled = true
	add_child(_stage)
	add_child(_air)
	for t: Array in _ground["things"]:
		thing(t[0], Vector2(t[1], t[2]), float(t[3]) if t.size() > 3 else 1.0)
	for t: Array in _ground["near"] if not behind else []:
		thing(t[0], Vector2(t[1], t[2])).self_modulate.b = 0.4
	for p: String in props:
		_put(data("props", "props").get(p, []), Vector2(1.15, 0.55) if behind else Vector2.ONE, behind)


static func ground_of(id: String) -> Dictionary:
	var g: Dictionary = (data("grounds", "grounds")[id] as Dictionary).duplicate()
	if g.has("same"):
		g.merge(data("grounds", "grounds")[g["same"]])
	return g


func _put(items: Array, shift: Vector2, no_people: bool) -> void:
	for q: Dictionary in items:
		var size: float = float(q.get("size", 1.0))
		if q.has("tex"):
			thing(q["tex"], Region.v2(q["at"]) * shift, size, q.get("flip", false))
		elif q.has("folk"):
			if no_people and q.has("act"):
				continue
			folk(q["folk"], Region.v2(q["at"]) * shift, q.get("flip", false), str(q.get("act", "")))
		elif q.has("smoke"):
			_add_smoke(Region.v2(q["smoke"]) * shift, size)
		elif q.has("fire"):
			_add_fire(Region.v2(q["fire"]))
		elif q.has("foes"):
			foes_at.assign((q["foes"] as Array).map(Region.v2))


# ---- из чего сложена ----

func _sprite(parent: Node, tex: Texture2D) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.material = _mat
	parent.add_child(s)
	return s


func _quad(shader: String) -> Sprite2D:
	var s: Sprite2D = _sprite(self, _white())
	s.material = _material(shader)
	return s


## Полоса во всю ширину: кусок, а по бокам его отражения. bottom — низ рисунка.
func _band(tex_name: String, x: float, bottom: float, size: float, params: Color, once: bool, upside: bool = false) -> void:
	var tex: Texture2D = _art(tex_name)
	var k: float = size * FAR_PX
	var parts: Array[Sprite2D] = []
	for i: int in 1 if once else 3:
		var s: Sprite2D = _sprite(self, tex)
		s.scale = Vector2(k, k)
		s.flip_h = i > 0
		s.flip_v = upside
		s.self_modulate = params
		s.position = Vector2(x + tex.get_width() * k * (-0.5 + [0.0, -1.0, 1.0][i]), bottom - tex.get_height() * k)
		parts.append(s)
	_bands.append({"parts": parts, "w": tex.get_width() * k})


func _add_mist(y: float, h: float, power: float) -> void:
	var m: Sprite2D = _quad("scene_mist")
	m.self_modulate.a = power
	m.set_meta("y", y)
	m.set_meta("h", h)
	_mist.append(m)


## Предмет на земле. size — относительно его настоящего роста, перспектива считается сама.
func thing(file: String, at: Vector2, size: float = 1.0, flip: bool = false) -> Sprite2D:
	return _piece(_art(file), Vector2i.ONE, 0.975, THING_PX * size * at.y / FULL, at, flip, Callable())


## Фигурка с листа. frame(t) — номер кадра.
func figure(sheet: Texture2D, grid: Vector2i, foot: float, k: float, at: Vector2, flip: bool, frame: Callable) -> Sprite2D:
	return _piece(sheet, grid, foot, k * lerpf(0.55, 1.0, minf(at.y / FULL, 1.4)), at, flip, frame)


func hero(h: Hero, at: Vector2, left: bool = false, frame: Callable = Callable()) -> Sprite2D:
	var f: Callable = frame if frame.is_valid() else func(t: float) -> int: return LookSheet.idle(t + h.id % 5)
	return figure(load(LookSheet.hero_path(h)), LookSheet.HERO_GRID, LookSheet.HERO_FOOT, MAN / LookSheet.HERO_UNIT, at, left, f)


func foe(art: String, at: Vector2, shift: float = 0.0) -> Sprite2D:
	return figure(load(LookSheet.foe_path(art)), LookSheet.FOE_GRID, LookSheet.FOE_FOOT, MAN / LookSheet.FOE_UNIT, at, false, func(t: float) -> int: return LookSheet.foe_idle(t + shift, art))


## act: swing — отмахивается.
func folk(who: String, at: Vector2, flip: bool = false, act: String = "") -> Sprite2D:
	return figure(load("res://art/folk/%s.webp" % who), LookSheet.FOE_GRID, LookSheet.FOE_FOOT, MAN / LookSheet.FOE_UNIT, at, flip, func(t: float) -> int:
		var q: float = fposmod(t, 2.6)
		return 8 + LookSheet.swing(1.0 - q / 0.5) if act == "swing" and q < 0.5 else LookSheet.foe_idle(t, who))


func party(heroes: Array[Hero]) -> void:
	for i: int in mini(heroes.size(), HEROES_AT.size()):
		hero(heroes[i], HEROES_AT[i])


func group(arts: Array) -> void:
	for i: int in arts.size():
		foe(arts[i], foes_at[i % foes_at.size()], i * 1.3)


func _piece(tex: Texture2D, grid: Vector2i, foot: float, k: float, at: Vector2, flip: bool, frame: Callable) -> Sprite2D:
	var pair: Array[Sprite2D] = [_sprite(_stage, tex), _sprite(_shadows, tex)]
	for s: Sprite2D in pair:
		s.hframes = grid.x
		s.vframes = grid.y
		s.flip_h = flip
		var cell: Vector2 = tex.get_size() / Vector2(grid)
		s.offset = Vector2(-cell.x * 0.5, -cell.y * foot)
		s.position = at
	pair[0].scale = Vector2(k, k)
	pair[0].self_modulate = Color(0.42 * pow(clampf(1.0 - at.y / FULL, 0.0, 1.0), 1.6), 0, 0, 1)
	pair[1].material = _shadow_mat
	_pieces.append({"sprite": pair[0], "shadow": pair[1], "k": k, "frame": frame})
	return pair[0]


func _add_smoke(at: Vector2, size: float) -> void:
	var puffs: Array[Sprite2D] = []
	for i: int in 7:
		var s: Sprite2D = _sprite(_air, _art("puff"))
		s.offset = -s.texture.get_size() * 0.5
		puffs.append(s)
	_smokes.append({"at": at, "size": size, "puffs": puffs})


func _add_fire(at: Vector2) -> void:
	thing("hearth", at)
	fire_at = at + Vector2(0, -16)
	fire_power = 1.0
	_flame = _sprite(_stage, _white())
	_flame.material = _material("scene_flame")
	_flame.offset = Vector2(-2, -4)
	_flame.position = at + Vector2(0, 0.5)
	_flame.scale = Vector2(150, 158) / 4.0
	_add_smoke(at + Vector2(0, -150), 0.55)
	var sparks: Sparks = Sparks.new()
	sparks.position = at + Vector2(0, -60)
	sparks.scenery = self
	_air.add_child(sparks)


# ---- кадр ----

## Ставит картину на экран размером screen: горизонт на высоте horizon, k точек в единице, середина картины на x = mid.
func place(screen: Vector2, horizon: float, k: float, mid: float) -> void:
	scale = Vector2(k, k)
	position = Vector2(mid, horizon)
	_view = Rect2(-position / k, screen / k)


## Вписывает прямоугольник картины focus в прямоугольник экрана area.
func fit(screen: Vector2, focus: Rect2, area: Rect2) -> void:
	var k: float = minf(area.size.x / focus.size.x, area.size.y / focus.size.y)
	var at: Vector2 = area.get_center() - focus.get_center() * k
	place(screen, at.y, k, at.x)


func animate(t: float, hour: float) -> void:
	light.set_hour(hour)
	var flicker: float = 1.0 + 0.05 * sin(t * 9.0) + 0.03 * sin(t * 23.0)
	_mat.set_shader_parameter("place", Vector3(position.x, position.y, scale.x))
	_mat.set_shader_parameter("fire", Vector3(fire_at.x, fire_at.y - 30.0, 430.0 * flicker))
	_mat.set_shader_parameter("fire_on", fire_power)
	_sky.position = _view.position
	_sky.scale = Vector2(_view.size.x, maxf(1.0, 40.0 - _view.position.y)) / 4.0
	(_sky.material as ShaderMaterial).set_shader_parameter("sun", _sun(hour))
	(_sky.material as ShaderMaterial).set_shader_parameter("aspect", _sky.scale.x / _sky.scale.y)
	for i: int in _clouds.size():
		var k: float = 0.36 + (i * 7 % 4) * 0.09
		_clouds[i].scale = Vector2(k, k)
		_clouds[i].self_modulate.r = 0.30 + 0.12 * i
		_clouds[i].position = Vector2(_view.position.x - 300.0 + fposmod(i * 397.0 + t * (4.0 + i), _view.size.x + 460.0), -300.0 + i * 47.0)
	for m: Sprite2D in _mist:
		m.position = Vector2(_view.position.x, m.get_meta("y"))
		m.scale = Vector2(_view.size.x, m.get_meta("h")) / 4.0
	for b: Dictionary in _bands:
		for s: Sprite2D in b["parts"]:
			s.visible = s.position.x < _view.end.x and s.position.x + float(b["w"]) > _view.position.x
	if _flame != null:
		_flame.visible = fire_power > 0.02
		(_flame.material as ShaderMaterial).set_shader_parameter("power", fire_power)
	for p: Dictionary in _pieces:
		_animate_piece(p, t)
	for s: Dictionary in _smokes:
		_animate_smoke(s, t)


## Куда ложится верх тени от предмета высотой 1.
static func shadow_way(by: Daylight) -> Vector2:
	return Vector2(by.shadow.x * 0.62, by.shadow.y * 0.55)


func _animate_piece(p: Dictionary, t: float) -> void:
	var s: Sprite2D = p["sprite"]
	var sh: Sprite2D = p["shadow"]
	if (p["frame"] as Callable).is_valid():
		s.frame = (p["frame"] as Callable).call(t)
		sh.frame = s.frame
	sh.visible = s.visible
	# днём тень ложится по солнцу, у огня — прочь от него
	var by_sun: Vector2 = shadow_way(light)
	var from_fire: Vector2 = s.position - fire_at
	var near: float = fire_power * light.night * exp(-from_fire.length_squared() / 160000.0)
	var by_fire: Vector2 = from_fire.normalized() * Vector2(0.95, 0.60) if from_fire.length() > 24.0 else Vector2.ZERO
	var way: Vector2 = by_sun.lerp(by_fire, smoothstep(0.0, 0.35, near))
	sh.transform = Transform2D(Vector2(p["k"], 0), -way * float(p["k"]), s.position)
	sh.self_modulate = Color(1, 1, 1, lerpf(0.40 * (1.0 - light.night * 0.72), 0.50, near) * s.self_modulate.a)


## Солнце идёт слева направо и ночью уходит под землю. Высота неба — от верха кадра до горизонта.
func _sun(hour: float) -> Vector2:
	var u: float = clampf((hour - 5.0) / 15.5, 0.0, 1.0)
	return Vector2(lerpf(0.14, 0.46, u), 0.95 - 0.62 * sin(u * PI) + light.night * 0.8)


func _animate_smoke(s: Dictionary, t: float) -> void:
	var puffs: Array[Sprite2D] = s["puffs"]
	var size: float = s["size"]
	for i: int in puffs.size():
		var q: float = fposmod(t * 0.075 + float(i) / puffs.size(), 1.0)
		var turn: float = sin(i * 2.4)
		puffs[i].position = (s["at"] as Vector2) + Vector2(q * 90.0 + turn * 16.0 * q + sin(t * 0.5 + i) * 5.0, -q * 230.0) * size
		puffs[i].scale = Vector2.ONE * (0.18 + q * 0.62) * size
		puffs[i].rotation = turn * 0.4 + q * 0.5
		puffs[i].self_modulate = Color(0.10 + q * 0.35, 0, 0, 0.62 * smoothstep(0.0, 0.12, q) * pow(1.0 - q, 1.2))


## Искры над костром.
class Sparks extends Node2D:
	var scenery: Scenery

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var t: float = Time.get_ticks_msec() * 0.001
		for i: int in 9:
			var q: float = fposmod(t * (0.20 + i % 3 * 0.05) + i * 0.37, 1.0)
			var at: Vector2 = Vector2(sin(i * 5.0 + t * 1.6 + q * 4.0) * (8.0 + q * 26.0), -q * 170.0)
			draw_circle(at, 2.3 * (1.0 - q * 0.6), Color(1.0, 0.70 - q * 0.25, 0.30, (1.0 - q) * scenery.fire_power))
