class_name MapFigure
extends RefCounted
## Фигурка на карте: рисунок, тень по солнцу и просвет, когда её закрыло горой или елью. Создаёт MapView.figure().

const PX: float = 41.3 / 168.0   # точек карты в одной точке листа, dense — во сколько раз лист плотнее

var pos: Vector2
var visible: bool = true:
	set(v):
		visible = v
		for s: Sprite2D in _parts:
			s.visible = v

var _parts: Array[Sprite2D] = []
var _cols: int
var _px: float


func _init(sheet: Texture2D, grid: Vector2i, foot: float, dense: float, parts: Array[Sprite2D]) -> void:
	_px = PX / dense
	_cols = grid.x
	_parts = parts
	var cell: Vector2 = sheet.get_size() / Vector2(grid)
	for s: Sprite2D in parts:
		s.texture = sheet
		s.hframes = grid.x
		s.vframes = grid.y
		s.centered = false
		s.offset = Vector2(-cell.x * 0.5, -cell.y * foot)


func pose(at: Vector2, frame: int, flip: bool, size: float = 1.0) -> void:
	pos = at
	for s: Sprite2D in _parts:
		s.position = at
		s.scale = Vector2.ONE * _px * size
		s.flip_h = flip
		s.frame = frame


## Кадр строки row по фазе движения.
func phase_frame(row: int, phase: float) -> int:
	return row * _cols + int(fposmod(phase / TAU, 1.0) * _cols) % _cols


func remove() -> void:
	for s: Sprite2D in _parts:
		s.queue_free()
	_parts.clear()
