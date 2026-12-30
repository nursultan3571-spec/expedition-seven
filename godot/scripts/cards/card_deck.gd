class_name CardDeck
extends Node
## Решает, какая карточка сейчас на столе. Правил не знает: спрашивает Session, а тексты и кнопки собирают файлы рядом.
## Работает без карты и без картинки, поэтому весь поход можно пройти в проверке.

signal dealt(card: Card)         # null — карточка убрана, дорога свободна
signal samples_asked            # с заставки: посмотреть образцы рисунков
signal looked_around             # игрок хочет увидеть весь край, карточка подождёт

var session: Session
var card: Card
var base: bool = false           # карточка следует из похода, а не открыта поверх него


func setup(game: Session) -> void:
	session = game
	game.began.connect(_on_began)
	_listen()


func _on_began() -> void:
	_listen()
	resume()


func _listen() -> void:
	var s: JourneyState = session.state
	s.met.connect(resume)
	s.evening.connect(resume)
	s.camped.connect(resume)
	s.set_out.connect(func(_road: String) -> void: resume())
	s.arrived.connect(func(_place: String) -> void: resume())
	s.rose.connect(func(note: Dictionary) -> void: deal(CampCards.morning(self, note)))
	s.left_camp.connect(resume)


func deal(c: Card) -> void:
	card = c
	base = false
	dealt.emit(c)


## Карточка, которая следует из похода прямо сейчас.
func resume() -> void:
	card = _current()
	base = true
	dealt.emit(card)


## Можно ли открыть отряд, Летопись или меню поверх происходящего.
func is_free() -> bool:
	return session.live and session.battle == null and base and not (session.state.camp != null and session.state.camp.asleep)


func _current() -> Card:
	var s: JourneyState = session.state
	if not session.live:
		return MenuCards.title(self)
	if session.battle != null:
		return null
	if s.mode == JourneyState.Mode.DEAD:
		return SceneCards.lost(self)
	if s.party.headless:
		return HeroCards.heir(self)
	if s.meetings.pending.has("recruit"):
		var at: String = s.meetings.pending["recruit"]
		return HeroCards.recruit(self, s.meetings.recruits[at][0], s.meetings.rules["recruit_texts"][int(s.meetings.pending["text"])])
	if s.meetings.pending.has("scene"):
		return SceneCards.scene(self, s.meetings.pending["scene"])
	match s.mode:
		JourneyState.Mode.STOP: return RoadCards.stop(self)
		JourneyState.Mode.FORK: return RoadCards.fork(self)
		JourneyState.Mode.EVENING: return RoadCards.evening(self)
		JourneyState.Mode.CAMP: return CampCards.current(self)
		JourneyState.Mode.END: return ChronicleCards.ending(self)
	return null


## Нажать кнопку, подпись которой начинается с text. Нужна проверкам и клавишам.
func press(text: String) -> bool:
	if card != null:
		for b: Dictionary in card.buttons():
			if str(b["text"]).begins_with(text) and not b["off"]:
				(b["do"] as Callable).call()
				return true
	return false


func press_index(index: int) -> void:
	if card != null and index < card.buttons().size() and not card.buttons()[index]["off"]:
		(card.buttons()[index]["do"] as Callable).call()
