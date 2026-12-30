class_name MapView
extends Node2D
## Вид сверху: пергамент, земля, горы, лес, отряд, туман, облака, птицы и тени. Собирается из данных нода.

const HERO_H: float = 41.3         # клетка героя на карте, px
const HERO_CELL: float = 168.0
const HERO_GAP: float = 30.0

var region: Region
var fog: WarFog
var cam: Vector2
var zoom: float = 1.0
var hero_size: float = 1.0
var show_clouds: bool = true
var hero_pos: PackedVector2Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]

var _things: Node2D
var _shadows: SubViewport
var _shadow_root: Node2D
var _heroes: Array[Sprite2D] = []
var _ghosts: Array[Sprite2D] = []
var _hero_shadows: Array[Sprite2D] = []
var _birds: Array[Sprite2D] = []
var _bird_shadows: Array[Sprite2D] = []
var _clouds: Array[Sprite2D] = []
var _mist: Array[Sprite2D] = []
var _puffs: Array[Sprite2D] = []
var _ground_mat: ShaderMaterial
var _shadow_users: Array[ShaderMaterial] = []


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
	_build_small()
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
		t.rotation = float(l["angle"])
		t.position = Vector2(l["x"], l["y"]) - (t.size * 0.25).rotated(t.rotation)


func _build_mountains() -> void:
	for m: Dictionary in region.data["massifs"]:
		var tx: Texture2D = region.tex("map", m["id"])
		var d: float = float(m["depth"])
		var shift: float = d * 0.25
		var s: Sprite2D = Sprite2D.new()
		s.texture = tx
		s.centered = false
		s.flip_h = m["flip"]
		s.position = Vector2(m["x"], float(m["y"]) - shift)
		s.offset = Vector2(-tx.get_width() * 0.5, -tx.get_height() + 10.0 + shift)
		s.material = _mat("map_stand", {"sketch": region.tex("sketch", m["id"]), "war_fog": fog.texture, "depth": d, "height": float(tx.get_height()), "sort_shift": shift, "big": 1.0})
		_shadow_users.append(s.material)
		_things.add_child(s)
		if float(m["height"]) > 100.0:
			var q: Sprite2D = Sprite2D.new()
			q.texture = tx
			q.centered = false
			q.flip_h = m["flip"]
			q.position = Vector2(m["x"], m["y"])
			q.offset = Vector2(-tx.get_width() * 0.5, -tx.get_height() + 2.0)
			q.material = _mat("map_shadow", {"lift": d * 0.30, "len": 0.80})
			_shadow_root.add_child(q)
			# тень уходит далеко от рисунка: не отсекать, когда сама гора за краем экрана
			RenderingServer.canvas_item_set_custom_rect(q.get_canvas_item(), true, Rect2(-3000, -3000, 6000, 6000))


func _build_small() -> void:
	var atlas: Texture2D = region.tex("map", "atlas")
	var sketch: Texture2D = region.tex("sketch", "atlas")
	var rects: Dictionary = region.art["atlas"]["rects"]
	var tree_mat: ShaderMaterial = _mat("map_stand", {"sketch": sketch, "war_fog": fog.texture, "sway": 1.0})
	var prop_mat: ShaderMaterial = _mat("map_stand", {"sketch": sketch, "war_fog": fog.texture, "height": 130.0})
	_shadow_users.append_array([tree_mat, prop_mat])
	var verts: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	var cols: PackedColorArray = []
	var idx: PackedInt32Array = []
	var items: Array = []
	for t: Array in region.data["trees"]:
		items.append([Vector2(t[0], t[1]), t[2], t[3], tree_mat])
	for p: Dictionary in region.data["props"]:
		items.append([Vector2(p["x"], p["y"]), p["id"], p["scale"], prop_mat])
	for it: Array in items:
		var r: Array = rects[it[1]]
		var rect: Rect2 = Rect2(r[0], r[1], r[2], r[3])
		var k: float = float(it[2])
		var pos: Vector2 = it[0]
		var s: Sprite2D = Sprite2D.new()
		s.texture = atlas
		s.region_enabled = true
		s.region_rect = rect
		s.centered = false
		s.position = pos
		s.scale = Vector2(k, k)
		s.offset = Vector2(-rect.size.x * 0.5, -rect.size.y + 3.0 / k)
		s.material = it[3]
		_things.add_child(s)
		var hw: float = rect.size.x * k * 0.5
		var a: Vector2 = rect.position / atlas.get_size()
		var b: Vector2 = rect.end / atlas.get_size()
		var n: int = verts.size()
		var top: Color = Color(rect.size.y * k / 255.0, 0, 0)
		verts.append_array([pos + Vector2(-hw, 0), pos + Vector2(hw, 0), pos + Vector2(hw, 2), pos + Vector2(-hw, 2)])
		uvs.append_array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
		cols.append_array([top, top, Color.BLACK, Color.BLACK])
		idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi: MeshInstance2D = MeshInstance2D.new()
	mi.mesh = mesh
	mi.texture = atlas
	mi.material = _mat("map_shadow_trees")
	_shadow_root.add_child(mi)


