class_name Samples
extends Node
## Образцы рисунков без прохождения: ставит отряд прямо перед встречей, привалом, боем или особым местом.
## Временная сцена, чтобы утвердить стиль. Настоящая игра о ней не знает, записи лежат отдельно.

const FOLDER: String = "user://samples"
const SCENE: String = "res://scenes/samples.tscn"
const GAME: String = "res://scenes/journey.tscn"
const HOURS: Dictionary = {"Утро": 7.0, "День": 13.0, "Вечер": 18.6, "Ночь": 23.0}
# что показать: дорога, где на ней, что происходит
const SHOWN: Dictionary = {
	"Встреча": {"road": "e5w", "at": 0.5, "scene": "caravan"},
	"Привал": {"road": "e5e", "at": 0.45, "camp": true},
	"Бой": {"road": "e5w", "at": 0.5, "scene": "caravan", "fight": true},
	"Белый Старец": {"road": "e7e", "at": 0.868},
}

var game: Journey
var what: String = "Встреча"
var time: String = "День"

var _layer: CanvasLayer = CanvasLayer.new()
var _bar: HFlowContainer = HFlowContainer.new()
var _buttons: Dictionary[String, Button] = {}
var _seed: int = 7


func _ready() -> void:
	game = load(GAME).instantiate()
	game.saves_folder = FOLDER
	add_child(game)
	game.ui.bare = true
	game.deck.dealt.connect(_on_dealt)
	_layer.layer = 6
	add_child(_layer)
	_bar.theme = UiLook.theme()
	_bar.alignment = FlowContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("h_separation", 6)
	_bar.add_theme_constant_override("v_separation", 6)
	_layer.add_child(_bar)
	for k: String in SHOWN:
		_buttons[k] = UiLook.button(k, open.bind(k, ""), true)
		_bar.add_child(_buttons[k])
	for k: String in HOURS:
		_buttons[k] = UiLook.button(k, open.bind("", k), true)
		_bar.add_child(_buttons[k])
	_bar.add_child(UiLook.button("Другой отряд", func() -> void:
		_seed += 1
		open()))
	_bar.add_child(UiLook.button("К игре", func() -> void: get_tree().change_scene_to_file(GAME)))
	open()


## Пустая строка — оставить как есть.
func open(sample: String = "", hour: String = "") -> void:
	what = sample if sample != "" else what
	time = hour if hour != "" else time
	for k: String in _buttons:
		_buttons[k].set_pressed_no_signal(k == what or k == time)
	var q: Dictionary = SHOWN[what]
	game.vista.reset([])
	game.session.begin(HeroBook.starters(_seed)[0], _seed)
	var s: JourneyState = game.session.state
	s.take_grant()
	for i: int in 2:
		s.party.hire(s.meetings._recruit(s), "Образец")
	s.place_at(q["road"], float(q["at"]), 24.0 + float(HOURS[time]))
	if q.has("camp"):
		s.mode = JourneyState.Mode.EVENING
		s.make_camp()
		s.camp.evening = ""
	elif q.has("scene"):
		s.meetings.pending = {"scene": q["scene"]}
	game._set_out()
	game._sit = 1.0 if q.has("camp") else 0.0
	game.deck.resume()
	if q.has("fight"):
		var options: Array = s.meetings.scenes[q["scene"]]["options"]
		game.session.fight(q["scene"], range(options.size()).filter(func(i: int) -> bool: return options[i].has("fight"))[0])
		game.deck.resume()


## Образец досмотрен до конца — показываем его снова.
func _on_dealt(c: Card) -> void:
	var s: JourneyState = game.session.state
	if c == null and what in ["Встреча", "Бой"] and game.session.battle == null and s.mode == JourneyState.Mode.ROAD and s.meetings.pending.is_empty():
		open.call_deferred()


func _process(_dt: float) -> void:
	var s: JourneyState = game.session.state
	if (what == "Белый Старец" and s.along > 0.93) or (what == "Привал" and s.camp == null):
		open()
	var d: float = game.screen_quality.density()
	var size: Vector2 = game.screen() / d
	_bar.scale = Vector2(d, d)
	_bar.position = Vector2(12, 12) * d
	_bar.size = Vector2(size.x - 24.0, 0)
	_bar.visible = not game.vista.is_open()
	game.ui.top = _bar.size.y + 18.0
