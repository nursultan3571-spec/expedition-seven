class_name VistaSide
extends CanvasLayer
## Пейзаж сбоку: слои едут с разной скоростью, отряд идёт по уступу. Высота сцены всегда 900.

const H: float = 900.0

var info: Dictionary
var region: Region
var t: float = 0.0
var seconds: float = 21.0
var _root: Node2D
var _moving: Array[Dictionary] = []
var _birds: Array[Sprite2D] = []
var _heroes: Array[Sprite2D] = []
var _sky: Sprite2D
var _sky_mat: ShaderMaterial
var _ledge: Array = []


func _mat(shader: String, params: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func setup(r: Region, v: Dictionary, fog: WarFog) -> void:
	region = r
	info = v
	layer = 1
	seconds = float(v["seconds"])
	_ledge = v["ledge_top"]
	_root = Node2D.new()
	add_child(_root)
	var white: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var wt: ImageTexture = ImageTexture.create_from_image(white)
	_sky = Sprite2D.new()
	_sky.texture = wt
	_sky.centered = false
	_sky_mat = _mat("side_sky")
	_sky.material = _sky_mat
	_root.add_child(_sky)
	var token: ShaderMaterial = _mat("map_token", {"war_fog": fog.texture})
	for l: Dictionary in v["layers"]:
		match l["kind"]:
			"layer":
				var s: Sprite2D = _pic("vista", l["tex"], float(l["scale"]), l["flip"])
				s.material = _mat("side_layer", {"haze": l["haze"], "dark": l["dark"], "phase": l["phase"]})
				_moving.append({"n": s, "x": float(l["x"]), "y": float(l["base"]) - s.texture.get_height() * s.scale.y, "f": float(l["speed"]), "drift": 0.0, "wrap": 0.0})
			"cloud":
				var s: Sprite2D = _pic("map", l["tex"], float(l["scale"]) * 620.0 / 560.0, false)
				s.material = token
				s.modulate.a = float(l["alpha"])
				_moving.append({"n": s, "x": float(l["x"]), "y": float(l["y"]), "f": float(l["speed"]), "drift": 6.0 * float(l["scale"]), "wrap": 1.0})
			"mist":
				var s: Sprite2D = Sprite2D.new()
				s.texture = wt
				s.centered = false
				s.material = _mat("map_mist", {"war_fog": fog.texture})
				s.self_modulate = Color(float(l["phase"]) / 16.0, 1, 1, l["alpha"])
				s.set_meta("mist", l)
				_root.add_child(s)
				_moving.append({"n": s, "mist": l})
			"trees":
				for q: Array in l["items"]:
					var s: Sprite2D = _pic("vista", q[0], float(q[2]), false)
					s.material = _mat("side_layer")
					_moving.append({"n": s, "x": float(q[1]) - s.texture.get_width() * s.scale.x * 0.5, "y": float(l["y"]) + ledge_top(float(q[1])) + 10.0 - s.texture.get_height() * s.scale.y, "f": 1.0, "drift": 0.0, "wrap": 0.0})
			"birds":
				for i: int in 9:
					var s: Sprite2D = Sprite2D.new()
					s.texture = load("res://art/heroes/birds.webp")
					s.hframes = 3
					s.scale = Vector2.ONE * 22.0 / 128.0
					s.material = token
					_root.add_child(s)
					_birds.append(s)
			"party":
				for n: String in r.data["party"]:
					var s: Sprite2D = Sprite2D.new()
					s.texture = load("res://art/heroes/%s.webp" % n)
					s.hframes = 12
					s.vframes = 4
					s.centered = false
					s.offset = Vector2(-MapView.HERO_CELL * 0.5, -MapView.HERO_CELL * 0.96)
					s.material = token
					s.set_meta("y", float(l["y"]))
					_root.add_child(s)
					_heroes.append(s)


func _pic(folder: String, tex_name: String, k: float, flip: bool) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = region.tex(folder, tex_name)
	s.centered = false
	s.flip_h = flip
	s.scale = Vector2(k, k)
	_root.add_child(s)
	return s


## Высота уступа под точкой: второй кусок — зеркало первого.
func ledge_top(x: float) -> float:
	var q: float = x - float(info["ledge_x"])
	if q > 2599.0:
		q = 5198.0 - q
	q = clampf(q / 10.0, 0.0, _ledge.size() - 1.001)
	return lerpf(float(_ledge[int(q)]), float(_ledge[int(q) + 1]), q - int(q))


func show_at(time: float, clock: float, screen: Vector2, light: Daylight, hero_size: float) -> void:
	t = time
	var w: float = H * screen.x / screen.y
	_root.scale = Vector2.ONE * screen.y / H
	var travel: float = clampf(t / seconds, 0.0, 1.0) * float(info["travel"])
	var mid: float = w * 0.5 - 800.0
	_sky.scale = Vector2(w, H) / 4.0
	_sky_mat.set_shader_parameter("aspect", w / H)
	_sky_mat.set_shader_parameter("sun", light.sun)
	for m: Dictionary in _moving:
		var s: Sprite2D = m["n"]
		if m.has("mist"):
			s.position = Vector2(-200, float(m["mist"]["y"]) - float(m["mist"]["h"]) * 0.5)
			s.scale = Vector2(w + 400.0, float(m["mist"]["h"])) / 4.0
			continue
		var x: float = mid + float(m["x"]) - travel * float(m["f"]) + clock * float(m["drift"])
		if float(m["wrap"]) > 0.0:
			x = fposmod(x, w + 1400.0) - 700.0
		s.position = Vector2(x, m["y"])
		s.visible = x < w + 10.0 and x + s.texture.get_width() * s.scale.x > -10.0
	for i: int in _birds.size():
		var rank: float = ceilf(i / 2.0)
		_birds[i].position = Vector2(w * 0.15 + t * 38.0 - rank * 25.0 + sin(t + i) * 3.0, 330.0 - t * 5.0 + (1.0 if i % 2 else -1.0) * rank * 9.0)
		_birds[i].frame = [0, 1, 2, 1][int(t * 7.0 + i * 1.3) % 4]
	var px: float = 800.0 - minf(150.0, w * 0.1) + travel
	for i: int in _heroes.size():
		var x: float = px + (1 - i) * 42.0 * hero_size
		_heroes[i].position = Vector2(mid + x - travel, float(_heroes[i].get_meta("y")) + ledge_top(x) + 15.0)
		_heroes[i].scale = Vector2.ONE * 54.0 * hero_size / MapView.HERO_CELL
		_heroes[i].frame = int(fposmod(clock * 7.0 / TAU + i * 0.31, 1.0) * 12.0) % 12