func _white() -> Texture2D:
	var g: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	g.fill(Color.WHITE)
	return ImageTexture.create_from_image(g)


func _build_air() -> void:
	var white: Texture2D = _white()
	var mm: ShaderMaterial = _mat("map_mist", {"war_fog": fog.texture})
	var i: int = 0
	for m: Dictionary in region.data["mist"]:
		var s: Sprite2D = Sprite2D.new()
		s.texture = white
		s.position = Vector2(m["x"], m["y"])
		s.scale = Vector2(m["w"], m["h"]) / 4.0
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
	var hm: ShaderMaterial = _mat("map_token", {"war_fog": fog.texture, "use_shadow": 1.0, "use_lamps": 1.0})
	var sm: ShaderMaterial = _mat("map_shadow", {"channel": Vector2(0, 1), "len": 1.0})
	_shadow_users.append(hm)
	for n: String in region.data["party"]:
		for k: int in 3:
			var s: Sprite2D = Sprite2D.new()
			s.texture = load("res://art/heroes/%s.webp" % n)
			s.hframes = 12
			s.vframes = 4
			s.centered = false
			s.offset = Vector2(-HERO_CELL * 0.5, -HERO_CELL * 0.96)
			if k == 2:
				s.material = sm
				_shadow_root.add_child(s)
				_hero_shadows.append(s)
			else:
				s.material = hm
				if k == 1:                       # отряд просвечивает, если его закрыло горой или елью
					s.self_modulate.a = 0.30
					s.z_index = 1
					add_child(s)
					_ghosts.append(s)
				else:
					_things.add_child(s)
					_heroes.append(s)


## row: 0 шаг, 1 стойка, 2 шаг со спины, 3 стойка со спины
func pose_hero(i: int, pos: Vector2, row: int, flip: bool, phase: float) -> void:
	hero_pos[i] = pos
	for s: Sprite2D in [_heroes[i], _ghosts[i], _hero_shadows[i]]:
		s.position = pos
		s.scale = Vector2.ONE * HERO_H * hero_size / HERO_CELL
		s.flip_h = flip
		s.offset.x = -HERO_CELL * 0.5
		s.frame = row * 12 + int(fposmod(phase / TAU, 1.0) * 12.0) % 12


func animate(t: float, party: Vector2, light: Daylight) -> void:
	var far: float = 1.0 - smoothstep(1.5, 3.0, zoom / maxf(1.0, get_viewport_rect().size.length() / 1500.0))      # при нырке к отряду воздух расступается
	for m: Sprite2D in _mist:
		m.self_modulate.a = 0.85 * light.mist * far
		m.visible = m.self_modulate.a > 0.02
	for p: Sprite2D in _puffs:
		var v: Array = p.get_meta("vent")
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
	RenderingServer.global_shader_parameter_set("g_cam", Vector4(cam.x, cam.y, 2.0 * zoom / screen.x, 2.0 * zoom / screen.y))
	_ground_mat.set_shader_parameter("near_on", smoothstep(1.35, 2.3, zoom))


func set_active(on: bool) -> void:
	visible = on
	_shadows.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
