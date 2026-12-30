class_name WarFog
extends RefCounted
## Туман войны. Лучи расходятся от отряда и упираются в горы; с высоты видно дальше.
## Лучи и сетка считаются понемногу каждый кадр, чтобы не было рывков.

const RAYS: int = 480
const MARGIN: float = 300.0       # запас вокруг обзора, где место ещё бледнеет

var cell: float = 25.0           # размер клетки, px карты
var w: int
var h: int
var texture: Texture2D           # сглаженная, её читают шейдеры карты
var _cells: ImageTexture
var _soft: SubViewport
var opened: PackedFloat32Array   # место уже раскрашено
var seen: PackedFloat32Array     # видно сейчас
var _target: PackedFloat32Array
var _next: PackedFloat32Array
var _land: PackedFloat32Array
var _bytes: PackedByteArray
var _size: Vector2
var _ray: int = 0
var _from: Vector2
var _eye: float = 40.0
var _radius: float = 430.0
var _far: float = 2300.0
var _row: int = 0


func setup(region: Region, parent: Node) -> void:
	_size = region.size
	cell = region.fog_cell
	w = int(_size.x / cell)
	h = int(_size.y / cell)
	var n: int = w * h
	opened.resize(n)
	seen.resize(n)
	_target.resize(n)
	_next.resize(n)
	_land.resize(n)
	_bytes.resize(n * 2)
	_cells = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RG8, _bytes))
	_soft = SubViewport.new()
	var v: SubViewport = _soft
	v.size = Vector2i(w, h) * 2
	v.world_2d = World2D.new()
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var s: Sprite2D = Sprite2D.new()
	s.texture = _cells
	s.centered = false
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = ShaderMaterial.new()
	(s.material as ShaderMaterial).shader = load("res://shaders/fog_soft.gdshader")
	v.add_child(s)
	parent.add_child(v)
	texture = v.get_texture()
	for m: Dictionary in region.data["massifs"]:
		var c: Vector2 = Vector2(m["x"], float(m["y"]) - float(m["depth"]) * 0.5)
		var r: Vector2 = Vector2(float(region.art["sizes"][m["id"]][0]) * float(m.get("scale", 1.0)) * 0.46, float(m["depth"]) * 0.62)
		for j: int in range(maxi(0, int((c.y - r.y) / cell)), mini(h, int((c.y + r.y) / cell) + 1)):
			for i: int in range(maxi(0, int((c.x - r.x) / cell)), mini(w, int((c.x + r.x) / cell) + 1)):
				var q: float = ((Vector2(i + 0.5, j + 0.5) * cell - c) / r).length_squared()
				if q < 1.0:
					_land[j * w + i] = maxf(_land[j * w + i], float(m["height"]) * pow(1.0 - q, 0.8))
	for i: int in range(0, region.trees.size(), 4):
		var k: int = mini(int(region.trees[i + 1] / cell), h - 1) * w + mini(int(region.trees[i] / cell), w - 1)
		_land[k] = maxf(_land[k], 22.0 if _land[k] > 0.0 else 6.0)   # одинокое дерево обзор не закрывает


func clear() -> void:
	opened.fill(0.0)
	seen.fill(0.0)
	_bytes.fill(0)


## Что открыто, одной строкой для записи похода.
func pack() -> String:
	var b: PackedByteArray = []
	b.resize(w * h)
	for k: int in w * h:
		b[k] = _bytes[k * 2]
	return Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_DEFLATE))


## Открыть то же, что в записи. false, если запись не от этого края.
func unpack(text: String) -> bool:
	var b: PackedByteArray = Marshalls.base64_to_raw(text).decompress(w * h, FileAccess.COMPRESSION_DEFLATE) if text != "" else PackedByteArray()
	if b.size() != w * h:
		return false
	for k: int in w * h:
		opened[k] = b[k] / 255.0
		_bytes[k * 2] = b[k]
	_upload()
	return true


