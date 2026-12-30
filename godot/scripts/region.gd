class_name Region
extends RefCounted
## Данные одного края: дороги, горы, лес, особые места. Всё читается из JSON, кода на регион нет.
## Формат 1 — участок с одной дорогой (перевал). Формат 2 — большой край: места, сеть дорог и земля,
## которую рисует игра; лес и холмы лежат рядом в файле <имя>_scatter.json.

var id: String
var format: int = 1
var data: Dictionary
var art: Dictionary
var art_dir: String
var size: Vector2
var fog_cell: float = 25.0
var trees: PackedFloat32Array = []      # подряд: x, y, номер вида, размер
var tree_kinds: PackedStringArray = []
var vistas: Array[Dictionary] = []
var path: RoadPath                      # формат 1: единственная дорога
var roads: Dictionary[String, RoadPath] = {}    # формат 2
var places: Dictionary[String, Vector2] = {}    # формат 2
var rivers: Array[RoadPath] = []                # формат 2

var road: PackedVector2Array:
	get: return path.points
var length: float:
	get: return path.length


static func load_region(region_id: String, art_id: String) -> Region:
	var r: Region = Region.new()
	r.id = region_id
	r.data = read_json("res://data/regions/%s.json" % region_id)
	r.art = read_json("res://data/regions/%s_art.json" % art_id)
	r.art_dir = "res://art/%s/" % art_id
	r.format = int(r.data.get("format", 1))
	r.size = v2(r.data["size"])
	r.fog_cell = float(r.data.get("fog_cell", 25.0))
	if r.format == 1:
		r._load_single()
	else:
		r._load_wide()
	return r


