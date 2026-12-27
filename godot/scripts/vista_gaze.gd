class_name VistaGaze
extends Node3D
## Раскрытие пейзажа: камера падает к отряду, видна только земля, затем взгляд поднимается.
## Всё нарисовано: листы стоят в глубину, объём создаёт перспектива. 1 единица = 100 px карты.
## Порядок рисования задан порядком слоёв в данных (render_priority), глубина не нужна.

const UNIT: float = 100.0
const SWAP_SPEED: float = 0.45   # с такой скоростью (доля высоты в секунду) камера пролетает подмену карты пейзажем
const PARTY_GRID: int = 6        # кадров в листе героя со спины

var info: Dictionary
var region: Region               # чьи рисунки
var seconds: float = 20.0
var origin: Vector2              # точка карты, где стоит отряд
var _cam: Camera3D
var _order: int = -120
var _mats: Array[ShaderMaterial] = []        # всем нужна граница краски
var _follow: Array[ShaderMaterial] = []      # поворачиваются за взглядом
var _fading: Array[ShaderMaterial] = []      # передний план, которого нет на карте
var _drift: Array[Dictionary] = []
var _heroes: Array[ShaderMaterial] = []
var _hero_shadows: Array[ShaderMaterial] = []
var _birds: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _sky: ShaderMaterial
var _ledge: ShaderMaterial
var _back_edge: float = 1.0      # где кончается земля за спиной отряда
var _vale: Dictionary
var _foot: Dictionary = {}       # сколько чего было до уступа и отряда: их ставим заново на каждом месте


## Все рисунки места: их можно загрузить заранее по одному.
static func pictures(r: Region, v: Dictionary) -> PackedStringArray:
	var list: PackedStringArray = []
	for l: Dictionary in v["layers"]:
		var id: String = {"vale": v["vale"]["tex"], "trees": "atlas", "props": "atlas_near"}.get(l["kind"], l.get("tex", ""))
		if id == "":
			continue
		var plain: bool = l.has("drift") or l["kind"] == "props"      # облака и передний план без наброска
		for p: String in [r.tex_path("map" if l.has("drift") or l["kind"] == "trees" else "vista", id)] + ([] if plain else [r.tex_path("sketch", id)]):
			if not list.has(p):
				list.append(p)
	return list


func setup(r: Region, v: Dictionary) -> void:
	region = r
	info = v
	_vale = v["vale"]
	seconds = float((v["camera"] as Array)[-1]["t"])
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 0.02
	_cam.far = 400.0
	add_child(_cam)
	_sky = _mat("vista_sky", {"sun": Region.v2(v["sun"])})
	_add(_quad_plane(Vector3.ZERO, 1600.0, 560.0), _sky, Vector3(0, 170, -300))
	for l: Dictionary in v["layers"]:
		match l["kind"]:
			"card": _card(l)
			"vale": _vale_ground()
			"mist": _mist(l)
			"trees": _trees(l)
			"smoke": _smoke(l)
			"birds": _flock(l)


## Ставит отряд на уступ. at — точка карты, ground — кусок карты вокруг неё, rect — где он лежит,
## party — листы героев со спины, spots — где кто стоит, on_road — лежит ли точка карты на дороге.
func stand(at: Vector2, ground: Texture2D, rect: Rect2, party: Array[Texture2D], spots: Array, on_road: Callable) -> void:
	if _foot.is_empty():
		_foot = {"nodes": get_child_count(), "mats": _mats.size(), "order": _order}
	for n: Node in get_children().slice(_foot["nodes"]):
		n.free()
	_mats.resize(_foot["mats"])
	_order = _foot["order"]
	for list: Array in [_follow, _fading, _heroes, _hero_shadows]:
		list.clear()
	origin = at
	_near(ground, rect)
	for l: Dictionary in info["layers"]:
		if l["kind"] == "props":
			_foreground(l, party, spots, on_road)


