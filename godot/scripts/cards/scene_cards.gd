class_name SceneCards
extends RefCounted
## Карточки встреч: сцена, исход, отчёт о бое, гибель отряда.


static func scene(deck: CardDeck, id: String) -> Card:
	var s: JourneyState = deck.session.state
	var e: Dictionary = s.meetings.scenes[id]
	var c: Card = Card.new(e["title"], s.meetings.text_of(id, s))
	c.voice = s.meetings.voice_of(id, s)
	if Scenery.can_paint(e["props"]):
		c.picture = picture.bind(s, id)
	if e.has("fight"):
		c.block(func() -> Control: return DangerView.new(s.party, e["fight"]))
	for q: Dictionary in s.meetings.options(id, s):
		var o: Dictionary = q["option"]
		var i: int = q["index"]
		var notes: PackedStringArray = []
		for t: String in [o.get("note", ""), Encounters.price(o), "Не хватает запасов" if q["poor"] else ""]:
			if t != "":
				notes.append(t)
		c.add(o["text"], func() -> void:
			if o.has("fight"):
				deck.session.fight(id, i)
				deck.resume()
			else:
				deck.deal(outcome(deck, s.decide(id, i))),
			{"note": ". ".join(notes), "tag": (q["hero"] as Hero).name if q["hero"] != null else "", "off": q["poor"]})
	return c


## Картина встречи: местность, предметы, отряд и противники.
static func picture(s: JourneyState, id: String) -> Control:
	var e: Dictionary = s.meetings.scenes[id]
	var p: Scenery = Scenery.new(s.meetings.ground_of(id, s), e["props"])
	p.party(s.party.heroes)
	if e.has("fight"):
		p.group((Battle.data()["groups"][e["fight"]] as Array).map(func(f: String) -> String: return Battle.data()["foes"][f]["art"]))
	return SceneryView.new(p, s.hour_of_day(), true)


## r — то, что вернули JourneyState.decide или Session.fight_over.
static func outcome(deck: CardDeck, r: Dictionary) -> Card:
	var c: Card = Card.new(r["title"], r["text"])
	c.voice = r["says"]
	c.block(func() -> Control: return CardParts.chips(r["marks"]))
	return c.add("Продолжить путь" if deck.session.state.mode == JourneyState.Mode.ROAD else "Дальше", deck.resume, {"main": true})


## Бой досмотрен: сначала отчёт, за ним исход сцены.
static func after_fight(deck: CardDeck) -> Card:
	var o: Dictionary = deck.session.fight_over()
	if o.is_empty():
		return lost(deck)
	var r: BattleReport = deck.session.report
	var c: Card = Card.new(r.title, r.text)
	c.block(func() -> Control: return CardParts.battle(r))
	return c.add("Дальше", func() -> void: deck.deal(outcome(deck, o)), {"main": true})


## Никто не выжил.
static func lost(deck: CardDeck) -> Card:
	var game: Session = deck.session
	var c: Card = Card.new("Дорога кончилась здесь", "День %d. %s. Палата узнает об этом от следующих путников." % [game.state.day(), ", ".join(game.state.party.dead.map(func(d: Dictionary) -> String: return d["name"]))])
	if game.report != null:
		c.block(func() -> Control: return CardParts.battle(game.report))
	for q: Dictionary in game.slots():
		c.add("Загрузить %s" % q["whom"], game.resume.bind(q["slot"]), {"note": q["about"]})
	return c.add("Новая попытка", func() -> void:
		game.leave()
		deck.deal(HeroCards.starters(deck)), {"main": true})
