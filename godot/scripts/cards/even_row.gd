class_name EvenRow
extends Container
## Кнопки и панели: сколько помещается в ряд, столько и встаёт. В ряду все одной высоты, неполный ряд растянут на всю ширину.

const GAP: float = 8.0

var most: int
var least: float                 # уже этого элемент не бывает

var _high: float = 0.0


func _init(across: int, narrowest: float) -> void:
	most = across
	least = narrowest
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_arrange()


func _get_minimum_size() -> Vector2:
	return Vector2(0, _high)


func _arrange() -> void:
	var all: Array[Node] = get_children()
	if all.is_empty():
		return
	var many: int = clampi(int((size.x + GAP) / (least + GAP)), 1, mini(most, all.size()))
	if many == 3 and all.size() == 4:
		many = 2
	var y: float = 0.0
	for from: int in range(0, all.size(), many):
		var row: Array[Node] = all.slice(from, from + many)
		var w: float = (size.x - GAP * (row.size() - 1)) / row.size()
		var h: float = 0.0
		for c: Control in row:
			c.size = Vector2(w, 0)
			h = maxf(h, c.get_combined_minimum_size().y)
		for i: int in row.size():
			fit_child_in_rect(row[i], Rect2(i * (w + GAP), y, w, h))
		y += h + GAP
	if absf(y - GAP - _high) > 0.5:
		_high = y - GAP
		update_minimum_size()
