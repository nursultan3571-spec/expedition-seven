class_name ColumnsBox
extends Container
## Раскладывает разделы по столбцам: каждый следующий туда, где короче. На узком экране столбец один.

const GAP: Vector2 = Vector2(26, 12)
const NARROWEST: float = 300.0

var most: int = 2

var _high: float = 0.0


func _init(columns: int = 2) -> void:
	most = columns
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_arrange()


func _get_minimum_size() -> Vector2:
	return Vector2(0, _high)


func _arrange() -> void:
	var many: int = clampi(int((size.x + GAP.x) / (NARROWEST + GAP.x)), 1, most)
	var w: float = (size.x - GAP.x * (many - 1)) / many
	var ends: PackedFloat32Array = []
	ends.resize(many)
	for c: Control in get_children():
		var best: int = 0
		for i: int in many:
			if ends[i] < ends[best] - 1.0:
				best = i
		# высота текста известна только после того, как задана ширина
		c.size = Vector2(w, 0)
		var h: float = c.get_combined_minimum_size().y
		fit_child_in_rect(c, Rect2(best * (w + GAP.x), ends[best], w, h))
		ends[best] += h + GAP.y
	var high: float = maxf(0.0, Array(ends).max() - GAP.y)
	if absf(high - _high) > 0.5:
		_high = high
		update_minimum_size()
