extends SceneTree
## Проверяет данные главы без картинки: godot --headless --path . -s tests/chapter_data.gd -- [имя главы]

var _bad: int = 0


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	_check(a[0] if a.size() > 0 else "chapter_one")
	print("Итог: ", "данные главы в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


func _need(ok: bool, text: String) -> void:
	if not ok:
		_bad += 1
		print("  НЕТ ", text)


func _check(id: String) -> void:
	var trip: JourneyData = JourneyData.load_journey(id)
	var r: Region = Region.load_region(trip.data["region"], trip.data["region"])
	_need(r.format == 2, "формат края 2")
	_need(is_zero_approx(fmod(r.size.x, r.fog_cell)) and is_zero_approx(fmod(r.size.y, r.fog_cell)), "размер края делится на клетку тумана без остатка")
	_need(trip.places.keys().all(func(k: String) -> bool: return r.places.has(k)) and r.places.size() == trip.places.size(), "у похода и карты одни и те же места")
	_need(trip.roads.keys().all(func(k: String) -> bool: return r.roads.has(k)) and r.roads.size() == trip.roads.size(), "у похода и карты одни и те же дороги")
	var frame: Rect2 = Rect2(Vector2.ZERO, r.size)
	var slow: float = INF
	var quick: float = 0.0
	for k: String in trip.roads:
		var e: Dictionary = trip.roads[k]
		var g: Dictionary = r.data["roads"][k]
		_need(e["from"] == g["from"] and e["to"] == g["to"], "дорога %s ведёт туда же, куда на карте" % k)
		_need(trip.data["whispers"].has(e["ground"]), "реплики для местности «%s»" % e["ground"])
		for p: Vector2 in r.roads[k].points:
			if not frame.has_point(p):
				_need(false, "дорога %s внутри карты, точка %s" % [k, p])
				break
		var pace: float = r.roads[k].length / (float(e["hours"]) * trip.seconds_per_hour)
		slow = minf(slow, pace)
		quick = maxf(quick, pace)
	_need(slow >= 14.0 and quick <= 28.0, "шаг отряда ровный, сейчас %.1f–%.1f px/с" % [slow, quick])
	for k: String in trip.places:
		var p: Dictionary = trip.places[k]
		var out: Array = trip.choices(k) if not trip.choices(k).is_empty() else ([p["next"]] if p.has("next") else [])
		_need(trip.is_exit(k) == out.is_empty(), "из места %s есть дорога дальше" % k)
		for e: String in out:
			_need(trip.roads.has(e) and trip.roads[e]["from"] == k, "дорога %s начинается в %s" % [e, k])
			if out.size() > 1:
				_need(trip.roads[e].has("kind") and trip.roads[e].has("see"), "у дороги %s есть приметы для выбора" % e)
		if p["type"] == "stop":
			_need(p.has("text"), "описание места %s" % k)
	_people(trip)
	for t: String in ["land", "fields", "tile", "atlas"]:
		_need(ResourceLoader.exists(r.tex_path("map", t)), "картинка %s" % t)
	for m: Dictionary in r.data["massifs"]:
		_need(r.art["sizes"].has(m["id"]) and ResourceLoader.exists(r.tex_path("map", m["id"])) and ResourceLoader.exists(r.tex_path("sketch", m["id"])), "рисунок горы %s" % m["id"])
	for p: Dictionary in r.data["props"]:
		_need(r.art["atlas"]["rects"].has(p["id"]), "предмет %s в атласе" % p["id"])
	for k: String in r.tree_kinds:
		_need(r.art["atlas"]["rects"].has(k), "дерево %s в атласе" % k)
	var tight: PackedStringArray = []
	for k: String in r.roads:
		for i: int in range(0, 11):
			var at: Vector2 = r.roads[k].pos_at(r.roads[k].length * i / 10.0)
			if r.room_at(r.free_spot(at)) < 18.0:
				tight.append("%s %d%%" % [k, i * 10])
	_need(tight.size() < 12, "почти везде есть место для лагеря, тесно: " + ", ".join(tight))
	if not tight.is_empty():
		print("  тесно для лагеря: ", ", ".join(tight))
	print(trip.data["title"], ": мест ", trip.places.size(), ", дорог ", trip.roads.size(), ", гор и холмов ", r.data["massifs"].size(), ", деревьев ", r.trees.size() / 4, ", шаг %.1f–%.1f px/с" % [slow, quick])


## Герои, встречи и бои: у каждой ссылки есть то, на что она указывает.
func _people(trip: JourneyData) -> void:
	for s: int in 300:
		for h: Hero in HeroBook.starters(s):
			_need(ResourceLoader.exists(LookSheet.hero_path(h)), "фигурка %s" % h.look())
	var foes: Dictionary = Battle.data()["foes"]
	for k: String in foes:
		_need(ResourceLoader.exists(LookSheet.foe_path(foes[k]["art"])), "рисунок врага %s" % k)
	var all: Encounters = Encounters.new(trip.data["id"])
	for id: String in all.scenes:
		var e: Dictionary = all.scenes[id]
		_need(e.has("title") and not (e["options"] as Array).is_empty(), "у сцены %s есть заголовок и решения" % id)
		_need(not e.has("fight") or Battle.data()["groups"].has(e["fight"]), "отряд врагов сцены %s" % id)
	for k: String in (all.rules["slots"] as Dictionary).keys() + (all.rules["fights"] as Dictionary).keys():
		_need(trip.roads.has(k), "встречи назначены существующей дороге: %s" % k)
	for k: String in all.rules["fights"]:
		_need(all.scenes.has(all.rules["fights"][k]), "сцена боя на дороге %s" % k)
	print("  сцен ", all.scenes.size(), ", врагов ", foes.size())
