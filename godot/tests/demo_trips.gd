extends SceneTree
## Сверка с HTML-демкой: повторяет записанные походы решение за решением и сравнивает отряд, записи и исход боёв.
## godot --headless --path . -s tests/demo_trips.gd [-- файл [сколько оценок опасности проверить]]
## Записи делает tools/demo/record_trips.js.

var _bad: int = 0
var _checked: int = 0
var _state: JourneyState


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var trips: Array = JSON.parse_string(FileAccess.get_file_as_string(a[0] if a.size() > 0 else "res://tests/data/demo_trips.json"))
	var forecasts: int = int(a[1]) if a.size() > 1 else 3
	var trip: JourneyData = JourneyData.load_journey("chapter_one")
	var ends: Dictionary = {}
	var spent: int = 0
	var asked: int = 0
	for t: Dictionary in trips:
		var logged: int = 0
		for i: int in (t["steps"] as Array).size():
			var q: Dictionary = t["steps"][i]
			var before: int = _bad
			if q.has("est") and asked < forecasts:
				asked += 1
				spent += _forecast(q)
			_do(q, t, trip)
			_compare(q["now"], logged)
			logged = _state.log.entries.size()
			if _bad > before:
				print("  поход %d, шаг %d: %s" % [int(t["seed"]), i, JSON.stringify(q["do"])])
				break
			# запись и загрузка посреди похода не должны ничего менять
			if i % 7 == 3 and _state.mode != JourneyState.Mode.DEAD:
				_state = JourneyState.from(trip, JSON.parse_string(JSON.stringify(_state.save(), "", false, true)))
				_state.loose.state = 1
		ends[JourneyState.Mode.keys()[_state.mode]] = ends.get(JourneyState.Mode.keys()[_state.mode], 0) + 1
	print("Походов ", trips.size(), ", исходы ", ends, ", сверено значений ", _checked, ", оценок опасности ", asked, " (в среднем %d мс)" % (spent / maxi(1, asked)))
	print("Итог: ", "совпадает с демкой" if _bad == 0 else "расхождений %d" % _bad)
	quit(mini(_bad, 1))


func _same(what: String, ours: Variant, demo: Variant) -> void:
	_checked += 1
	var ok: bool = absf(float(ours) - float(demo)) < 1e-6 if (ours is float or ours is int) and (demo is float or demo is int) else str(ours) == str(demo)
	if not ok:
		_bad += 1
		print("  НЕТ ", what, ": у нас ", ours, ", в демке ", demo)


func _forecast(q: Dictionary) -> int:
	var f: BattleForecast = BattleForecast.new(_state.party.heroes, _state.meetings.scenes[q["do"][1]]["fight"], _state.party.prep)
	var t: int = Time.get_ticks_msec()
	f.work()
	t = Time.get_ticks_msec() - t
	_same("доля побед", f.win_share(), q["est"][0])
	_same("доля гибели", float(f._deaths) / BattleForecast.RUNS, q["est"][1])
	_same("доля падений", float(f._falls) / BattleForecast.RUNS, q["est"][2])
	_same("опасность", f.level, int(q["est"][3]))
	return t


func _do(q: Dictionary, t: Dictionary, trip: JourneyData) -> void:
	var c: Array = q["do"]
	var s: JourneyState = _state
	match c[0]:
		"begin":
			var h: Hero = HeroBook.starters(int(t["seed"]))[int(c[1])]
			h.build = c[2]
			HeroBook.fix(h.kind, h.build)
			_state = JourneyState.begin(trip, h, int(t["seed"]))
		"go": s.go_on()
		"walk":
			var n: int = 0
			while s.mode == JourneyState.Mode.ROAD and s.meetings.pending.is_empty() and n < 90000:
				s.advance(0.1, t["speed"])
				n += 1
			_same("тиков в пути", n, int(c[1]))
		"take": s.take(c[1])
		"back": s.go_back()
		"walk_on": s.walk_on()
		"camp": s.make_camp(c[1])
		"evening": s.camp.choose_evening(int(c[1]), s)
		"prep": s.party.prep = c[1]
		"cure": s.camp.cure(s.party.heroes[int(c[1])], c[2], s)
		"talk": s.camp.talk(s.party.heroes[int(c[1])], s)
		"sleep":
			s.camp.lie_down()
			var n: int = 0
			while s.camp.asleep:
				if n == int(c[1]):
					s.get_up()
					break
				s.advance(0.1, 1.0)
				n += 1
		"leave": s.leave_camp()
		"buy": s.buy(int(c[1]))
		"hire": s.hire(s.meetings.recruits[s.meetings.pending["recruit"]][0])
		"replace": s.hire(s.meetings.recruits[s.meetings.pending["recruit"]][0], s.party.heroes[int(c[1])].id)
		"decline": s.decline(s.meetings.recruits[s.meetings.pending["recruit"]][0])
		"hire_at": s.hire(s.meetings.recruits[s.place][int(c[1])])
		"replace_at": s.hire(s.meetings.recruits[s.place][int(c[1])], s.party.heroes[int(c[2])].id)
		"lead": s.lead_by(s.party.heroes[int(c[1])].id)
		"decide":
			_same("вариант открыт", s.meetings.options(c[1], s).any(func(o: Dictionary) -> bool: return o["index"] == int(c[2]) and not o["poor"]), true)
			var r: Dictionary = s.decide(c[1], int(c[2]))
			_same("текст исхода", r["text"], q["text"])
			_same("метки", r["marks"].map(func(m: Array) -> String: return m[1]), q["chips"])
		"fight":
			var b: Battle = s.fight(c[1], int(c[3]))
			var n: int = 0
			while b.end == "":
				if n == int(c[4]):
					b.retreat()
				b.step(Battle.STEP)
				n += 1
			_same("исход боя", b.end, q["end"][0])
			_same("длина боя", b.time, q["end"][1])
			for i: int in b.units.size():
				for k: int in 3:
					_same("%s: %s" % [b.units[i].name, ["урон", "получено", "падений"][k]], [b.units[i].dealt, b.units[i].taken, b.units[i].falls][k], q["end"][2][i][k])
			var r: Dictionary = s.end_fight(b, c[1], int(c[2]))
			_same("отчёт", r["report"].lines, q["report"])
			if q.has("text"):
				_same("текст исхода", r["outcome"]["text"], q["text"])
		_: _same("команда", c[0], "?")


