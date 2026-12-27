extends SceneTree
## Снимает поход первой главы: godot --path . -s tests/shoot_chapter.gd -- <папка> <ширина>x<высота> имя:дороги[:параметр]...
## дороги — через запятую, на развилках берём те, что названы, иначе первую. Снимок в конце списка: последняя дорога пройдена на at.
## Встречи по пути пропускаются. Параметры: at=0..1 доля последней дороги (без at — следующая остановка или развилка), hour=,
## heroes=1..3, seed=, fork, pick= выбранная дорога, wide, camp, sleep, say, scene= сцена, fight= секунд боя, meet — кандидат на дороге,
## card= title|starters|menu|party|rules|log|shop|skills|heal|talks|evening|morning|recruit|outcome|after|lost (after — итог боя),
## scroll= прокрутка карточки, wait= лишних кадров, wet= сколько краски на картине, 0..1,
## vista=dive,1.5 | gaze,10 | rise,1 | map — раскрытие на этой секунде или карта после него; at — чуть раньше уступа.

const FOLDER: String = "user://test_shoot"

var game: Journey


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wh: PackedStringArray = args[1].split("x")
	root.size = Vector2i(int(wh[0]), int(wh[1]))
	game = load("res://scenes/journey.tscn").instantiate()
	game.hold = true
	game.saves_folder = FOLDER
	root.add_child(game)
	await process_frame
	for a: String in args.slice(2):
		var q: PackedStringArray = a.split(":")
		var opt: Dictionary = {}
		for o: String in q.slice(2):
			opt[o.get_slice("=", 0)] = o.get_slice("=", 1)
		_set_up(Array(q[1].split(",", false)), opt)
		if opt.has("vista"):
			await _vista(opt["vista"])
		else:
			await _frames(60, opt)
		for i: int in int(opt.get("wait", 0)):      # опасность считается по кадрам
			await process_frame
		for v: SceneryView in root.find_children("*", "SceneryView", true, false):
			v.wet = float(opt.get("wet", 1.0))
		if not opt.has("vista"):
			await _frames(2, opt)
		if opt.has("scroll"):
			game.ui.cards._scroll.scroll_vertical = int(opt["scroll"])
			await _frames(3, opt)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], q[0]])
		var s: JourneyState = game.session.state
		print(q[0], ": ", JourneyState.Mode.keys()[s.mode], " ", s.place, " ", s.road, " ", snappedf(s.along, 0.01), ", час ", snappedf(s.hour, 0.01), ", карточка ", game.deck.card.title if game.deck.card != null else "-")
	for f: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + "/" + f)
	quit()


func _set_up(way: Array, opt: Dictionary) -> void:
	var dice_seed: int = int(opt.get("seed", 7))
	game.session.begin(HeroBook.starters(dice_seed)[0], dice_seed)
	var s: JourneyState = game.session.state
	s.take_grant()
	s.loose.state = 5
	game.vista.seen = [] if opt.has("vista") else game.region.vistas.map(func(v: Dictionary) -> String: return v["id"])
	for i: int in int(opt.get("heroes", 1)) - 1:
		s.party.hire(s.meetings._recruit(s), "Проверка")
	game.speed = 10.0
	var at: float = float(opt.get("at", -1.0))
	if not way.is_empty():
		var last: String = way.back()
		while not (s.road == last and (s.along >= at if at >= 0.0 else s.mode != JourneyState.Mode.ROAD and s.mode != JourneyState.Mode.EVENING)):
			if s.mode == JourneyState.Mode.END:
				print("  до дороги ", last, " так не дойти: назовите дороги на всех развилках перед ней")
				break
			s.meetings.pending = {}
			match s.mode:
				JourneyState.Mode.STOP: s.go_on()
				JourneyState.Mode.EVENING: s.walk_on()
				JourneyState.Mode.FORK:
					var c: Array = s.trip.choices(s.place).filter(func(r: String) -> bool: return way.has(r))
					s.take(c[0] if not c.is_empty() else s.trip.choices(s.place)[0])
				_:
					game.deck.card = null
					game.advance(0.05)
	s.meetings.pending = {}
	game.speed = 1.0
	if opt.has("hour"):
		s.hour = floorf(s.hour / 24.0) * 24.0 + float(opt["hour"])
		s._ask_at = 1e9
	s._tired_ask_at = 1e9
	if opt.has("fork") and s.mode == JourneyState.Mode.STOP:
		s.go_on()
	if opt.has("pick"):
		game.session.choose(opt["pick"])
	if opt.has("camp") or opt.has("sleep"):
		if s.mode == JourneyState.Mode.ROAD:
			s.mode = JourneyState.Mode.EVENING
		s.make_camp(opt.get("camp", "") == "roof")
		s.camp.evening = ""
	if opt.has("scene"):
		s.meetings.pending = {"scene": opt["scene"]}
	if opt.has("meet"):
		s.meetings.recruits[s.road] = [s.meetings._recruit(s)]
		s.meetings.pending = {"recruit": s.road, "text": 0}
	if opt.has("sleep"):
		s.camp.lie_down()
		game._sit = 1.0
	game.deck.resume()
	if opt.has("fight"):
		var id: String = s.meetings.pending["scene"]
		var options: Array = s.meetings.scenes[id]["options"]
		game.session.fight(id, range(options.size()).filter(func(i: int) -> bool: return options[i].has("fight"))[0])
		game.deck.resume()
		for i: int in int(float(opt["fight"]) / 0.05):
			if game.stage != null:
				game.stage.advance(0.05)
	_open(str(opt.get("card", "")), opt)
	if opt.has("wide"):
		game.toggle_overview()


