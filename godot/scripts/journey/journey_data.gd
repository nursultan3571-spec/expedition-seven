class_name JourneyData
extends RefCounted
## Ход главы из файла: места, дороги, часы пути, тексты. Где это на карте, знает Region с теми же именами.

var data: Dictionary
var places: Dictionary
var roads: Dictionary
var start: String
var start_hour: float
var seconds_per_hour: float


static func load_journey(id: String) -> JourneyData:
	var j: JourneyData = JourneyData.new()
	j.data = Region.read_json("res://data/journeys/%s.json" % id)
	j.places = j.data["places"]
	j.roads = j.data["roads"]
	j.start = j.data["start"]
	j.start_hour = float(j.data["start_hour"])
	j.seconds_per_hour = float(j.data["seconds_per_hour"])
	return j


## Дороги, из которых выбирают в этом месте. Пусто, если дорога дальше одна.
func choices(place: String) -> Array:
	return places[place].get("roads", [])


func is_exit(place: String) -> bool:
	return places[place]["type"] == "exit"


## Все дороги отсюда уводят из края: это последняя развилка.
func is_last_fork(place: String) -> bool:
	var c: Array = choices(place)
	return not c.is_empty() and c.all(func(r: String) -> bool: return is_exit(roads[r]["to"]))


static func hours_text(h: float) -> String:
	if not is_equal_approx(h, roundf(h)):
		return "%s часа" % str(snappedf(h, 0.1)).replace(".", ",")
	return "%d %s" % [int(h), plural(int(h), "час", "часа", "часов")]


static func plural(n: int, one: String, few: String, many: String) -> String:
	var a: int = n % 100
	var b: int = n % 10
	if a > 10 and a < 20:
		return many
	return one if b == 1 else (few if b > 1 and b < 5 else many)