func _compare(q: Dictionary, logged: int) -> void:
	var s: JourneyState = _state
	var mode: String = {JourneyState.Mode.STOP: "stop", JourneyState.Mode.FORK: "fork", JourneyState.Mode.ROAD: "road", JourneyState.Mode.EVENING: "road", JourneyState.Mode.CAMP: "camp", JourneyState.Mode.END: "end", JourneyState.Mode.DEAD: "dead"}[s.mode]
	_same("режим", mode, q["mode"])
	_same("час", s.hour, q["t"])
	_same("случайность", (s.dice.state - Dice.STEP) & Dice.WORD, int(q["rng"]))
	for k: Array in [["казна", s.party.coin, "coin"], ["провизия", s.party.food, "food"], ["лекарства", s.party.med, "med"], ["начатая порция", s.party.eaten, "eat"], ["подготовка", s.party.prep, "prep"], ["развилок", s.forks, "forks"], ["привалов", s.nights, "camps"], ["боёв", s.meetings.fights, "fights"]]:
		_same(k[0], k[1], q[k[2]])
	_same("отряд", s.party.heroes.map(func(h: Hero) -> String: return h.name), (q["party"] as Array).map(func(h: Array) -> String: return h[0]))
	for i: int in mini(s.party.heroes.size(), (q["party"] as Array).size()):
		var h: Hero = s.party.heroes[i]
		var d: Array = q["party"][i]
		var b: Array = h.build.values()
		b.sort()
		_same("герой", [h.kind, h.people, h.sex, h.temper, ",".join(b)], d.slice(1, 6))
		_same("усталость " + h.name, h.fatigue, d[6])
		_same("настрой " + h.name, h.mood, d[7])
		_same("рана " + h.name, 0 if h.wound.is_empty() else int(h.wound["need"]) * 10 + int(h.wound["nights"]), int(d[8]))
		_same("разговоры " + h.name, h.talks, int(d[9]))
	_same("погибли, ушли, встречены", [s.party.dead.size(), s.party.left.size(), s.party.met.size()], (q["out"] as Array).map(func(v: float) -> int: return int(v)))
	var done: Array = s.meetings.done.keys().map(func(k: String) -> String: return "%s:%d" % [k, int(s.meetings.done[k])])
	done.sort()
	_same("пройденные сцены", " ".join(done).split(" ").size(), str(q["done"]).split(" ").size())
	_same("пройденные сцены", done.all(func(k: String) -> bool: return str(q["done"]).split(" ").has(k)), true)
	var fl: Array = s.log.flags.keys()
	_same("отметки", fl.all(func(k: String) -> bool: return str(q["fl"]).split(" ").has(k)) and fl.size() == str(q["fl"]).split(" ", false).size(), true)
	_same("открытия", s.log.finds, q["disc"])
	var fresh: Array = s.log.entries.slice(logged)
	_same("новых записей", fresh.size(), (q["log"] as Array).size())
	for i: int in mini(fresh.size(), (q["log"] as Array).size()):
		_same("запись", fresh[i]["title"] + "|" + fresh[i]["text"], str(q["log"][i][1]) + "|" + str(q["log"][i][2]))
		_same("час записи", fresh[i]["hour"], q["log"][i][0])
	if q.has("at"):
		_same("дорога", s.road, q["at"][0])
		_same("доля дороги", s.along, q["at"][1])
	elif q.has("node") and mode != "camp":
		_same("место", s.place, q["node"])
