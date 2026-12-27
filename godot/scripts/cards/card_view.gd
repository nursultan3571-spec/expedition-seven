class_name CardView
extends Control
## Рисует карточку внизу экрана. Что в ней написано, решают файлы рядом.
## Новая карточка раскладывается невидимой, прежняя держится до готовности, поэтому смена не мигает.

signal clicked

const WIDE: float = 960.0
const NORMAL: float = 620.0
const TALLEST: float = 0.74      # доля экрана по высоте
const TALLEST_WIDE: float = 0.95
const SETTLE: int = 3            # кадры, за которые текст раскладывается по ширине

var card: Card

var _sheet: PanelContainer
var _old: PanelContainer         # прежняя карточка, пока новая не готова
var _scroll: ScrollContainer
var _body: VBoxContainer
var _settling: int = 0
var _covered: float = 0.0
var _size: Vector2 = Vector2(1280, 760)
var _narrow: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func deal(c: Card) -> void:
	# выбор дороги перерисовывает ту же карточку: прокрутку сохраняем
	var keep: int = _scroll.scroll_vertical if c != null and card != null and c.title == card.title else 0
	card = c
	if _old == null and _settling == 0 and c != null and _sheet != null:
		_old = _sheet
		_old.add_child(Control.new())      # щит: по уходящей карточке нажать нельзя
	elif _sheet != null:
		_sheet.queue_free()
	_sheet = null
	_settling = 0
	if c == null:
		_drop_old()
		_covered = 0.0
		return
	_settling = SETTLE
	_sheet = PanelContainer.new()
	_sheet.modulate.a = 0.0
	add_child(_sheet)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(_scroll)
	_body = CardParts.column(10)
	_scroll.add_child(_body)
	_fill(c)
	_scroll.set_deferred("scroll_vertical", keep)


func _drop_old() -> void:
	if _old != null:
		_old.queue_free()
		_old = null


func _fill(c: Card) -> void:
	if c.picture.is_valid():
		_body.add_child(c.picture.call())
	_body.add_child(CardParts.line(c.title, 42 if c.large else 25, true))
	if c.text != "":
		_body.add_child(CardParts.line(c.text))
	if c.voice != "":
		var v: Label = CardParts.line(c.voice, 16, true)
		v.add_theme_color_override("font_color", UiLook.GOLD.darkened(0.45))
		_body.add_child(v)
	for b: Callable in c.blocks:
		_body.add_child(b.call())
	if not c.roads.is_empty():
		_body.add_child(_row(c.roads.map(func(a: Dictionary) -> Control: return _button(a, 18)), 3, 230.0))
	if not c.panels.is_empty():
		_body.add_child(_row(c.panels.map(_panel), 3, 270.0))
	if not c.acts.is_empty():
		_body.add_child(_row(c.acts.map(func(a: Dictionary) -> Control: return _button(a)), _across(c), 200.0 if c.pairs else 150.0))


## Сколько кнопок ставить в ряд: короткие без подписей можно теснее.
func _across(c: Card) -> int:
	if c.pairs:
		return 2
	var short: bool = c.acts.all(func(a: Dictionary) -> bool: return a["note"] == "" and str(a["text"]).length() < 26)
	return 4 if short else (3 if c.wide else 1)


func _row(items: Array, most: int, least: float) -> Control:
	var g: EvenRow = EvenRow.new(most, least)
	for i: Control in items:
		g.add_child(i)
	return g


func _button(a: Dictionary, title_size: int = 17) -> Control:
	var b: CardButton = CardButton.new(a, title_size)
	b.used.connect(clicked.emit)
	return b


func _panel(spec: Dictionary) -> Control:
	var p: HeroPanel = HeroPanel.new(spec, _size.x < 1000.0, _narrow)
	p.rebuilt.connect(clicked.emit)
	return p


## Высота, занятая карточкой снизу, вместе с отступом. Пока новая раскладывается — от прежней.
func covered() -> float:
	return _covered if visible else 0.0


## Карточка достаёт до верхних y точек экрана.
func reaches(y: float) -> bool:
	return visible and _covered > 0.0 and _size.y - _covered < y


func place(screen: Vector2) -> void:
	_size = screen
	size = screen
	if _narrow != (screen.x < 640.0):
		_narrow = screen.x < 640.0
		deal(card)
	if _sheet == null:
		return
	var w: float = minf(screen.x - 16.0, WIDE if card.wide else NORMAL)
	var tall: bool = card.roads.is_empty() and (card.wide or not card.panels.is_empty())
	_body.custom_minimum_size.x = w - 30.0
	_scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, screen.y * (TALLEST_WIDE if tall else TALLEST) - 24.0)
	_sheet.size = Vector2(w, 0)
	_sheet.position = Vector2((screen.x - w) * 0.5, screen.y - _sheet.size.y - 12.0)
	if _settling > 0:
		_settling -= 1
		if _settling > 0:
			return
		_drop_old()
		_sheet.modulate.a = 1.0
	_covered = _sheet.size.y + 14.0
