class_name CampCards
extends RefCounted
## Карточки привала: меню у костра, особый вечер, способности, лечение, разговоры, утро. Пока отряд не лёг, часы стоят.


static func current(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	if s.camp.asleep:
		return null              # сон показывает кнопка «Поднять отряд» под часами
	return evening(deck) if s.camp.evening != "" else menu(deck)


static func menu(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var hurt: int = s.party.heroes.filter(func(h: Hero) -> bool: return not h.wound.is_empty()).size()
	var rested: bool = s.camp.slept > 0.0
	var c: Card = Card.new("Ночлег под крышей" if s.camp.roof else "У костра")
	c.add("Отряд", func() -> void: deck.deal(HeroCards.party(deck)))
	c.add("Способности", func() -> void: deck.deal(skills(deck)))
	c.add("Лечение (%d)" % hurt if hurt > 0 else "Лечение", func() -> void: deck.deal(healing(deck)))
	c.add("Разговоры", func() -> void: deck.deal(talks(deck)))
	c.add("Летопись", func() -> void: deck.deal(ChronicleCards.log(deck)))
	c.add("Спать ещё" if rested else "Спать", func() -> void:
		s.camp.lie_down()
		deck.resume(), {"main": not rested})
	return c.add("В путь", s.leave_camp, {"main": rested})


static func evening(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var e: Dictionary = Camp.data()["evenings"][s.camp.evening]
	var c: Card = Card.new(e["title"], e["text"])
	for i: int in (e["options"] as Array).size():
		c.add(e["options"][i]["text"], func() -> void:
			var r: Dictionary = s.camp.choose_evening(i, s)
			s.checkpoint.emit("auto")
			deck.deal(_note(r, "Вернуться к огню", deck.resume)))
	return c


static func morning(deck: CardDeck, r: Dictionary) -> Card:
	return _note(r, "Дальше", deck.resume)


static func _note(r: Dictionary, button: String, then: Callable) -> Card:
	return Card.new(r["title"], r["text"]).block(func() -> Control: return CardParts.chips(r["marks"])).add(button, then, {"main": true})


static func skills(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var c: Card = Card.new("Способности", "Способности заданы билдом. Перед дорогой можно подготовиться к одному, ближайшему бою.")
	c.wide = true
	c.pairs = true
	c.block(func() -> Control: return CardParts.skills(s.party.heroes))
	var preps: Dictionary = Battle.data()["preps"]
	for k: String in preps:
		c.add(preps[k]["name"], func() -> void:
			s.party.prep = k
			s.checkpoint.emit("auto")
			deck.deal(skills(deck)), {"note": preps[k]["text"], "tag": "Готово" if s.party.prep == k else ""})
	return c.add("К костру", deck.resume, {"main": true})


static func healing(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var hurt: Array = s.party.heroes.filter(func(h: Hero) -> bool: return not h.wound.is_empty())
	var c: Card = Card.new("Лечение", "Серьёзных ран нет. Ушибы пройдут сами." if hurt.is_empty() else "Лекарств осталось: %d. Обычной ране хватает одного набора, тяжёлой нужно два. Без лечения рана затянется за три ночи." % s.party.med)
	var doc: Hero = Camp.healer(s)
	for h: Hero in hurt:
		var cure: Callable = func(by_healer: bool) -> void:
			s.camp.cure(h, by_healer, s)
			s.checkpoint.emit("auto")
			deck.deal(healing(deck))
		c.add("Перевязать %s" % h.case_of("acc"), cure.bind(false), {"off": s.party.med < 1, "note": "Рана тяжёлая, нужно два набора лекарств" if int(h.wound["need"]) > 1 else "Рана обычная, хватит одного набора лекарств"})
		if doc != null and not s.camp.cured:
			c.add("%s лечит %s" % [doc.name, "себя" if doc == h else h.case_of("acc")], cure.bind(true), {"note": "Без лекарств, один раз за привал"})
	return c.add("К костру", deck.resume, {"main": true})


static func talks(deck: CardDeck) -> Card:
	var s: JourneyState = deck.session.state
	var mates: Array[Hero] = s.party.heroes.slice(1)
	var c: Card = Card.new("Разговоры", "Говорить не с кем. Огонь слушает, но не отвечает." if mates.is_empty() else "Кто не спит, тот разговаривает.")
	for h: Hero in mates:
		var free: bool = s.camp.can_talk(h)
		c.add(h.name, func() -> void:
			var line: String = s.camp.talk(h, s)
			s.checkpoint.emit("auto")
			deck.deal(_note({"title": h.name, "text": line, "marks": [[true, "Настрой +8"]]}, "Дальше", func() -> void: deck.deal(talks(deck)))),
			{"off": not free, "note": h.temper_name() if free else ("Вы уже всё друг о друге знаете" if h.talks > 2 else "Сегодня уже поговорили")})
	return c.add("К костру", deck.resume, {"main": true})
