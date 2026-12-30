class_name HeroFigure
extends Control
## Герой на карточке: стоит и дышит.

var _sheet: Texture2D
var _frame: int = -1
var _t: float = 0.0


func _init(hero: Hero, height: float = 120.0) -> void:
	_sheet = load(LookSheet.hero_path(hero))
	custom_minimum_size = Vector2(height * 0.72, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_t = hero.id % 7


func _process(dt: float) -> void:
	_t += dt
	var f: int = LookSheet.idle(_t)
	if f != _frame:
		_frame = f
		queue_redraw()


func _draw() -> void:
	# в клетке листа над героем есть запас для оружия, поэтому рисуем чуть крупнее и не по ширине рамки
	var k: float = size.y / (LookSheet.HERO_CELL * 0.86)
	draw_texture_rect_region(_sheet, Rect2(Vector2(size.x * 0.5 - LookSheet.HERO_CELL * 0.5 * k, size.y - LookSheet.HERO_CELL * 0.97 * k), Vector2.ONE * LookSheet.HERO_CELL * k), LookSheet.hero_cell(_frame))
