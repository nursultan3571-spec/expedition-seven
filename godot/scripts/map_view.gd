class_name MapView
extends Node2D
## Вид сверху: пергамент, земля, горы, лес, отряд, туман, облака, птицы и тени. Собирается из данных нода.

const HERO_H: float = 41.3         # клетка героя на карте, px
const HERO_CELL: float = 168.0
const HERO_GAP: float = 30.0
const BAND: int = 8                 # лес рисуем полосами такой высоты: внутри полосы порядок по y точный

var region: Region
var fog: WarFog
var cam: Vector2
var zoom: float = 1.0
var hero_size: float = 1.0
var show_clouds: bool = true
var heroes: Array[MapFigure] = []

var _things: Node2D
var _shadows: SubViewport
var _shadow_root: Node2D
var _birds: Array[Sprite2D] = []
var _bird_shadows: Array[Sprite2D] = []
var _clouds: Array[Sprite2D] = []
var _mist: Array[Sprite2D] = []
var _puffs: Array[Sprite2D] = []
var _labels: Array[Label] = []
var _label_scale: float = 1.0
var _ground_mat: ShaderMaterial
var _prop_mat: ShaderMaterial
var _shadow_users: Array[ShaderMaterial] = []
var _figure_mat: ShaderMaterial
var _figure_shadow_mat: ShaderMaterial


