class_name Region
extends RefCounted
## Данные одного нода: дорога, горы, лес, особые места. Всё читается из JSON, кода на регион нет.

var id: String
var data: Dictionary
var art: Dictionary
var art_dir: String
var size: Vector2
var road: PackedVector2Array = []
var road_len: PackedFloat32Array = []
var length: float = 0.0
var vistas: Array[Dictionary] = []


static func load_region(region_id: String, art_id: String) -> Region:
	var r: Region = Region.new()
	r.id = region_id
	r.data = _read("res://data/regions/%s.json" % region_id)
	r.art = _read("res://data/regions/%s_art.json" % art_id)
	r.art_dir = "res://art/%s/" % art_id
	r.size = v2(r.data["size"])
	r._build_road()
	for v: Dictionary in r.data["vistas"]:
		var q: Dictionary = v.duplicate()
		q["s"] = r.s_at_y(float(v.get("from_y", v.get("at_y", 0))))
		q["s_end"] = r.s_at_y(float(v.get("to_y", v.get("at_y", 0))))
		r.vistas.append(q)
	return r


static func _read(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(d is Dictionary, "Не читается " + path)
	return d


static func v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func tex(folder: String, tex_name: String) -> Texture2D:
	return load(art_dir + folder + "/" + tex_name + ".webp")


## Дорога — плавная кривая через точки, с длиной по ней.
func _build_road() -> void:
	var p: PackedVector2Array = []
	for a: Array in data["road"]:
		p.append(v2(a))
	for i: int in p.size() - 1:
		for k: int in 16:
			road.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], k / 16.0))
	road.append(p[-1])
	road_len.append(0.0)
	for i: int in range(1, road.size()):
		road_len.append(road_len[i - 1] + road[i].distance_to(road[i - 1]))
	length = road_len[-1]


func _seg(s: float) -> int:
	return clampi(road_len.bsearch(clampf(s, 0.0, length)), 1, road.size() - 1)


func pos_at(s: float) -> Vector2:
	var i: int = _seg(s)
	return road[i - 1].lerp(road[i], clampf((s - road_len[i - 1]) / maxf(0.001, road_len[i] - road_len[i - 1]), 0.0, 1.0))


func dir_at(s: float) -> Vector2:
	var i: int = _seg(s)
	return (road[i] - road[i - 1]).normalized()


func s_at_y(y: float) -> float:
	for i: int in road.size():
		if road[i].y < y:
			return road_len[i]
	return length


## Высота места над долиной: от неё зависит, как далеко видно.
func elevation(y: float) -> float:
	var e: Dictionary = data["elevation"]
	var h: float = float(e["base"])
	for b: Dictionary in e["bumps"]:
		h += float(b["height"]) * exp(-pow((y - float(b["y"])) / float(b["radius"]), 2.0))
	return h
