class_name UiLook
extends RefCounted
## Общий вид кнопок, панелей и ползунков: чернила на пергаменте.

const INK: Color = Color(0.17, 0.10, 0.06)
const PAPER: Color = Color(0.94, 0.88, 0.74)
const GOLD: Color = Color(0.72, 0.46, 0.16)
const TEXT_FONT: String = "res://art/fonts/PT_Serif-Web-Regular.ttf"
const TITLE_FONT: String = "res://art/fonts/Kurale-Regular.ttf"


static func box(bg: Color, edge: Color, pad: float = 12.0) -> StyleBoxFlat:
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


static func theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = load(TEXT_FONT)
	t.default_font_size = 16
	t.set_stylebox("normal", "Button", box(Color(PAPER, 0.92), Color(INK, 0.35)))
	t.set_stylebox("hover", "Button", box(Color(1.0, 0.95, 0.83, 0.97), Color(INK, 0.6)))
	t.set_stylebox("pressed", "Button", box(Color(0.86, 0.75, 0.54, 0.97), Color(INK, 0.7)))
	t.set_stylebox("hover_pressed", "Button", box(Color(0.89, 0.78, 0.57, 0.97), Color(INK, 0.7)))
	t.set_stylebox("disabled", "Button", box(Color(PAPER, 0.45), Color(INK, 0.18)))
	t.set_color("font_disabled_color", "Button", Color(INK, 0.5))
	var focus: StyleBoxFlat = box(Color(0, 0, 0, 0), GOLD)
	focus.set_border_width_all(2)
	t.set_stylebox("focus", "Button", focus)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(Color(PAPER, 0.93), Color(INK, 0.35), 14.0))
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
	var rail: StyleBoxFlat = StyleBoxFlat.new()
	rail.bg_color = Color(INK, 0.10)
	rail.set_corner_radius_all(3)
	rail.content_margin_left = 3
	rail.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", rail)
	for n: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var bar: StyleBoxFlat = rail.duplicate()
		bar.bg_color = Color(INK, 0.35)
		t.set_stylebox(n, "VScrollBar", bar)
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


static func button(text: String, act: Callable, toggle: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.toggle_mode = toggle
	b.pressed.connect(act)
	return b
