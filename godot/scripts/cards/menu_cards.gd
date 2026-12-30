class_name MenuCards
extends RefCounted
## Заставка, меню, загрузка, правила пробы.


static func title(deck: CardDeck) -> Card:
	var game: Session = deck.session
	var c: Card = Card.new("Expedition Seven", "Северная окраина Союза народов. Вдали темнеют леса, над лугом поднимаются гуси. Дорога одна, пока вы не выбрали другую.")
	c.large = true
	var runs: int = int(game.records["runs"])
	if runs > 0:
		c.voice = "Походов закончено: %d. Пройдено дорог: %d из %d. Встречено событий: %d из %d." % [runs, game.records["roads"].size(), game.trip.roads.size(), game.records["scenes"].size(), game.state.meetings.scenes.size()]
	var slots: Array[Dictionary] = game.slots()
	if not slots.is_empty() and slots[0]["slot"] == "auto" and not slots[0]["ended"]:
		c.add("Продолжить поход", game.resume.bind("auto"), {"main": true, "note": slots[0]["about"]})
	c.add("Новый поход", func() -> void: deck.deal(HeroCards.starters(deck)), {"main": c.acts.is_empty()})
	if not slots.is_empty():
		c.add("Загрузить", func() -> void: deck.deal(load_list(deck, deck.resume)))
	c.add("Образцы рисунков", deck.samples_asked.emit, {"note": "Новый вид: встреча, привал, бой, Белый Старец"})
	return c.add("Правила и упрощения", func() -> void: deck.deal(rules(deck.resume)))


## extra — строители блоков от показа: громкость, кадры в секунду.
static func menu(deck: CardDeck, extra: Array[Callable] = []) -> Card:
	var game: Session = deck.session
	var back: Callable = func() -> void: deck.deal(menu(deck, extra))
	var c: Card = Card.new("Меню", "Поход записывается сам после каждого решения." if game.saves.lasting else "Хранилище недоступно. Поход живёт в памяти, пока открыта игра.")
	c.pairs = true
	c.blocks.append_array(extra)
	c.add("Вернуться в игру", deck.resume, {"main": true})
	if game.state.mode != JourneyState.Mode.DEAD:
		c.add("Сохранить", func() -> void:
			game.keep("manual")
			deck.deal(Card.new("Записано", game.about() + ".").add("Дальше", deck.resume, {"main": true})), {"note": "Отдельная запись, одна на всех"})
	c.add("Загрузить", func() -> void: deck.deal(load_list(deck, back)))
	c.add("Летопись", func() -> void: deck.deal(ChronicleCards.log(deck)))
	c.add("Правила и упрощения", func() -> void: deck.deal(rules(back)))
	return c.add("На заставку", game.leave, {"note": "Поход сохранится"})


static func load_list(deck: CardDeck, back: Callable) -> Card:
	var slots: Array[Dictionary] = deck.session.slots()
	var c: Card = Card.new("Загрузить поход", "Записей пока нет." if slots.is_empty() else "")
	for q: Dictionary in slots:
		c.add(q["name"], func() -> void:
			if not deck.session.resume(q["slot"]):
				deck.deal(Card.new("Запись не читается", "Она сделана другой версией игры или повреждена.").add("Назад", back, {"main": true})), {"note": q["about"]})
	return c.add("Назад", back, {"main": true})


static func rules(back: Callable) -> Card:
	var c: Card = Card.new("Правила и упрощения")
	c.wide = true
	c.block(func() -> Control: return CardParts.sections([["Правила главы", [
		"В отряде до трёх героев вместе с лидером. Найм бесплатный. Резерва нет.",
		"На развилке вы выбираете дорогу, а не место. Куда она выведет, узнаете в пути.",
		"Вернуться можно на одну развилку назад и только один раз для каждой. Встречи и награды не повторяются.",
		"Состав врагов в каждой встрече постоянный.",
		"После первого падения герой встаёт сам, с помощью товарища быстрее. После второго его нужно спасти, и до конца боя он уже не сражается. Победа спасает всех ещё живых.",
		"Обычный урон проходит сам. Ранение после падения снижает силу и здоровье до лечения.",
		"Порция провизии уходит на человека за сутки. В лагере до сна часы стоят.",
		"Цена решения написана на кнопке. «Есть риск» значит, что всё может обернуться хуже.",
		"Встречи зависят от усталости, времени суток и запаса еды. Часть мирных решений отзовётся в Пограничном стане и в Летописи.",
		"Выход из края необратим."]], ["Упрощения этой пробы", [
		"Лимит всегда три. Четвёртое место в следующем регионе не открывается, самих регионов нет.",
		"Автобой временный: нет уровней, снаряжения и управления приёмами.",
		"Один или двое бьют сильнее и получают меньше урона: так условно показана свобода манёвра.",
		"Опасность считается семьюдесятью быстрыми прогонами боя и потому приблизительна.",
		"Перчатка или кольцо у чародея клинка меняют только описание.",
		"Без еды герои устают и мрачнеют, но не умирают.",
		"Карта края временная: настоящий Союз народов будет другим.",
		"Ускорение дороги нужно для проверки, это не часть правил."]]]))
	return c.add("Закрыть", back, {"main": true})
