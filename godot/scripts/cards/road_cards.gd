class_name RoadCards
extends RefCounted
## Карточки дороги: остановка, лавка, развилка, вечер.


static func stop(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var p: Dictionary = s.trip.places[s.place]
	var c: Card = Card.new(p["name"], (s.note + "\n" if s.note != "" else "") + str(p["text"]))
	s.note = ""
	if p.has("grant") and not s.log.has("grant"):
		var g: Dictionary = p["grant"]
		return c.add("Принять грамоту и припасы", s.go_on, {"main": true, "note": "%s, %s провизии, лекарства: %d" % [Words.coins(g["coin"]), Words.portions(g["food"]), g["med"]]})
	c.pairs = true
	for q: Array in s.meetings.at_stop(s):
		c.add(q[1], s.meetings.open.bind({"scene": q[0]}), {"note": "Короткая сцена"})
	for h: Hero in s.meetings.recruits.get(s.place, []):
		c.add("%s, %s" % [h.name, h.title().to_lower()], func() -> void: deck.deal(HeroCards.recruit(deck, h)), {"note": "%s. %s идти с вами" % [h.people_name(), h.form("Готов", "Готова")]})
	if p.has("shop"):
		c.add("Лавка", func() -> void: deck.deal(shop(deck)), {"note": "Для вас всё вдвое дешевле" if s.is_friend_price() else "Провизия и лекарства"})
	if p.has("roof"):
		var price: int = s.roof_price()
		c.add("Ночлег под крышей", s.make_camp.bind(true), {"note": "%s, сон восстанавливает лучше" % (Words.coins(price) if price > 0 else "Бесплатно"), "off": s.party.coin < price})
	if s.can_camp():
		c.add("Лагерь у дороги", s.make_camp, {"note": "Бесплатно"})
	c.add("К последней развилке" if s.trip.is_last_fork(s.place) else "В путь", func() -> void:
		s.go_on()
		if s.mode == JourneyState.Mode.FORK:
			deck.resume(), {"main": true})
	_add_return(c, s)
	return c


static func _add_return(c: Card, s: JourneyState) -> void:
	if s.can_return():
		c.add("Вернуться на развилку", s.go_back, {"note": "%s. Встречи не повторятся" % s.trip.places[s.last_fork]["name"]})


static func shop(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var many: int = s.party.heroes.size()
	var c: Card = Card.new("Лавка", "В казне %s. Провизии %d, лекарств %d. Отряд съедает %s в сутки." % [Words.coins(s.party.coin), s.party.food, s.party.med, Words.count(many, "порцию", "порции", "порций")])
	c.pairs = true
	var goods: Array = s.trip.data["goods"]
	for i: int in goods.size():
		c.add(goods[i][3], func() -> void:
			s.buy(i)
			deck.deal(shop(deck)), {"note": Words.coins(s.price(i)), "off": s.party.coin < s.price(i)})
	return c.add("Назад", deck.resume, {"main": true})


static func fork(deck: CardDeck) -> Card:
	var game: Session = deck.session
	var s: JourneyState = game.state
	var last: bool = s.trip.is_last_fork(s.place)
	var c: Card = Card.new("Последняя развилка" if last else "Какой дорогой пойдём?", "Обе дороги уводят из края навсегда." if last else "")
	c.wide = true
	for id: String in s.trip.choices(s.place):
		var road: Dictionary = s.trip.roads[id]
		var notes: Dictionary = s.meetings.rules["map_notes"]
		var a: Dictionary = Card.make_act(road["name"], func() -> void:
			game.choose(id)
			deck.resume(), {"note": "%s, около %s%s" % [Words.capital(road["kind"]), JourneyData.hours_text(float(road["hours"])), ". Уже пройдена" if s.route.has(id) else ""]})
		a["see"] = road["see"]
		a["mark"] = "На карте отмечено: %s" % notes[id] if s.log.has("map") and notes.has(id) else ""
		a["on"] = game.chosen == id
		c.roads.append(a)
	var go: String = "Выберите дорогу" if game.chosen == "" else ("Выйти из края навсегда" if last else "В путь")
	c.add(go, func() -> void: s.take(game.chosen), {"main": true, "off": game.chosen == ""})
	if last:
		c.add("Вернуться в стан", func() -> void:
			s.stay()
			game.choose("")
			deck.resume())
	c.add("Разбить лагерь", s.make_camp)
	if not last:
		_add_return(c, s)
	return c


static func evening(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var dark: bool = s.night() > .3
	var c: Card = Card.new("Темнеет" if dark else "Ноги не идут", "Рядом сухое место под деревьями. До рассвета дорога никуда не денется." if dark else "Кто-то споткнулся на ровном месте. Второй раз за час.")
	c.add("Разбить лагерь", s.make_camp, {"main": true})
	return c.add("Идти дальше", func() -> void:
		s.walk_on()
		deck.resume(), {"note": "Ночью усталость растёт быстрее. Сейчас %d из 100" % roundi(s.party.fatigue())})
