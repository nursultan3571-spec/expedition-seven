class_name VistaTitle
extends Control
## Имя особого места крупно поверх пейзажа, с тонкой чертой под ним.

var _label: Label = Label.new()
var _line: ColorRect = ColorRect.new()
var _font: Font = load("res://art/fonts/Kurale-Regular.ttf")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", _font)
	_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	_label.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.05, 0.75))
	_label.add_theme_constant_override("shadow_offset_x", 0)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_label.add_theme_constant_override("shadow_outline_size", 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.color = Color(1.0, 0.93, 0.78)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	add_child(_line)
	modulate.a = 0.0


## screen — экран в точках интерфейса, height — на какой его доле стоит имя.
func present(text: String, power: float, screen: Vector2, height: float) -> void:
	modulate.a = power
	visible = power > 0.001
	if not visible:
		return
	var fs: int = int(clampf(screen.x * 0.075, 34.0, 76.0))
	if _label.text != text or _label.get_theme_font_size("font_size") != fs:
		_label.text = text
		_label.add_theme_font_size_override("font_size", fs)
	_label.size = Vector2(screen.x, fs * 1.3)
	_label.position = Vector2(0, screen.y * height)
	var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_line.size = Vector2(tw * 0.55, 1.5)
	_line.position = Vector2((screen.x - tw * 0.55) * 0.5, _label.position.y + fs * 1.42)


## Когда видно имя в раскрытии: v — запись места.
static func power_at(v: Dictionary, t: float) -> float:
	return smoothstep(float(v["title_from"]), float(v["title_from"]) + 1.2, t) * (1.0 - smoothstep(float(v["title_to"]), float(v["title_to"]) + 0.9, t))
