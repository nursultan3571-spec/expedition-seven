class_name LookSheet
extends RefCounted
## Листы фигурок из tools/heroes/looks.js: где какой кадр. Герои смотрят вправо, враги влево, ступни у нижнего края клетки.

const DENSITY: float = 1.5         # во столько раз листы крупнее, чем в HTML-демке
const HERO_CELL: float = 192.0 * DENSITY
const HERO_GRID: Vector2i = Vector2i(8, 3)   # строки: шаг, стойка, действия
const HERO_FOOT: float = 0.96
const HERO_UNIT: float = 2.1 * DENSITY       # точек листа в единице фигурки
const FOE_CELL: float = 288.0 * DENSITY
const FOE_GRID: Vector2i = Vector2i(4, 3)    # две строки стойки, строка удара
const FOE_FOOT: float = 0.94
const FOE_UNIT: float = 1.9 * DENSITY
const FOE_SCALE: float = 2.1 / 1.9           # во сколько раз враги на листе мельче героев
const BACK_GRID: Vector2i = Vector2i(6, 1)   # герой со спины, стойка
const BACK_DENSITY: float = 4.0 / 2.1

const WALK: int = 0
const STAND: int = 8
const SWING: int = 16            # 4 кадра, от начала удара
const SIT: int = 20              # 2 кадра
const LIE: int = 22
const FALLEN: int = 23


static func hero_path(h: Hero) -> String:
	return "res://art/looks/%s.webp" % h.look()


static func back_path(h: Hero) -> String:
	return "res://art/backs/%s.webp" % h.look()


static func foe_path(art: String) -> String:
	return "res://art/foes/%s.webp" % art


static func idle(t: float) -> int:
	return STAND + int(fposmod(t * 1.8 / TAU, 1.0) * 8.0) % 8


static func foe_idle(t: float, art: String) -> int:
	return int(fposmod(t * (6.0 if art == "bird" else 2.2) / TAU, 1.0) * 8.0) % 8


## left — сколько удара осталось, 1..0.
static func swing(left: float) -> int:
	return clampi(int((1.0 - left) * 4.0), 0, 3)


static func hero_cell(frame: int) -> Rect2:
	return Rect2(Vector2(frame % HERO_GRID.x, frame / HERO_GRID.x) * HERO_CELL, Vector2.ONE * HERO_CELL)


static func foe_cell(frame: int) -> Rect2:
	return Rect2(Vector2(frame % FOE_GRID.x, frame / FOE_GRID.x) * FOE_CELL, Vector2.ONE * FOE_CELL)
