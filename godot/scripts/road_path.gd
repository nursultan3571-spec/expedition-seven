class_name RoadPath
extends RefCounted
## Дорога: плавная кривая через точки и расстояние по ней.

var points: PackedVector2Array = []
var length: float = 0.0

var _at: PackedFloat32Array = []


func _init(through: PackedVector2Array) -> void:
	var n: int = through.size()
	for i: int in n - 1:
		for k: int in 16:
			points.append(through[i].cubic_interpolate(through[i + 1], through[maxi(i - 1, 0)], through[mini(i + 2, n - 1)], k / 16.0))
	points.append(through[-1])
	_at.append(0.0)
	for i: int in range(1, points.size()):
		_at.append(_at[i - 1] + points[i].distance_to(points[i - 1]))
	length = _at[-1]


func _seg(s: float) -> int:
	return clampi(_at.bsearch(clampf(s, 0.0, length)), 1, points.size() - 1)


func pos_at(s: float) -> Vector2:
	var i: int = _seg(s)
	return points[i - 1].lerp(points[i], clampf((s - _at[i - 1]) / maxf(0.001, _at[i] - _at[i - 1]), 0.0, 1.0))


func dir_at(s: float) -> Vector2:
	var i: int = _seg(s)
	return (points[i] - points[i - 1]).normalized()


func s_at_y(y: float) -> float:
	for i: int in points.size():
		if points[i].y < y:
			return _at[i]
	return length


## Ближайшая к точке длина по дороге, не дальше reach от начала.
func distance_to(p: Vector2, reach: float = INF) -> float:
	var best: float = INF
	for i: int in points.size():
		if _at[i] > reach:
			break
		best = minf(best, points[i].distance_to(p))
	return best
