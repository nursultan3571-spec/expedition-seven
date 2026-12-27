class_name HeroCards
extends RefCounted
## Карточки с героями: выбор лидера, кандидат, отряд, преемник.


## Трое на выбор. Без dice_seed — новые каждый раз.
static func starters(deck: CardDeck, dice_seed: int = randi() % 1000000000) -> Card:
	return _starters(deck, HeroBook.starters(dice_seed), dice_seed)


static func _starters(deck: CardDeck, three: Array[Hero], dice_seed: int) -> Card:
	var c: Card = Card.new("Кто поведёт отряд?", "Палата предлагает троих. Остальные двое сегодня останутся здесь.")
	c.wide = true
	for h: Hero in three:
		c.panel(h, {"edit": true, "act": Card.make_act("Выбрать (%s)" % h.name, deck.session.begin.bind(h, dice_seed), {"main": true})})
	return c.add("На заставку", deck.resume)


## Кандидат в поселении или на дороге. При полном отряде — только явная замена.
static func recruit(deck: CardDeck, h: Hero, scene: Dictionary = {}) -> Card:
	var s: JourneyState = deck.session.state
	var full: bool = s.party.is_full()
	var c: Card = Card.new(scene.get("title", h.name), (str(scene["text"]) + " " if not scene.is_empty() else "") + ("В отряде уже трое. Чтобы взять кандидата, кто-то должен уйти насовсем." if full else "Платы не просит. Место в отряде есть."))
	c.panel(h, {"edit": true})
	if full:
		for p: Hero in s.party.heroes.slice(1):
			c.add("Заменить %s" % p.case_of("acc"), func() -> void: deck.deal(_sure(deck, h, p, scene)), {"bad": true, "note": "%s, %s. Уйдёт насовсем" % [p.title(), p.role().to_lower()]})
	else:
		c.add("Позвать в отряд", func() -> void:
			s.hire(h)
			deck.resume(), {"main": true})
	return c.add("Отказать", func() -> void:
		s.decline(h)
		deck.resume())


static func _sure(deck: CardDeck, h: Hero, out: Hero, scene: Dictionary) -> Card:
	var c: Card = Card.new("Заменить спутника?", "%s уйдёт и не вернётся. На %s место встанет %s." % [out.name, out.form("его", "её"), h.name])
	c.add("Да, %s идёт с нами" % h.name, func() -> void:
		deck.session.state.hire(h, out.id)
		deck.resume(), {"bad": true})
	return c.add("Нет, оставить как есть", func() -> void: deck.deal(recruit(deck, h, scene)), {"main": true})


static func party(deck: CardDeck) -> Card:
	var p: Party = deck.session.state.party
	var c: Card = Card.new("Отряд, %d из %d" % [p.heroes.size(), Party.MOST], "" if p.is_full() else "Есть место ещё для спутника. Идти можно и так.")
	c.wide = true
	for h: Hero in p.heroes:
		c.panel(h, {"stat": true, "tag": "Лидер" if h == p.leader() else ""})
	return c.add("Закрыть", deck.resume, {"main": true})


## Лидер погиб: грамоту берёт кто-то из выживших.
static func heir(deck: CardDeck) -> Card:
	var p: Party = deck.session.state.party
	var c: Card = Card.new("Кто поведёт дальше?", "%s больше не с вами. Грамоту Палаты должен взять кто-то из выживших." % p.dead.back()["name"])
	c.wide = true
	for h: Hero in p.heroes:
		c.panel(h, {"stat": true, "act": Card.make_act("Передать грамоту %s" % h.case_of("dat"), func() -> void:
			deck.session.state.lead_by(h.id)
			deck.resume(), {"main": true})})
	return c