func _open(what: String, opt: Dictionary) -> void:
	var s: JourneyState = game.session.state
	var d: CardDeck = game.deck
	match what:
		"title": game.session.leave()
		"starters":
			game.session.leave()
			d.deal(HeroCards.starters(d, int(opt.get("seed", 7))))
		"menu": game.open_menu()
		"party": d.deal(HeroCards.party(d))
		"rules": d.deal(MenuCards.rules(d.resume))
		"log": d.deal(ChronicleCards.log(d))
		"shop": d.deal(RoadCards.shop(d))
		"skills": d.deal(CampCards.skills(d))
		"recruit": d.deal(HeroCards.recruit(d, s.meetings.recruits[s.place][0]))
		"outcome": d.deal(SceneCards.outcome(d, s.decide(s.meetings.pending["scene"], 0)))
		"evening":
			s.mode = JourneyState.Mode.EVENING
			d.resume()
		"heal": d.deal(CampCards.healing(d))
		"talks": d.deal(CampCards.talks(d))
		"morning": s.get_up()
		"after":
			for i: int in 6000:
				if game.stage == null:
					break
				game.stage.set_speed(4)
				game.stage.advance(0.05)
		"lost":
			s.party.bury(s.party.leader(), s.where())
			s.party.heroes.clear()
			s.mode = JourneyState.Mode.DEAD
			d.resume()


func _vista(at: String) -> void:
	var v: JourneyVista = game.vista
	for i: int in 400:                 # подойти и подготовить пейзаж
		if v.is_on():
			break
		game.advance(0.05)
		game.present()
		if i % 3 == 0:
			await process_frame
	var phase: String = at.get_slice(",", 0)
	var step: float = 0.05
	while v.is_on() and not (phase != "map" and v.show.phase == VistaShow.Phase[phase.to_upper()] and v.show.time >= float(at.get_slice(",", 1))):
		game.advance(step)
		if v.show != null and v.show.phase != VistaShow.Phase.GAZE:
			game.present()
	for i: int in 3:
		game.present()
		await process_frame
	if phase == "map":
		for i: int in 40:
			game.advance(0.05)
			game.present()
		await process_frame


func _frames(many: int, opt: Dictionary) -> void:
	for i: int in many:
		if game.session.state.mode != JourneyState.Mode.ROAD or opt.has("fight"):
			if not opt.has("fight") or game.stage == null:
				game.advance(0.05 if not opt.has("sleep") else 0.02)
		game._camera(0.1)
		if opt.has("say"):
			game.ui._say.text = "Каспар насвистывает что-то неприличное."
			game.ui._say_left = 2.5
		game.present()
		if i % 6 == 0 or i > many - 6:
			await process_frame
