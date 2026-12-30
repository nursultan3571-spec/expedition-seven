class_name CampPicture
extends SceneryView
## Привал во весь экран: костёр, шатёр, отряд у огня и местность дороги. Правил не знает, только показывает Camp.

const FOCUS_CAMP: Rect2 = Rect2(-400, -170, 800, 500)
const SEATS: Array[Vector2] = [Vector2(-150, 216), Vector2(158, 226), Vector2(-74, 292)]
const BEDS: Array[Vector2] = [Vector2(-196, 226), Vector2(176, 238), Vector2(-40, 304)]
const LIE_DOWN: float = 0.7      # отряд ложится не разом

var _people: Array[Sprite2D] = []
var _asleep: float = 0.0
var _open: float = 0.0


func _init(ground: String, heroes: Array[Hero], at_hour: float) -> void:
	super(Scenery.new(ground, ["camp"]), at_hour)
	for i: int in heroes.size():
		var seat: int = i
		_people.append(scenery.hero(heroes[i], SEATS[seat], SEATS[seat].x > 0.0, func(t: float) -> int:
			return LookSheet.LIE if _asleep > LIE_DOWN * (seat + 1) else LookSheet.SIT + int(t * 0.5 + seat * 0.7) % 2))
	modulate.a = 0.0


## area — свободное место между часами и карточкой, в точках интерфейса.
func present(camp: Camp, at_hour: float, area: Rect2, dt: float) -> void:
	hour = at_hour
	_asleep = _asleep + dt if camp.asleep else 0.0
	_open = minf(1.0, _open + dt / 0.5)
	modulate.a = smoothstep(0.0, 1.0, _open)
	scenery.fire_power = move_toward(scenery.fire_power, 0.45 if camp.asleep else 1.0, dt * 0.08)
	for i: int in _people.size():
		var down: bool = _asleep > LIE_DOWN * (i + 1)
		_people[i].position = BEDS[i] if down else SEATS[i]
	fit(FOCUS_CAMP, area)


## Картина закрыла карту целиком: карту можно не рисовать.
func is_full() -> bool:
	return _open >= 1.0
