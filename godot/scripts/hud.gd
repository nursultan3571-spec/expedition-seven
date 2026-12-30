class_name Hud
extends CanvasLayer
## Кнопки, часы, титры и туманная завеса. Размеры в точках экрана, на плотных экранах всё крупнее.

const INK: Color = Color(0.17, 0.10, 0.06)
const PAPER: Color = Color(0.94, 0.88, 0.74)
const GOLD: Color = Color(0.72, 0.46, 0.16)

var fog_on: bool = true
var _frames: int = 0

var _main: Node
var _root: Control
var _veil: ColorRect
var _veil_mat: ShaderMaterial
var _title: Label
var _title_line: ColorRect
var _bar: PanelContainer
var _more: PanelContainer
var _status: Label
var _go: Button
var _fast: Button
var _wide: Button
var _hour: HSlider
var _hour_label: Label
var _back: Button
var _fps: Label
var _jumps: Dictionary = {}
var _serif: Font
var _display: Font


func setup(main: Node) -> void:
	_main = main
	layer = 5
	_serif = load("res://art/fonts/PT_Serif-Web-Regular.ttf")
	_display = load("res://art/fonts/Kurale-Regular.ttf")
	_veil = ColorRect.new()
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = load("res://shaders/veil.gdshader")
	_veil.material = _veil_mat
	add_child(_veil)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _theme()
	add_child(_root)
	_title = Label.new()
	_title.add_theme_font_override("font", _display)
	_title.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	_title.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.05, 0.75))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 2)
	_title.add_theme_constant_override("shadow_outline_size", 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_title_line = ColorRect.new()
	_title_line.color = Color(1.0, 0.93, 0.78)
	_title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_line)
	_build_status()
	_build_bar()
	_build_more()
	_back = _button("Вернуться к карте", _main.skip_vista)
	_root.add_child(_back)
	refresh()


func _box(bg: Color, edge: Color, pad: float = 12.0) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = edge
	b.set_border_width_all(1)
	b.set_corner_radius_all(5)
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.content_margin_top = 8
	b.content_margin_bottom = 8
	return b


func _theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = _serif
	t.default_font_size = 16
	t.set_stylebox("normal", "Button", _box(Color(PAPER, 0.92), Color(INK, 0.35)))
	t.set_stylebox("hover", "Button", _box(Color(1.0, 0.95, 0.83, 0.97), Color(INK, 0.6)))
	t.set_stylebox("pressed", "Button", _box(Color(0.86, 0.75, 0.54, 0.97), Color(INK, 0.7)))
	t.set_stylebox("hover_pressed", "Button", _box(Color(0.89, 0.78, 0.57, 0.97), Color(INK, 0.7)))
	var focus: StyleBoxFlat = _box(Color(0, 0, 0, 0), GOLD)
	focus.set_border_width_all(2)
	t.set_stylebox("focus", "Button", focus)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", _box(Color(PAPER, 0.93), Color(INK, 0.35), 14.0))
	var groove: StyleBoxFlat = StyleBoxFlat.new()
	groove.bg_color = Color(INK, 0.28)
	groove.set_corner_radius_all(3)
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", groove)
	var fill: StyleBoxFlat = groove.duplicate()
	fill.bg_color = GOLD
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var dot: GradientTexture2D = GradientTexture2D.new()
	dot.width = 26
	dot.height = 26
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.70, 0.88, 0.98])
	g.colors = PackedColorArray([Color(1, 0.96, 0.86), Color(1, 0.96, 0.86), INK, INK, Color(INK, 0)])
	dot.gradient = g
	for n: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(n, "HSlider", dot)
	return t


