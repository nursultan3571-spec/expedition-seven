extends SceneTree
## Проходит главу, нажимая кнопки карточек, без карты: godot --headless --path . -s tests/play_cards.gd [-- походов [зерно]]
## Ищет тупики, повторные награды, четвёртого в отряде, расхождение после загрузки.

const FOLDER: String = "user://test_play"

var _bad: int = 0
var _dice: Dice
var _seen: Dictionary = {}       # заголовки карточек
var _pressed: Dictionary = {}
var _shown: Array[Control] = []


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, text: String) -> void:
	if not cond:
		_bad += 1
		print("  НЕТ ", text)


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var many: int = int(a[0]) if a.size() > 0 else 40
	var first: int = int(a[1]) if a.size() > 1 else 1
	var ends: Dictionary = {}
	for i: int in many:
		var e: String = _trip(first + i)
		ends[e] = int(ends.get(e, 0)) + 1
	print("Походов ", many, ": ", ends, ", разных карточек ", _seen.size(), ", нажато разных кнопок ", _pressed.size())
	print("Итог: ", "всё в порядке" if _bad == 0 else "ошибок %d" % _bad)
	for f: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + "/" + f)
	quit(mini(_bad, 1))


func _trip(number: int) -> String:
	_dice = Dice.new(number * 7919)
	var game: Session = Session.new("chapter_one", SaveStore.new(FOLDER))
	var deck: CardDeck = CardDeck.new()
	deck.setup(game)
	deck.dealt.connect(_build)
	deck.resume()
	_press(deck, "Новый поход")
	deck.deal(HeroCards.starters(deck, number))
	deck.press_index(_dice.index(3))
	game.state.loose.state = number
	var sizes: int = 0
	for step: int in 4000:
		var s: JourneyState = game.state
		sizes = maxi(sizes, s.party.heroes.size())
		if s.mode == JourneyState.Mode.END or s.mode == JourneyState.Mode.DEAD:
			break
		if game.battle != null:
			var runs: bool = _dice.roll() < .15
			for i: int in 6000:
				if runs and i == 60:
					game.battle.retreat()
				game.battle.step(Battle.STEP)
				if game.battle.end != "":
					break
			_ok(game.battle.end != "", "бой не кончается")
			deck.deal(SceneCards.after_fight(deck))
			continue
		if deck.card == null:
			_walk(deck)
			continue
		if deck.base and _dice.roll() < .06:
			_reload(deck)
			continue
		_any(deck)
	_ok(sizes <= Party.MOST, "в отряде было больше трёх")
	_ok(game.state.mode == JourneyState.Mode.END or game.state.mode == JourneyState.Mode.DEAD, "поход %d застрял: %s" % [number, deck.card.title if deck.card != null else "дорога"])
	var end: String = game.trip.places[game.state.place]["name"] if game.state.mode == JourneyState.Mode.END else "погибли"
	for n: Control in _shown:
		n.free()
	_shown.clear()
	deck.free()
	return end


func _walk(deck: CardDeck) -> void:
	for i: int in 4000:
		if deck.card != null:
			return
		var asleep: bool = deck.session.state.camp != null and deck.session.state.camp.asleep
		if asleep and _dice.roll() < .002:
			deck.session.state.get_up()
			return
		deck.session.state.advance(0.1, 10.0)
	_ok(false, "дорога не кончается")


## Строим всё, что показала бы карточка: ошибка в блоке видна и без экрана.
func _build(c: Card) -> void:
	for n: Control in _shown:
		n.free()
	_shown.clear()
	if c == null:
		return
	_seen[c.title] = 1
	_ok(not c.title.is_empty() and not c.buttons().is_empty(), "пустая карточка " + c.title)
	_ok(c.buttons().any(func(b: Dictionary) -> bool: return not b["off"]), "из карточки нет выхода: " + c.title)
	for t: String in [c.title, c.text, c.voice] + c.buttons().map(func(b: Dictionary) -> String: return str(b["text"]) + str(b["note"])):
		_ok(not (t.contains("%") and not t.contains("%:") and RegEx.create_from_string("%[sd]").search(t) != null) and not t.contains("$") and not t.contains("<") and not t.contains("|"), "сырой текст: " + t)
	for b: Callable in c.blocks:
		_shown.append(b.call())
	for p: Dictionary in c.panels:
		_shown.append(HeroPanel.new(p, false, false))


func _press(deck: CardDeck, text: String) -> void:
	_pressed[text] = 1
	_ok(deck.press(text), "нет кнопки «%s» в «%s»" % [text, deck.card.title if deck.card != null else "-"])


func _any(deck: CardDeck) -> void:
	var open: Array = deck.card.buttons().filter(func(b: Dictionary) -> bool: return not b["off"])
	var main: Array = open.filter(func(b: Dictionary) -> bool: return b["main"])
	var b: Dictionary = main[0] if not main.is_empty() and _dice.roll() < .45 else open[_dice.index(open.size())]
	if str(b["text"]).begins_with("На заставку") or str(b["text"]).begins_with("Скопировать"):
		return
	_pressed[b["text"]] = 1
	var s: JourneyState = deck.session.state
	var had: int = s.meetings.done.size()
	(b["do"] as Callable).call()
	_ok(s.meetings.done.size() - had <= 1, "за одно нажатие решено две сцены")


## Загрузка не меняет ни отряд, ни то, что уже решено, и показывает ту же карточку.
func _reload(deck: CardDeck) -> void:
	deck.session.keep("auto")
	var before: Dictionary = _plain(deck.session.state.save())
	var title: String = deck.card.title
	_ok(deck.session.resume("auto"), "запись не загрузилась")
	var after: Dictionary = _plain(deck.session.state.save())
	for k: String in before:
		_ok(before[k] == after[k], "после загрузки другое %s: %s вместо %s" % [k, after[k], before[k]])
	_ok(deck.card != null and deck.card.title == title, "после загрузки другая карточка: %s вместо %s" % [deck.card.title if deck.card != null else "дорога", title])


## Как после чтения с диска: все числа одного вида.
static func _plain(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d, "", true, true))
