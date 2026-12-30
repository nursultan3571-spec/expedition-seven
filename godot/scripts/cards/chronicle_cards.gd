class_name ChronicleCards
extends RefCounted
## Летопись: запись по дням в пути и итог главы у границы.


static func log(deck: CardDeck) -> Card:
	var c: Card = Card.new("Летопись")
	c.wide = true
	c.block(func() -> Control: return CardParts.log_text(deck.session.state.log.entries))
	return c.add("Закрыть", deck.resume, {"main": true})


static func ending(deck: CardDeck) -> Card:
	var game: Session = deck.session
	var s: JourneyState = game.state
	var c: Card = Card.new("Летопись первой главы", "Отряд ушёл в %s. Назад по этой дороге Палата никого не ждёт." % s.trip.places[s.place]["name"])
	c.wide = true
	c.block(func() -> Control: return CardParts.facts([
		[s.day(), Words.plural(s.day(), "день", "дня", "дней") + " в пути"], [s.forks, Words.plural(s.forks, "развилка", "развилки", "развилок")],
		[s.meetings.done.size(), "событий из %d" % s.meetings.scenes.size()], [s.meetings.fights, Words.plural(s.meetings.fights, "бой", "боя", "боёв")],
		[s.log.finds.size(), Words.plural(s.log.finds.size(), "открытие", "открытия", "открытий")]]))
	c.block(func() -> Control: return CardParts.sections(sections(s)))
	c.block(func() -> Control: return CardParts.folded("Полная запись по дням", CardParts.log_text.bind(s.log.entries)))
	c.pairs = true
	c.add("Повторить поход", func() -> void:
		game.leave()
		deck.deal(HeroCards.starters(deck)), {"main": true, "note": "Новые герои и встречи"})
	c.add("Посмотреть пройденный путь", deck.looked_around.emit, {"note": "Весь край с высоты"})
	c.add("Скопировать летопись", func() -> void: DisplayServer.clipboard_set(plain(s)), {"note": "Текстом, чтобы сохранить или отправить"})
	return c.add("На заставку", game.leave)


## Разделы итога: [заголовок, строки]. Пустые разделы не показываем.
static func sections(s: JourneyState) -> Array[Array]:
	var out: Array[Array] = []
	var who: Callable = func(d: Dictionary) -> String: return "%s, %s" % [d["name"], str(HeroBook.kind(d["kind"])["name"]).to_lower()]
	out.append(["Маршрут", [", ".join(s.route.map(func(r: String) -> String: return s.trip.roads[r]["name"])) + "."]])
	out.append(["Дошли", s.party.heroes.map(func(h: Hero) -> String: return "%s, %s%s" % [h.name, h.title().to_lower(), ", лидер" if h == s.party.leader() else ""])])
	out.append(["Погибли", s.party.dead.map(func(d: Dictionary) -> String: return "%s. День %d, %s" % [who.call(d), Words.day(d["hour"]), d["where"]]) if not s.party.dead.is_empty() else ["Погибших нет"]])
	out.append(["Ушли своей дорогой", s.party.left.map(func(d: Dictionary) -> String: return "%s. День %d" % [who.call(d), Words.day(d["hour"])])])
	out.append(["Открытия", s.log.finds if not s.log.finds.is_empty() else ["В этот раз без открытий"]])
	if s.log.has("letW") or s.log.has("letE"):
		out.append(["Письмо из почтовой сумки", ["Доставлено адресату." if s.log.has(s.trip.places[s.place]["letter"]) else "Осталось без адресата: дорога увела в другую сторону."]])
	out.append(["Что изменилось после вас", s.log.aftermath(s.meetings.rules["aftermath"])])
	var unseen: Array = []
	for p: String in s.seen:
		if not s.trip.is_last_fork(p):
			for r: String in s.trip.choices(p):
				if not s.route.has(r):
					unseen.append("%s. %s" % [s.trip.roads[r]["name"], s.trip.roads[r]["see"]])
	out.append(["Дороги, которыми вы не пошли", unseen if not unseen.is_empty() else ["Все встреченные развилки пройдены"]])
	out.append(["С другими спутниками", s.meetings.missed.keys().slice(0, 5).map(func(id: String) -> String:
		return "%s: был бы ещё вариант с героем %s" % [s.meetings.scenes[id]["title"], " или ".join((s.meetings.missed[id] as Array).map(func(k: String) -> String: return "«%s»" % HeroBook.kind(k)["name"]))])])
	return out.filter(func(q: Array) -> bool: return not (q[1] as Array).is_empty())


static func plain(s: JourneyState) -> String:
	var t: PackedStringArray = ["Expedition Seven, первая глава", "Выход: %s. Дней: %d" % [s.trip.places[s.place]["name"], s.day()]]
	for q: Array in sections(s).slice(0, -1):
		t.append("%s: %s" % [q[0], "; ".join(q[1])])
	for e: Dictionary in s.log.entries:
		t.append("День %d, %s. %s. %s" % [Words.day(e["hour"]), Words.clock(e["hour"]), e["title"], e["text"]])
	return "\n".join(t)
