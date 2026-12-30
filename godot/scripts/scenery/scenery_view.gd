class_name SceneryView
extends Control
## Лист с картиной: на карточке с неровным краем или во весь экран. Сначала виден рисунок пером, потом растекается краска.

const WET: float = 1.5           # за сколько секунд ложится краска
const FOCUS: Rect2 = Rect2(-525, -150, 1050, 436)     # что обязательно видно на карточке

var scenery: Scenery
var hour: float = 12.0
var torn: bool = false
var wet: float = 0.0

var _port: SubViewport = SubViewport.new()
var _sheet: TextureRect = TextureRect.new()
var _mat: ShaderMaterial = Scenery._material("scene_paper")
var _t: float = 0.0
var _placed: bool = false


func _init(picture: Scenery, at_hour: float, on_card: bool = false) -> void:
	scenery = picture
	hour = at_hour
	torn = on_card
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_port.disable_3d = true
	_port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_port.add_child(scenery)
	add_child(_port)
	_sheet.texture = _port.get_texture()
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.material = _mat
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	if torn:
		resized.connect(func() -> void: custom_minimum_size.y = roundf(size.x * (0.40 if size.x > 480.0 else 0.50)))


## Кадр картины. screen — в точках интерфейса, density — точек экрана в одной такой.
func place(horizon: float, k: float, mid: float) -> void:
	var d: float = _fit_port()
	scenery.place(Vector2(_port.size), horizon * d, k * d, mid * d)
	_placed = true


func fit(focus: Rect2, area: Rect2) -> void:
	var d: float = _fit_port()
	scenery.fit(Vector2(_port.size), focus, Rect2(area.position * d, area.size * d))
	_placed = true


func _fit_port() -> float:
	var d: float = clampf(get_global_transform().get_scale().x, 1.0, 2.5)
	var want: Vector2i = Vector2i((size * d).ceil()).max(Vector2i(8, 8))
	if _port.size != want:
		_port.size = want
	return d


func _process(dt: float) -> void:
	_t += dt
	wet = minf(1.0, wet + dt / WET)
	if torn or not _placed:
		fit(FOCUS, Rect2(Vector2.ZERO, size))
	_mat.set_shader_parameter("wet", smoothstep(0.0, 1.0, wet))
	_mat.set_shader_parameter("torn", 1.0 if torn else 0.0)
	_mat.set_shader_parameter("points", size)
	scenery.animate(_t, hour)