func _mat(shader: String, params: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.render_priority = _order
	_order += 1
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	_mats.append(m)
	return m


func _add(mesh: Mesh, m: ShaderMaterial, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var i: MeshInstance3D = MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.position = at
	i.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


## Много листов одной сеткой: точка опоры, прямоугольник вокруг неё, кусок картинки, поворот за взглядом, ветер.
func _cards(items: Array[Dictionary]) -> ArrayMesh:
	var vert: PackedVector3Array = []
	var uv: PackedVector2Array = []
	var cust: PackedFloat32Array = []
	var idx: PackedInt32Array = []
	for it: Dictionary in items:
		var b: Vector3 = it["pos"]
		var r: Rect2 = it["rect"]          # x влево-вправо, y вверх от опоры
		var u: Rect2 = it["uv"]
		var n: int = vert.size()
		for c: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
			vert.append(b)
			uv.append(u.position + u.size * Vector2(1.0 - c.x if it.get("flip", false) else c.x, 1.0 - c.y))
			cust.append_array([r.position.x + r.size.x * c.x, r.position.y + r.size.y * c.y, it.get("follow", 0.0), it.get("sway", 0.0)])
		idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vert
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cust
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


func _quad_plane(at: Vector3, w: float, h: float) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([at + Vector3(-w, h, 0) * 0.5, at + Vector3(w, h, 0) * 0.5, at + Vector3(w, -h, 0) * 0.5, at + Vector3(-w, -h, 0) * 0.5])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Дно долины: опускается за уступом и поднимается к горам.
func ground_y(x: float, z: float) -> float:
	var p: Array = _vale["profile"]
	var y: float = float(p[-1][1])
	for i: int in p.size() - 1:
		if z <= float(p[i + 1][0]):
			y = lerpf(float(p[i][1]), float(p[i + 1][1]), smoothstep(float(p[i][0]), float(p[i + 1][0]), z))
			break
	return y + float(_vale["side_rise"]) * pow(absf(x) / 34.0, 2.0) + (sin(x * 0.31 + z * 0.17) + sin(x * 0.13 - z * 0.29)) * 0.16


func _vale_ground() -> void:
	var tx: Texture2D = region.tex("vista", _vale["tex"])
	var k: float = 1.0 / float(_vale["px_per_unit"])
	var w: float = tx.get_width() * k
	var h: float = tx.get_height() * k
	var vert: PackedVector3Array = []
	var uv: PackedVector2Array = []
	var idx: PackedInt32Array = []
	const N: int = 48
	for j: int in N + 1:
		for i: int in N + 1:
			var x: float = (float(i) / N) * w - float(_vale["x0"]) * k
			var z: float = float(_vale["z0"]) + (float(j) / N) * h
			vert.append(Vector3(x, ground_y(x, z), z))
			uv.append(Vector2(float(i) / N, float(j) / N))
	for j: int in N:                     # от дальних рядов к ближним: ближний склон закрывает дальний
		for i: int in N:
			var a: int = j * (N + 1) + i
			idx.append_array([a, a + 1, a + N + 2, a, a + N + 2, a + N + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vert
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_add(m, _mat("vista_vale", {"tex": tx, "sketch": region.tex("sketch", _vale["tex"])}))


func _card(l: Dictionary) -> void:
	var cloud: bool = l.has("drift")
	var tx: Texture2D = region.tex("map" if cloud else "vista", l["tex"])
	var w: float = float(l["width"])
	var h: float = w * tx.get_height() / tx.get_width()
	var z: float = float(l["z"])
	var y: float = ground_y(float(l["x"]), z) - 0.1 if l["y"] is String else float(l["y"])
	var p: Dictionary = {"tex": tx, "height": h, "haze": l.get("haze", 0.0), "haze_low": l.get("haze_low", 0.0), "shade": l.get("shade", 1.0), "fade": l.get("fade", 1.0), "glow": l.get("glow", 0.0), "airy": float(cloud), "painted": float(cloud)}
	if not cloud:
		p["sketch"] = region.tex("sketch", l["tex"])
	var m: ShaderMaterial = _mat("vista_card", p)
	_add(_cards([{"pos": Vector3(l["x"], y, z), "rect": Rect2(-w * 0.5, 0, w, h), "uv": Rect2(0, 0, 1, 1), "flip": l.get("flip", false)}]), m)
	if cloud:
		_drift.append({"m": m, "v": float(l["drift"])})


func _mist(l: Dictionary) -> void:
	_add(_quad_plane(Vector3.ZERO, l["w"], l["h"]), _mat("vista_mist", {"amount": l["amount"], "seed": float(l["x"]) * 0.37}), Vector3(l["x"], l["y"], l["z"]))


func _trees(l: Dictionary) -> void:
	var tx: Texture2D = region.tex("map", "atlas")
	var rects: Dictionary = region.art["atlas"]["rects"]
	var k: float = 1.0 / float(_vale["px_per_unit"])
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/regions/%s.json" % _vale["trees"]))
	var items: Array[Dictionary] = []
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	for t: Array in list:
		var x: float = (float(t[0]) - float(_vale["x0"])) * k
		var z: float = float(_vale["z0"]) + float(t[1]) * k
		if z < float(l["z_from"]) or z >= float(l["z_to"]):
			continue
		var r: Array = rects["t%d" % int(t[2])]
		var s: float = float(t[3]) * 0.0078
		items.append({"pos": Vector3(x, ground_y(x, z) - 0.03, z), "rect": Rect2(-float(r[2]) * s * 0.5, 0, float(r[2]) * s, float(r[3]) * s),
			"uv": Rect2(Vector2(r[0], r[1]) / tx.get_size(), Vector2(r[2], r[3]) / tx.get_size()), "sway": 0.6})
	_add(_cards(items), _mat("vista_card", {"tex": tx, "sketch": region.tex("sketch", "atlas"), "haze": 0.10 if float(l["z_to"]) < -28.0 else 0.03}))


func _smoke(l: Dictionary) -> void:
	for i: int in 9:
		var m: ShaderMaterial = _mat("vista_mist", {"amount": 0.0, "seed": i * 0.7})
		_puffs.append({"m": m, "n": _add(_quad_plane(Vector3.ZERO, 1.0, 1.0), m), "at": Vector3(l["x"], float(l["y"]) + ground_y(float(l["x"]), float(l["z"])), l["z"]), "k": i})


func _flock(l: Dictionary) -> void:
	var tx: Texture2D = load("res://art/heroes/birds.webp")
	for i: int in int(l["count"]):
		var s: float = 0.55 if float(l["z"]) > -30.0 else 0.8
		var m: ShaderMaterial = _mat("vista_card", {"tex": tx, "painted": 1.0})
		_birds.append({"m": m, "n": _add(_cards([{"pos": Vector3.ZERO, "rect": Rect2(-s, -s, s * 2, s * 2), "uv": Rect2(0, 0, 1.0 / 3.0, 1)}]), m), "l": l, "i": i})


func _near(ground: Texture2D, rect: Rect2) -> void:
	_back_edge = (rect.end.y - origin.y) / UNIT - 0.08
	var a: Vector2 = (rect.position - origin) / UNIT
	var b: Vector2 = (rect.end - origin) / UNIT
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(a.x, 0, a.y), Vector3(b.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(a.x, 0, b.y)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_ledge = _mat("vista_near", {"tex": ground, "rect": Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y), "origin": origin, "edge_z": info["near"]["edge_z"]})
	_add(m, _ledge)


## Трава, камни и ели на уступе и сам отряд, от дальних к ближним.
func _foreground(l: Dictionary, party: Array[Texture2D], spots: Array, on_road: Callable) -> void:
	var tx: Texture2D = region.tex("vista", "atlas_near")
	var rects: Dictionary = region.art["atlas_near"]["rects"]
	var items: Array[Dictionary] = []
	var put: Callable = func(id: String, x: float, z: float, h: float, sway: float) -> void:
		var r: Array = rects[id]
		var w: float = h * float(r[2]) / float(r[3])
		items.append({"pos": Vector3(x, 0, z), "rect": Rect2(-w * 0.5, -h * 0.03, w, h), "uv": Rect2(Vector2(r[0], r[1]) / tx.get_size(), Vector2(r[2], r[3]) / tx.get_size()), "follow": 1.0, "sway": sway})
	for i: Array in l["items"]:
		put.call(i[0], i[1], i[2], i[3], i[4])
	var g: RandomNumberGenerator = RandomNumberGenerator.new()
	g.seed = int(l["grass_seed"])
	for i: int in int(l["grass"]):
		var x: float = g.randf_range(-2.6, 2.6)
		var z: float = g.randf_range(-1.55, 0.75)
		if on_road.call(origin + Vector2(x, z) * UNIT) or z < float(info["near"]["edge_z"]) + 0.16 + 0.055 * x * x - 0.084 * x:
			continue
		put.call("grass%d" % g.randi_range(0, 3), x, z, g.randf_range(0.09, 0.19), 2.2)
	items = items.filter(func(it: Dictionary) -> bool:      # сразу за героем трава выглядит как хохолок
		return not spots.any(func(p: Array) -> bool: return absf(it["pos"].x - float(p[0])) < 0.22 and absf(it["pos"].z - float(p[1]) + 0.25) < 0.4))
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].z < b["pos"].z)
	for i: int in party.size():
		var sm: ShaderMaterial = _mat("vista_shadow", {"tex": party[i]})
		_hero_shadows.append(sm)
		_add(_cards([_hero_card(spots[i])]), sm)
	var from: int = 0
	var order: Array = range(party.size())
	order.sort_custom(func(a: int, b: int) -> bool: return float(spots[a][1]) < float(spots[b][1]))
	for i: int in order:
		var to: int = from
		while to < items.size() and (items[to]["pos"] as Vector3).z < float(spots[i][1]):
			to += 1
		_props_mesh(items.slice(from, to), tx)
		from = to
		var m: ShaderMaterial = _mat("vista_card", {"tex": party[i], "painted": 1.0})
		_heroes.append(m)
		_follow.append(m)
		_add(_cards([_hero_card(spots[i])]), m)
	_props_mesh(items.slice(from), tx)


func _hero_card(spot: Array) -> Dictionary:
	var h: float = MapView.HERO_H / UNIT
	return {"pos": Vector3(spot[0], 0, spot[1]), "rect": Rect2(-h * 0.5, -h * 0.04, h, h), "uv": Rect2(0, 0, 1.0 / PARTY_GRID, 1), "follow": 1.0}


func _props_mesh(items: Array[Dictionary], tx: Texture2D) -> void:
	if items.is_empty():
		return
	var m: ShaderMaterial = _mat("vista_card", {"tex": tx, "painted": 1.0, "fade": 0.0})
	_follow.append(m)
	_fading.append(m)
	_add(_cards(items), m)


## Плавная кривая через ключи без рывков и перелётов (монотонный кубический сплайн). from, to — скорость на концах.
static func spline(t: float, ts: PackedFloat32Array, vs: PackedFloat32Array, from: float = 0.0, to: float = 0.0) -> float:
	var n: int = ts.size()
	if t <= ts[0]:
		return vs[0]
	if t >= ts[n - 1]:
		return vs[n - 1]
	var i: int = clampi(ts.bsearch(t, false) - 1, 0, n - 2)
	var slope: Callable = func(k: int) -> float:
		if k <= 0 or k >= n - 1:
			return from if k <= 0 else to
		var a: float = (vs[k] - vs[k - 1]) / (ts[k] - ts[k - 1])
		var b: float = (vs[k + 1] - vs[k]) / (ts[k + 1] - ts[k])
		return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)
	var h: float = ts[i + 1] - ts[i]
	var u: float = (t - ts[i]) / h
	var m0: float = slope.call(i) * h
	var m1: float = slope.call(i + 1) * h
	return (2 * u * u * u - 3 * u * u + 1) * vs[i] + (u * u * u - 2 * u * u + u) * m0 + (3 * u * u - 2 * u * u * u) * vs[i + 1] + (u * u * u - u * u) * m1


func _key(t: float, pick: Callable, from: float = 0.0, to: float = 0.0) -> float:
	var ts: PackedFloat32Array = []
	var vs: PackedFloat32Array = []
	for k: Dictionary in info["camera"]:
		ts.append(float(k["t"]))
		vs.append(pick.call(k))
	return spline(t, ts, vs, from, to)


func show_at(t: float, clock: float, screen: Vector2) -> void:
	var tall: float = clampf(1.15 - screen.x / screen.y, 0.0, 0.7)     # на вертикальном экране угол шире
	var fov: float = _key(t, func(k: Dictionary) -> float: return float(k["fov"])) + tall * 34.0
	var top: float = map_view(info, screen) / UNIT * 0.5 / tan(deg_to_rad(fov * 0.5))   # высота, с которой вид совпадает с картой
	var pos: Vector3 = Vector3(_key(t, func(k: Dictionary) -> float: return float(k["pos"][0])), _key(t, func(k: Dictionary) -> float: return top * float(k["fall"]) if k.has("fall") else float(k["pos"][1]), -SWAP_SPEED * top, SWAP_SPEED * top), _key(t, func(k: Dictionary) -> float: return float(k["pos"][2])))
	pos.x *= 1.0 - tall
	var pitch: float = deg_to_rad(_key(t, func(k: Dictionary) -> float: return float(k["pitch"])))
	# нижний край кадра не должен выйти за ближний край земли (вертикальный экран)
	var low: float = pitch + deg_to_rad(fov * 0.5)
	if low > 0.05 and low < 1.2:
		pos.z = minf(pos.z, _back_edge + pos.y / tan(low))
	_cam.fov = fov
	_cam.position = pos
	_cam.rotation = Vector3(-pitch, 0, 0)
	var ts: PackedFloat32Array = []
	var vs: PackedFloat32Array = []
	for k: Array in info["wash"]:
		ts.append(float(k[0]))
		vs.append(float(k[1]))
	var wash: float = spline(t, ts, vs)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("wash", wash)
	for m: ShaderMaterial in _follow:
		m.set_shader_parameter("follow_pitch", maxf(0.0, pitch))
	_ledge.set_shader_parameter("cut", smoothstep(1.7, 3.0, t) * (1.0 - smoothstep(float(info["uncut_at"]), float(info["uncut_at"]) + 0.9, t)))
	var near_fade: float = 1.0 - smoothstep(deg_to_rad(62.0), deg_to_rad(84.0), pitch)
	for m: ShaderMaterial in _fading:
		m.set_shader_parameter("fade", near_fade)
	for d: Dictionary in _drift:
		(d["m"] as ShaderMaterial).set_shader_parameter("drift", (t - 8.0) * float(d["v"]))
	for i: int in _heroes.size():
		var f: float = float(int(fposmod(clock * 1.8 / TAU + i * 0.31, 1.0) * PARTY_GRID) % PARTY_GRID) / PARTY_GRID
		_heroes[i].set_shader_parameter("uv_shift", Vector2(f, 0))
	for b: Dictionary in _birds:
		var l: Dictionary = b["l"]
		var rank: float = ceilf(b["i"] / 2.0)
		var side: float = 1.0 if b["i"] % 2 else -1.0
		var v: float = float(l["speed"])
		(b["n"] as MeshInstance3D).position = Vector3(float(l["x"]) + (t - 9.0) * v * 2.0 - signf(v) * rank * 1.1, float(l["y"]) + side * rank * 0.42 + sin(clock * 0.9 + b["i"]) * 0.15 + t * 0.05, l["z"])
		(b["m"] as ShaderMaterial).set_shader_parameter("uv_shift", Vector2([0, 1, 2, 1][int(clock * 6.0 + b["i"] * 1.3) % 4] / 3.0, 0))
	for q: Dictionary in _puffs:
		var u: float = fposmod(clock / 8.0 + q["k"] / 9.0, 1.0)
		var n: MeshInstance3D = q["n"]
		n.position = q["at"] + Vector3(u * u * 2.4, u * 3.4, 0)
		n.scale = Vector3.ONE * (0.35 + u * 1.9)
		(q["m"] as ShaderMaterial).set_shader_parameter("amount", 0.85 * smoothstep(0.0, 0.12, u) * (1.0 - u))


## Сколько px карты видно по высоте в момент подмены: весь отряд в кадре, но ничего, кроме земли.
static func map_view(v: Dictionary, screen: Vector2) -> float:
	return maxf(minf(float(v["map_view"]), 335.0 * screen.y / screen.x), 130.0 * screen.y / screen.x)


func set_active(on: bool) -> void:
	visible = on
	_cam.current = on
