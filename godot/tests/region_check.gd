extends SceneTree
## Проверяет файл нода до запуска игры: godot --headless --path . -s tests/region_check.gd -- [id нода] [id картинок]

var _bad: int = 0


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	_check(a[0] if a.size() > 0 else "region_01_pass", a[1] if a.size() > 1 else "region_01")
	print("Итог: ", "данные нода в порядке" if _bad == 0 else "ошибок %d" % _bad)
	quit(_bad)


func _need(ok: bool, text: String) -> void:
	if not ok:
		_bad += 1
		print("  НЕТ ", text)


func _pic(r: Region, folder: String, id: String) -> void:
	_need(ResourceLoader.exists(r.art_dir + folder + "/" + id + ".webp"), "картинка %s/%s" % [folder, id])


func _check(id: String, art: String) -> void:
	var r: Region = Region.load_region(id, art)
	var frame: Rect2 = Rect2(Vector2.ZERO, r.size)
	for k: String in ["title", "start_hour", "start_at", "walk_speed", "hour_speed", "size", "road", "elevation", "massifs", "props", "trees", "labels", "mist", "smoke", "lamps", "clouds", "party", "vistas"]:
		_need(r.data.has(k), "раздел «%s»" % k)
	for p: Vector2 in r.road:
		_need(frame.has_point(p), "дорога внутри карты, точка %s" % p)
	for m: Dictionary in r.data["massifs"]:
		_pic(r, "map", m["id"])
		_pic(r, "sketch", m["id"])
		_need(float(m["depth"]) > 0.0 and float(m["height"]) > 0.0, "размеры горы %s" % m["id"])
	for p: Dictionary in r.data["props"]:
		_need(r.art["atlas"]["rects"].has(p["id"]), "предмет %s в атласе" % p["id"])
	for t: Array in r.data["trees"]:
		_need(t.size() == 4 and r.art["atlas"]["rects"].has(t[2]), "дерево %s" % str(t))
	for h: String in r.data["party"]:
		for s: String in ["", "_big"]:
			_need(ResourceLoader.exists("res://art/heroes/%s%s.webp" % [h, s]), "лист героя %s%s" % [h, s])
	var last: float = -1.0
	var ids: Array[String] = []
	for v: Dictionary in r.vistas:
		_need(not ids.has(v["id"]), "повтор особого места %s" % v["id"])
		ids.append(v["id"])
		_need(v["type"] in ["side", "gaze"], "вид раскрытия «%s»" % v["type"])
		_need(float(v["s"]) > last, "особые места идут по порядку дороги: %s" % v["id"])
		last = float(v["s_end"])
		_need(last < r.length, "место %s лежит на дороге" % v["id"])
		for l: Dictionary in v["layers"]:
			if l.has("tex"):
				_pic(r, "map" if l["kind"] == "cloud" or l.has("drift") else "vista", l["tex"])
		if v["type"] == "gaze":
			var t: float = -1.0
			for k: Dictionary in v["camera"]:
				_need(float(k["t"]) > t, "ключи камеры идут по времени, %s" % v["id"])
				t = float(k["t"])
			var q: Array = v["near"]["rect"]
			var at: Vector2 = r.pos_at(float(v["s"]))
			_need(Rect2(q[0], q[1], q[2], q[3]).grow(-150.0).has_point(at), "подробный кусок земли окружает отряд, %s" % v["id"])
	print(r.data["title"], ": дорога ", int(r.length), " px, гор ", r.data["massifs"].size(), ", деревьев ", r.data["trees"].size(), ", особых мест ", r.vistas.size())