static func read_json(file: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	assert(d is Dictionary, "Не читается " + file)
	return d


static func v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _points(list: Array) -> PackedVector2Array:
	var p: PackedVector2Array = []
	for a: Array in list:
		p.append(v2(a))
	return p


func _load_single() -> void:
	path = RoadPath.new(_points(data["road"]))
	for t: Array in data["trees"]:
		if not tree_kinds.has(t[2]):
			tree_kinds.append(t[2])
		trees.append_array([float(t[0]), float(t[1]), float(tree_kinds.find(t[2])), float(t[3])])
	for v: Dictionary in data["vistas"]:
		var q: Dictionary = v.duplicate()
		q["s"] = s_at_y(float(v.get("from_y", v.get("at_y", 0))))
		q["s_end"] = s_at_y(float(v.get("to_y", v.get("at_y", 0))))
		vistas.append(q)


func _load_wide() -> void:
	for k: String in data["places"]:
		places[k] = Vector2(data["places"][k]["x"], data["places"][k]["y"])
	for k: String in data["roads"]:
		var e: Dictionary = data["roads"][k]
		var p: PackedVector2Array = [places[e["from"]]]
		p.append_array(_points(e["via"]))
		p.append(places[e["to"]])
		roads[k] = RoadPath.new(p)
	for w: Dictionary in data["rivers"]:
		rivers.append(RoadPath.new(_points(w["points"])))
	var s: Dictionary = read_json("res://data/regions/%s_scatter.json" % id)
	tree_kinds = PackedStringArray(s["kinds"])
	trees = PackedFloat32Array(s["trees"])
	for i: int in range(3, trees.size(), 4):
		trees[i] *= 0.01
	(data["massifs"] as Array).append_array(s["massifs"])
	for v: Dictionary in data["vistas"]:
		vistas.append(v)
		for road_id: String in v["roads"]:
			_clear(ledge(v, road_id), v2(v["clear"]))


## Место на дороге, где раскрывается особое место v.
func ledge(v: Dictionary, road_id: String) -> Vector2:
	return roads[road_id].pos_at(float(v["roads"][road_id]) * roads[road_id].length)


## Убирает лес и мелкие холмы вокруг точки: перед раскрытием на карте остаётся одна земля.
func _clear(at: Vector2, half: Vector2) -> void:
	var left: PackedFloat32Array = []
	for i: int in range(0, trees.size(), 4):
		if absf(trees[i] - at.x) > half.x or absf(trees[i + 1] - at.y - 30.0) > half.y:
			left.append_array(trees.slice(i, i + 4))
	trees = left
	data["massifs"] = (data["massifs"] as Array).filter(func(m: Dictionary) -> bool:
		return float(m["height"]) > 130.0 or absf(float(m["x"]) - at.x) > half.x + 90.0 or absf(float(m["y"]) - at.y - 60.0) > half.y + 60.0)


## Рисунок края. Общие с другим краем рисунки перечислены в art["shared"]: имя → папка.
func tex(folder: String, tex_name: String) -> Texture2D:
	return load(tex_path(folder, tex_name))


func tex_path(folder: String, tex_name: String) -> String:
	var shared: Dictionary = art.get("shared", {})
	var dir: String = "res://art/%s/" % shared[tex_name] if shared.has(tex_name) else art_dir
	return dir + folder + "/" + tex_name + ".webp"


func pos_at(s: float) -> Vector2:
	return path.pos_at(s)


func dir_at(s: float) -> Vector2:
	return path.dir_at(s)


func s_at_y(y: float) -> float:
	return path.s_at_y(y)


## Высота места над долиной: от неё зависит, как далеко видно. У перевала высота зависит только от y.
func elevation(p: Vector2) -> float:
	var e: Dictionary = data["elevation"]
	var h: float = float(e["base"])
	for b: Dictionary in e["bumps"]:
		var d: Vector2 = Vector2(p.x - float(b["x"]) if b.has("x") else 0.0, p.y - float(b["y"])) / float(b["radius"])
		h += float(b["height"]) * exp(-d.length_squared())
	return h


## Свободное место для лагеря рядом с точкой: дальше от построек, деревьев, дорог, воды, гор и надписей.
func free_spot(near: Vector2) -> Vector2:
	var best: Vector2 = near + Vector2(80, 6)
	var most: float = -INF
	for a: int in 12:
		for d: float in [85.0, 125.0, 170.0]:
			var at: Vector2 = near + Vector2.from_angle(a * TAU / 12.0) * d * Vector2(1.0, 0.8)
			var worth: float = minf(95.0, room_at(at)) - d * 0.12
			if worth > most:
				most = worth
				best = at
	return best


## Сколько свободного места вокруг точки. На воде, под горой и на надписи — ноль или меньше.
func room_at(at: Vector2) -> float:
	var room: float = INF
	for q: Dictionary in data["props"]:
		if not q.get("flat", false):
			room = minf(room, at.distance_to(Vector2(q["x"], float(q["y"]) - 20.0)) - 90.0 * float(q["scale"]))
	for i: int in range(0, trees.size(), 4):
		if absf(trees[i] - at.x) < 95.0 and absf(trees[i + 1] - at.y) < 95.0:
			room = minf(room, at.distance_to(Vector2(trees[i], trees[i + 1])))
	for r: RoadPath in roads.values():
		room = minf(room, r.distance_to(at) * 1.2)
	for i: int in rivers.size():
		room = minf(room, rivers[i].distance_to(at) - 32.0 * float(data["rivers"][i]["width"]) - 60.0)
	for l: Array in data["lakes"]:
		room = minf(room, (((at - Vector2(l[0], l[1])) / Vector2(l[2], l[3])).length() - 1.0) * float(l[3]) - 50.0)
	for m: Dictionary in data["massifs"]:
		var pic: Array = art["sizes"][m["id"]]
		var k: float = float(m.get("scale", 1.0))
		if absf(at.x - float(m["x"])) < float(pic[0]) * k * 0.5 + 40.0 and at.y > float(m["y"]) - float(pic[1]) * k and at.y < float(m["y"]) + 30.0:
			room = minf(room, 5.0)
	for l: Dictionary in data.get("labels", []):
		if absf(float(l["x"]) - at.x) < str(l["text"]).length() * float(l["size"]) * 0.27 + 50.0 and absf(float(l["y"]) - at.y) < 60.0:
			room = minf(room, 10.0)
	return room