func _button(text: String, act: Callable, toggle: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.toggle_mode = toggle
	b.pressed.connect(act)
	return b


func _build_status() -> void:
	var p: PanelContainer = PanelContainer.new()
	p.name = "Status"
	p.position = Vector2(12, 12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status = Label.new()
	p.add_child(_status)
	_root.add_child(p)


func _build_bar() -> void:
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var row: HFlowContainer = HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_bar.add_child(row)
	_go = _button("В путь", _main.toggle_go)
	_go.add_theme_font_override("font", _display)
	_go.add_theme_font_size_override("font_size", 20)
	_go.custom_minimum_size.x = 150
	row.add_child(_go)
	_fast = _button("×3", func() -> void: _main.fast = not _main.fast, true)
	_fast.tooltip_text = "Идти втрое быстрее"
	row.add_child(_fast)
	for v: Dictionary in _main.region.vistas:
		var id: String = v["id"]
		var b: Button = _button(v["button"], func() -> void: _main.jump_to(id))
		b.tooltip_text = "Перенести отряд к этому месту"
		_jumps[id] = b
		row.add_child(b)
	_wide = _button("Весь край", _main.toggle_overview, true)
	row.add_child(_wide)
	var m: Button = _button("Ещё", func() -> void: _more.visible = not _more.visible, true)
	row.add_child(m)
	_root.add_child(_bar)


func _slider(from: float, to: float, step: float, value: float, act: Callable) -> HSlider:
	var s: HSlider = HSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(190, 34)
	s.value_changed.connect(act)
	return s


func _build_more() -> void:
	_more = PanelContainer.new()
	_more.visible = false
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_more.add_child(col)
	_hour_label = Label.new()
	col.add_child(_hour_label)
	_hour = _slider(5.0, 23.0, 0.05, 8.0, func(v: float) -> void: _main.set_hour(v))
	col.add_child(_hour)
	var l: Label = Label.new()
	l.text = "Размер героев"
	col.add_child(l)
	col.add_child(_slider(0.6, 1.8, 0.05, 1.0, func(v: float) -> void: _main.map.hero_size = v))
	var f: Button = _button("Туман войны", func() -> void:
		fog_on = not fog_on
		RenderingServer.global_shader_parameter_set("g_fog_on", 1.0 if fog_on else 0.0), true)
	f.button_pressed = true
	col.add_child(f)
	var s: Button = _button("Звук", func() -> void: _main.sound.toggle(), true)
	s.button_pressed = true
	col.add_child(s)
	_fps = Label.new()
	col.add_child(_fps)
	col.add_child(_button("Начать путь заново", func() -> void: _main.restart(true)))
	_root.add_child(_more)


## Что показать в каждом режиме.
func refresh() -> void:
	if _go == null:
		return
	var on_map: bool = _main.mode == _main.Mode.MAP
	_bar.visible = on_map
	if not on_map:
		_more.visible = false
	_status.get_parent().visible = on_map
	_back.visible = _main.mode == _main.Mode.SIDE or _main.mode == _main.Mode.GAZE
	_go.text = "Пройти ещё раз" if _main.walked >= _main.region.length else ("Остановиться" if _main.going else "В путь")
	_wide.set_pressed_no_signal(_main.overview)
	_fast.set_pressed_no_signal(_main.fast)


func _title_look() -> void:
	var a: float = 0.0
	if _main.mode == _main.Mode.GAZE:
		var v: Dictionary = _main.vista
		_title.text = v["title"]
		a = smoothstep(float(v["title_from"]), float(v["title_from"]) + 1.2, _main.vista_time) * (1.0 - smoothstep(float(v["title_to"]), float(v["title_to"]) + 0.9, _main.vista_time))
	elif _main.mode == _main.Mode.SIDE:
		_title.text = _main.vista["title"]
		a = smoothstep(1.8, 3.2, _main.vista_time) * (1.0 - smoothstep(6.6, 8.0, _main.vista_time))
	_title.modulate.a = a
	_title_line.modulate.a = a


func present(screen: Vector2, density: float) -> void:
	_frames += 1
	_bar.modulate.a = 1.0 if _frames > 3 else 0.0      # первые кадры кнопки ещё раскладываются
	_veil.size = screen
	_veil.visible = _main.veil > 0.002
	_veil_mat.set_shader_parameter("amount", _main.veil)
	_veil_mat.set_shader_parameter("aspect", screen.x / screen.y)
	var size: Vector2 = screen / density
	_root.scale = Vector2(density, density)
	_root.size = size
	_title_look()
	var fs: int = int(clampf(size.x * 0.075, 34.0, 76.0))
	if _title.get_theme_font_size("font_size") != fs or not _title.has_theme_font_size_override("font_size"):
		_title.add_theme_font_size_override("font_size", fs)
	_title.size = Vector2(size.x, fs * 1.3)
	_title.position = Vector2(0, size.y * (0.13 if _main.mode == _main.Mode.SIDE else 0.60))
	var tw: float = _display.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_title_line.size = Vector2(tw * 0.55, 1.5)
	_title_line.position = Vector2((size.x - tw * 0.55) * 0.5, _title.position.y + fs * 1.42)
	_bar.size = Vector2(minf(size.x - 16.0, 860.0), 0)
	_bar.position = Vector2((size.x - _bar.size.x) * 0.5, size.y - _bar.size.y - 14.0)
	_more.reset_size()
	_more.position = Vector2(size.x - _more.size.x - 12.0, maxf(12.0, _bar.position.y - _more.size.y - 10.0))
	_back.reset_size()
	_back.position = Vector2(size.x - _back.size.x - 12.0, 12.0)
	var h: float = _main.hour
	var clock: String = "%02d:%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)]
	_status.text = "%s\n%s" % [_main.region.data["title"], clock]
	if _more.visible and _frames % 20 == 0:
		_fps.text = "Кадров в секунду: %d" % Engine.get_frames_per_second() + (", чёткость %d%%" % int(_main.quality * 100.0) if _main.quality < 1.0 else "")
	_hour_label.text = "Время суток, " + clock
	if not _hour.has_focus() or _main.going:
		_hour.set_value_no_signal(h)