func _mat(shader: String, params: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func setup(r: Region, f: WarFog) -> void:
	region = r
	fog = f
	RenderingServer.global_shader_parameter_set("g_world", r.size)
	_shadows = SubViewport.new()
	_shadows.world_2d = World2D.new()
	_shadows.disable_3d = true
	_shadows.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_shadows.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(_shadows)
	_shadow_root = Node2D.new()
	_shadows.add_child(_shadow_root)
	_build_ground()
	_build_labels()
	_things = Node2D.new()
	_things.y_sort_enabled = true
	add_child(_things)
	_build_mountains()
	_build_props()
	_build_trees()
	_build_air()
	_build_heroes()
	for m: ShaderMaterial in _shadow_users:
		m.set_shader_parameter("shadow_buf", _shadows.get_texture())


func _build_ground() -> void:
	# бумага только вокруг земли: под землёй её всё равно не видно
	var paper: Node2D = Node2D.new()
	add_child(paper)
	var m: ShaderMaterial = _mat("map_paper")
	const FAR: float = 4000.0
	for r: Rect2 in [Rect2(-FAR, -FAR, region.size.x + FAR * 2.0, FAR), Rect2(-FAR, region.size.y, region.size.x + FAR * 2.0, FAR), Rect2(-FAR, 0, FAR, region.size.y), Rect2(region.size.x, 0, FAR, region.size.y)]:
		var p: Polygon2D = Polygon2D.new()
		p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		p.material = m
		paper.add_child(p)
	if region.format == 1:
		_build_painted_land()
	else:
		_build_wide_land()


## Перевал: вся земля одной готовой картинкой.
func _build_painted_land() -> void:
	var g: Sprite2D = Sprite2D.new()
	g.texture = region.tex("map", "gr")
	g.centered = false
	_ground_mat = _mat("map_ground", {"sketch": region.tex("sketch", "gr"), "war_fog": fog.texture})
	for v: Dictionary in region.vistas:
		if v.has("near"):
			var q: Array = v["near"]["rect"]
			_ground_mat.set_shader_parameter("near_tex", region.tex("vista", v["near"]["tex"]))
			_ground_mat.set_shader_parameter("near_rect", Vector4(q[0], q[1], q[2], q[3]))
	g.material = _ground_mat
	_shadow_users.append(_ground_mat)
	add_child(g)


## Большой край: цветная основа и поля расстояний, а дороги, реки и траву поверх рисует шейдер.
func _build_wide_land() -> void:
	var g: Sprite2D = Sprite2D.new()
	g.texture = region.tex("map", "land")
	g.centered = false
	g.scale = region.size / g.texture.get_size()
	_ground_mat = _mat("map_land", {"fields": region.tex("map", "fields"), "tile": region.tex("map", "tile"), "war_fog": fog.texture})
	g.material = _ground_mat
	_shadow_users.append(_ground_mat)
	add_child(g)
	RenderingServer.global_shader_parameter_set("g_lamp_map", _lamp_map())


## Кусок земли большого края без света и тумана войны, dense — точек картинки в точке карты. Готов через кадр после добавления в сцену.
func ground_piece(rect: Rect2, dense: float) -> SubViewport:
	var v: SubViewport = SubViewport.new()
	v.size = Vector2i(rect.size * dense)
	v.world_2d = World2D.new()
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	v.ready.connect(func() -> void: v.canvas_transform = Transform2D(0.0, Vector2(dense, dense), 0.0, -rect.position * dense))
	var g: Sprite2D = Sprite2D.new()
	g.texture = region.tex("map", "land")
	g.centered = false
	g.scale = region.size / g.texture.get_size()
	g.material = _ground_mat.duplicate()
	(g.material as ShaderMaterial).set_shader_parameter("plain", 1.0)
	v.add_child(g)
	return v


## Свет окон и костров, запечённый в маленькую картинку: фонарей может быть сколько угодно.
func _lamp_map() -> Texture2D:
	const STEP: float = 16.0
	var g: Image = Image.create(int(region.size.x / STEP), int(region.size.y / STEP), false, Image.FORMAT_L8)
	for l: Array in region.data["lamps"]:
		var c: Vector2 = Vector2(l[0], l[1])
		var r: float = float(l[2])
		var a: Vector2i = Vector2i((c - Vector2.ONE * r * 1.8) / STEP).max(Vector2i.ZERO)
		var b: Vector2i = Vector2i((c + Vector2.ONE * r * 1.8) / STEP).min(g.get_size())
		for y: int in range(a.y, b.y):
			for x: int in range(a.x, b.x):
				var d: float = (((Vector2(x, y) + Vector2(0.5, 0.5)) * STEP - c) * Vector2(1.0, 1.35)).length() / r
				g.set_pixel(x, y, Color.WHITE * minf(1.0, g.get_pixel(x, y).r + exp(-d * d * 2.2)))
	return ImageTexture.create_from_image(g)


func _build_labels() -> void:
	var font: Font = load("res://art/fonts/Kurale-Regular.ttf")
	var m: ShaderMaterial = _mat("map_label", {"war_fog": fog.texture})
	for l: Dictionary in region.data["labels"]:
		var t: Label = Label.new()
		t.text = l["text"]
		t.add_theme_font_override("font", font)
		t.add_theme_font_size_override("font_size", int(float(l["size"]) * 2.0))   # крупно, чтобы не мылилось при приближении
		t.add_theme_color_override("font_color", Color.WHITE)
		t.material = m
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		t.scale = Vector2(0.5, 0.5)
		t.size = t.get_minimum_size()
		t.pivot_offset = Vector2.ZERO
		t.set_meta("l", l)
		_labels.append(t)
		t.rotation = float(l["angle"])
	_scale_labels(1.0)


## На общем плане подписи крупнее, чтобы читались, а мелкие прячутся.
func _scale_labels(k: float) -> void:
	for t: Label in _labels:
		var l: Dictionary = t.get_meta("l")
		t.visible = k < 1.8 or float(l["size"]) > 30.0
		t.scale = Vector2(0.5, 0.5) * k
		t.position = Vector2(l["x"], l["y"]) - (t.size * 0.25 * k).rotated(t.rotation)


func _build_mountains() -> void:
	for m: Dictionary in region.data["massifs"]:
		var tx: Texture2D = region.tex("map", m["id"])
		var d: float = float(m["depth"])
		var k: float = float(m.get("scale", 1.0))
		var flip: bool = m.get("flip", false)
		var shift: float = d * 0.25
		var box: Vector2 = tx.get_size()
		var s: Sprite2D = Sprite2D.new()
		s.texture = tx
		s.centered = false
		s.flip_h = flip
		s.position = Vector2(m["x"], float(m["y"]) - shift)
		s.scale = Vector2(k, k)
		s.offset = Vector2(-box.x * 0.5, -box.y + 10.0 + shift / k)
		s.material = _mat("map_stand", {"sketch": region.tex("sketch", m["id"]), "war_fog": fog.texture, "depth": d, "height": box.y * k, "sort_shift": shift, "big": 1.0})
		_shadow_users.append(s.material)
		_things.add_child(s)
		if float(m["height"]) > 100.0:
			var q: Sprite2D = Sprite2D.new()
			q.texture = tx
			q.centered = false
			q.flip_h = flip
			q.position = Vector2(m["x"], m["y"])
			q.scale = Vector2(k, k)
			q.offset = Vector2(-box.x * 0.5, -box.y + 2.0)
			q.material = _mat("map_shadow", {"lift": d * 0.30, "len": 0.80})
			_shadow_root.add_child(q)
			# тень уходит далеко вправо от рисунка: не отсекать её, когда сама гора за краем экрана
			RenderingServer.canvas_item_set_custom_rect(q.get_canvas_item(), true, Rect2(-box.x * 0.5 - 40.0, -box.y - d - 40.0, box.x + box.y * 1.1 + 80.0, box.y + d + 80.0))


## Постройки и знаки. "flat" — лежит на земле (мост): отряд всегда поверх него, тени нет.
func _build_props() -> void:
	var atlas: Texture2D = region.tex("map", "atlas")
	_prop_mat = _mat("map_stand", {"sketch": region.tex("sketch", "atlas"), "war_fog": fog.texture, "height": 130.0})
	_shadow_users.append(_prop_mat)
	var shadows: QuadMesh2D = QuadMesh2D.new()
	for p: Dictionary in region.data["props"]:
		var r: Array = region.art["atlas"]["rects"][p["id"]]
		var rect: Rect2 = Rect2(r[0], r[1], r[2], r[3])
		var k: float = float(p["scale"])
		var flat: bool = p.get("flat", false)
		var s: Sprite2D = Sprite2D.new()
		s.texture = atlas
		s.region_enabled = true
		s.region_rect = rect
		s.centered = false
		s.position = Vector2(p["x"], p["y"])
		s.scale = Vector2(k, k)
		s.offset = Vector2(-rect.size.x * 0.5, -rect.size.y + 3.0 / k)
		s.material = _prop_mat
		if flat:
			add_child(s)
			move_child(s, _things.get_index())
			continue
		_things.add_child(s)
		_add_shadow(shadows, s.position, rect, k, atlas.get_size())
	_shadow_root.add_child(shadows.node(atlas, _mat("map_shadow_trees")))


## Временные предметы: лагерь отряда. items: имя в атласе, сдвиг от места, размер. Убрать — queue_free().
func pitch(items: Array, at: Vector2) -> Node2D:
	var root: Node2D = Node2D.new()
	root.y_sort_enabled = true
	_things.add_child(root)
	for it: Array in items:
		var r: Array = region.art["atlas"]["rects"][it[0]]
		var k: float = float(it[2])
		var s: Sprite2D = Sprite2D.new()
		s.texture = region.tex("map", "atlas")
		s.region_enabled = true
		s.region_rect = Rect2(r[0], r[1], r[2], r[3])
		s.centered = false
		s.position = at + it[1]
		s.scale = Vector2(k, k)
		s.offset = Vector2(-float(r[2]) * 0.5, -float(r[3]) + 3.0 / k)
		s.material = _prop_mat
		root.add_child(s)
	return root


func _add_shadow(to: QuadMesh2D, pos: Vector2, rect: Rect2, k: float, atlas: Vector2) -> void:
	var hw: float = rect.size.x * k * 0.5
	to.add(Rect2(pos.x - hw, pos.y, hw * 2.0, 2.0), Rect2(rect.position / atlas, rect.size / atlas), rect.size.y * k, 0.0)


## Лес сетками: тысячи отдельных узлов браузер не потянет. Полоса карты — один узел в общем порядке по y.
func _build_trees() -> void:
	var atlas: Texture2D = region.tex("map", "atlas")
	var size: Vector2 = atlas.get_size()
	var mat: ShaderMaterial = _mat("map_stand_many", {"sketch": region.tex("sketch", "atlas"), "war_fog": fog.texture, "sway": 1.0})
	_shadow_users.append(mat)
	var shadow_mat: ShaderMaterial = _mat("map_shadow_trees")
	var rects: Array[Rect2] = []
	for k: String in region.tree_kinds:
		var r: Array = region.art["atlas"]["rects"][k]
		rects.append(Rect2(r[0], r[1], r[2], r[3]))
	var rows: Array[PackedInt32Array] = []      # номера деревьев по строкам карты: так они уже стоят по порядку
	rows.resize(int(region.size.y) + 1)
	for i: int in range(0, region.trees.size(), 4):
		rows[clampi(int(region.trees[i + 1]), 0, rows.size() - 1)].append(i)
	var shadows: QuadMesh2D = QuadMesh2D.new()
	for from: int in range(0, rows.size(), BAND):
		var band: QuadMesh2D = QuadMesh2D.new()
		var base: float = from + BAND * 0.5
		for y: int in range(from, mini(from + BAND, rows.size())):
			for i: int in rows[y]:
				var pos: Vector2 = Vector2(region.trees[i], region.trees[i + 1])
				var rect: Rect2 = rects[int(region.trees[i + 2])]
				var k: float = region.trees[i + 3]
				var box: Vector2 = rect.size * k
				band.add(Rect2(pos.x - box.x * 0.5, pos.y - base - box.y + 3.0, box.x, box.y), Rect2(rect.position / size, rect.size / size), box.y - 3.0, -3.0)
				_add_shadow(shadows, pos, rect, k, size)
		if not band.is_empty():
			var n: MeshInstance2D = band.node(atlas, mat)
			n.position.y = base
			_things.add_child(n)
		if (from / BAND) % 60 == 59 and not shadows.is_empty():      # тени режем крупнее, по полэкрана
			_shadow_root.add_child(shadows.node(atlas, shadow_mat))
			shadows = QuadMesh2D.new()
	if not shadows.is_empty():
		_shadow_root.add_child(shadows.node(atlas, shadow_mat))


func _white() -> Texture2D:
	var g: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	g.fill(Color.WHITE)
	return ImageTexture.create_from_image(g)


func _build_air() -> void:
	var white: Texture2D = _white()
	var mm: ShaderMaterial = _mat("map_mist", {"war_fog": fog.texture})
	var i: int = 0
	for m: Variant in region.data["mist"]:
		var q: Array = m if m is Array else [m["x"], m["y"], m["w"], m["h"]]
		var s: Sprite2D = Sprite2D.new()
		s.texture = white
		s.position = Vector2(q[0], q[1])
		s.scale = Vector2(q[2], q[3]) / 4.0
		s.self_modulate = Color(i / 16.0, 1, 1, 1)
		s.material = mm
		_things.add_child(s)
		_mist.append(s)
		i += 1
	var pm: ShaderMaterial = _mat("map_mist", {"war_fog": fog.texture, "puff": true})
	for v: Array in region.data["smoke"]:
		for k: int in 14:
			var s: Sprite2D = Sprite2D.new()
			s.texture = white
			s.position = Vector2(v[0], v[1])
			s.material = pm
			s.set_meta("vent", v)
			s.set_meta("k", k)
			_things.add_child(s)
			_puffs.append(s)
	var bird_tex: Texture2D = load("res://art/heroes/birds.webp")
	var bm: ShaderMaterial = _mat("map_token", {"war_fog": fog.texture, "use_fog": 1.0})
	var sm: ShaderMaterial = _mat("map_shadow", {"channel": Vector2(0, 1), "len": 0.0, "strength": 0.7})
	for k: int in 9:
		var s: Sprite2D = Sprite2D.new()
		s.texture = bird_tex
		s.hframes = 3
		s.scale = Vector2(34, 34) / 128.0
		s.material = bm
		s.z_index = 2
		add_child(s)
		_birds.append(s)
		var q: Sprite2D = Sprite2D.new()
		q.texture = bird_tex
		q.hframes = 3
		q.scale = Vector2(24, 15) / 128.0
		q.material = sm
		_shadow_root.add_child(q)
		_bird_shadows.append(q)
	var cm: ShaderMaterial = _mat("map_token", {"war_fog": fog.texture})
	for c: Array in region.data["clouds"]:
		var s: Sprite2D = Sprite2D.new()
		s.texture = region.tex("map", c[0])
		s.scale = Vector2.ONE * 620.0 * float(c[3]) / 560.0
		s.material = cm
		s.z_index = 3
		s.set_meta("c", c)
		add_child(s)
		_clouds.append(s)


func _build_heroes() -> void:
	_figure_mat = _mat("map_token", {"war_fog": fog.texture, "use_shadow": 1.0, "use_lamps": 1.0})
	_figure_shadow_mat = _mat("map_shadow", {"channel": Vector2(0, 1), "len": 1.0})
	_shadow_users.append(_figure_mat)
	var sheets: Array[Texture2D] = []
	for n: String in region.data.get("party", []):
		sheets.append(load("res://art/heroes/%s.webp" % n))
	set_party(sheets, Vector2i(12, 4), 1.0)


## Новая фигурка на карте. grid — кадров в листе по ширине и высоте, foot — где в клетке ступни. Убрать — remove().
## dense — во сколько раз лист плотнее листа из art/heroes.
func figure(sheet: Texture2D, grid: Vector2i, foot: float = 0.96, dense: float = LookSheet.DENSITY) -> MapFigure:
	var parts: Array[Sprite2D] = []
	for k: int in 3:
		var s: Sprite2D = Sprite2D.new()
		s.material = _figure_shadow_mat if k == 2 else _figure_mat
		if k == 1:                       # просвечивает, если фигурку закрыло горой или елью
			s.self_modulate.a = 0.30
			s.z_index = 1
		([_things, self, _shadow_root][k] as Node).add_child(s)
		parts.append(s)
	return MapFigure.new(sheet, grid, foot, dense, parts)


func set_party(sheets: Array[Texture2D], grid: Vector2i, dense: float = LookSheet.DENSITY) -> void:
	for f: MapFigure in heroes:
		f.remove()
	heroes.clear()
	for t: Texture2D in sheets:
		heroes.append(figure(t, grid, 0.96, dense))


## row: 0 шаг, 1 стойка, 2 шаг со спины, 3 стойка со спины
func pose_hero(i: int, pos: Vector2, row: int, flip: bool, phase: float) -> void:
	heroes[i].pose(pos, heroes[i].phase_frame(row, phase), flip, hero_size)


func animate(t: float, party: Vector2, light: Daylight) -> void:
	var far: float = 1.0 - smoothstep(1.5, 3.0, zoom / maxf(1.0, get_viewport_rect().size.length() / 1500.0))      # при нырке к отряду воздух расступается
	for m: Sprite2D in _mist:
		m.self_modulate.a = 0.85 * light.mist * far
		m.visible = m.self_modulate.a > 0.02
	for l: Label in _labels:
		l.self_modulate.a = far
	var view: Rect2 = Rect2(cam, Vector2.ZERO).grow(get_viewport_rect().size.length() * 0.5 / zoom + 200.0)
	for p: Sprite2D in _puffs:
		var v: Array = p.get_meta("vent")
		p.visible = view.has_point(p.position)
		if not p.visible:
			continue
		var k: float = float(p.get_meta("k"))
		var life: float = fposmod(t + k * 0.5, 7.0)
		var born: float = floorf((t + k * 0.5) / 7.0)
		var seed_v: float = fposmod(sin((born * 14.0 + k) * 12.9898) * 43758.5453, 1.0)
		var u: float = life / 7.0
		var r: float = 9.0 + u * 42.0
		var at: Vector2 = Vector2(u * u * 95.0 + sin(life + seed_v * 6.0) * 4.0, -float(v[2]) - u * 150.0)
		p.offset = at / (Vector2(r, r * 0.8) * 0.5)
		p.scale = Vector2(r, r * 0.8) * 0.5
		p.self_modulate = Color(seed_v, 1, 1, 0.55 * smoothstep(0.0, 0.1, u) * (1.0 - u))
	var c: float = floorf(t / 34.0)
	var w: float = t / 34.0 - c
	var dir: float = -1.0 if int(c) % 2 else 1.0
	var lead: Vector2 = party + Vector2(dir * (w - 0.45) * 2100.0, -190.0 + (int(c) % 3) * 90.0 - w * 160.0)
	for i: int in _birds.size():
		var rank: float = ceilf(i / 2.0)
		var side: float = 1.0 if i % 2 else -1.0
		var p: Vector2 = lead + Vector2(-dir * rank * 30.0 + sin(t * 0.7 + i) * 5.0, side * rank * 17.0 + cos(t * 0.9 + i * 2.0) * 4.0)
		var f: int = [0, 1, 2, 1][int(t * 7.0 + i * 1.3) % 4]
		# узел стоит на земле под птицей, чтобы туман войны считался верно
		_birds[i].position = p + Vector2(0, 120)
		_birds[i].offset = Vector2(0, -120) / _birds[i].scale.y
		_birds[i].frame = f
		_bird_shadows[i].position = p + Vector2(light.shadow.x * 96.0, 120)
		_bird_shadows[i].frame = f
	for s: Sprite2D in _clouds:
		var q: Array = s.get_meta("c")
		var x: float = fposmod(float(q[1]) + t * float(q[4]), region.size.x + 1400.0) - 700.0
		s.position = cam + (Vector2(x, q[2]) - cam) * 1.42       # облака ближе к нам, чем земля
		var near: float = ((s.position - party) * Vector2(1.0 / 1.5, 1.0)).length()
		s.modulate.a = 0.80 * smoothstep(230.0, 520.0, near) * far
		s.visible = show_clouds and s.modulate.a > 0.01


func apply_camera(screen: Vector2) -> void:
	var tr: Transform2D = Transform2D(0.0, Vector2(zoom, zoom), 0.0, screen * 0.5 - cam * zoom)
	get_viewport().canvas_transform = tr
	var half: Vector2i = Vector2i((screen * 0.5).ceil()).max(Vector2i(2, 2))
	if _shadows.size != half:
		_shadows.size = half
	_shadows.canvas_transform = tr.scaled(Vector2(half) / screen)
	var k: float = clampf(0.42 * (screen.length() / 1500.0) / zoom, 1.0, 2.2)
	if region.format > 1 and not is_equal_approx(k, _label_scale):
		_label_scale = k
		_scale_labels(k)
	RenderingServer.global_shader_parameter_set("g_cam", Vector4(cam.x, cam.y, 2.0 * zoom / screen.x, 2.0 * zoom / screen.y))
	if region.format == 1:
		_ground_mat.set_shader_parameter("near_on", smoothstep(1.35, 2.3, zoom))


func set_active(on: bool) -> void:
	visible = on
	_shadows.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