## Начать новый обзор из точки. night — 0 днём, 1 ночью.
func look(from: Vector2, elevation: float, night: float, radius: float = 0.0) -> void:
	_from = from
	_eye = elevation + 14.0
	_radius = radius if radius > 0.0 else (430.0 + 620.0 * smoothstep(60.0, 300.0, _eye)) * (1.0 - 0.38 * night)
	_far = maxf(2300.0 * (1.0 - 0.5 * night), radius)
	_next.fill(0.0)
	_ray = 0


func _cast(count: int) -> void:
	for a: int in range(_ray, mini(RAYS, _ray + count)):
		var d: Vector2 = Vector2.from_angle(a * TAU / RAYS)
		var top: float = -9.0
		var t: float = 0.0
		while t < _far:
			var p: Vector2 = _from + d * t
			if p.x < 0.0 or p.y < 0.0 or p.x >= _size.x or p.y >= _size.y:
				break
			var k: int = int(p.y / cell) * w + int(p.x / cell)
			var z: float = _land[k]
			var q: float = (z - _eye) / (t + 60.0)
			if t < 90.0 or q >= top - 0.03:
				var lim: float = _radius + z * 2.1 if z > 150.0 else _radius
				if t < lim:
					_next[k] = maxf(_next[k], 1.0 - smoothstep(lim * 0.8, lim, t))
			if t > 70.0:
				top = maxf(top, q)
			t += cell * 0.8
	_ray = mini(RAYS, _ray + count)
	if _ray >= RAYS:
		var x: PackedFloat32Array = _target
		_target = _next
		_next = x


## Клетки, до которых сейчас достаёт обзор. На большом крае остальные не трогаем.
func _window() -> Rect2i:
	var a: Vector2i = Vector2i(((_from - Vector2.ONE * (_far + MARGIN)) / cell).floor()).max(Vector2i.ZERO)
	var b: Vector2i = Vector2i(((_from + Vector2.ONE * (_far + MARGIN)) / cell).ceil()).min(Vector2i(w, h))
	return Rect2i(a, b - a)


func _step_rows(area: Rect2i, dt: float) -> void:
	for j: int in range(area.position.y, area.end.y):
		_step_cells(j * w + area.position.x, j * w + area.end.x, dt)


func _step_cells(from: int, to: int, dt: float) -> void:
	var a: float = 1.0 - exp(-dt * 1.6)
	var r: float = dt * 0.42
	for k: int in range(from, to):
		var g: float = _target[k]
		var s: float = seen[k]
		if g <= 0.0 and s < 0.004:
			if s > 0.0:
				seen[k] = 0.0
				_bytes[k * 2 + 1] = 0
			continue
		s += (g - s) * a
		seen[k] = s
		if g > 0.05 and opened[k] < 1.0:
			opened[k] = minf(1.0, opened[k] + r * g)
			_bytes[k * 2] = int(opened[k] * 255.0)
		_bytes[k * 2 + 1] = int(s * 255.0)


func update(dt: float) -> void:
	if _ray < RAYS:
		_cast(ceili(RAYS * dt / 0.34))
	const PART: int = 4
	var all: Rect2i = _window()
	var a: int = all.size.y * _row / PART
	var b: int = all.size.y * (_row + 1) / PART
	_step_rows(Rect2i(all.position.x, all.position.y + a, all.size.x, b - a), dt * PART)
	_row = (_row + 1) % PART
	if _row % 2 == 0:
		_upload()


## Сразу довести обзор до конца: при старте и после особых мест.
func settle(seconds: float) -> void:
	_cast(RAYS)
	_step_rows(Rect2i(0, 0, w, h), seconds)
	_upload()


func _upload() -> void:
	_cells.update(Image.create_from_data(w, h, false, Image.FORMAT_RG8, _bytes))


func is_open(p: Vector2) -> bool:
	return opened[clampi(int(p.y / cell), 0, h - 1) * w + clampi(int(p.x / cell), 0, w - 1)] > 0.5


func opened_share() -> float:
	var n: int = 0
	for v: float in opened:
		n += int(v > 0.5)
	return float(n) / opened.size()
