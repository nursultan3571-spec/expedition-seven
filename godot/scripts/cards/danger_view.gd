class_name DangerView
extends HBoxContainer
## Примерная опасность встречи. Считает понемногу каждый кадр, пока игрок читает карточку.

const MSEC: float = 5.0          # сколько тратить на кадр
const PIPS: Array[Color] = [Color(0.40, 0.56, 0.28), Color(0.80, 0.58, 0.16), Color(0.80, 0.36, 0.14), Color(0.62, 0.12, 0.10)]

var forecast: BattleForecast
var _pips: Control
var _word: Label


func _init(party: Party, group: String) -> void:
	forecast = BattleForecast.new(party.heroes, group, party.prep)
	add_theme_constant_override("separation", 12)
	_pips = Control.new()
	_pips.custom_minimum_size = Vector2(74, 20)
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pips.draw.connect(_draw_pips)
	add_child(_pips)
	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_word = CardParts.line("Отряд присматривается к противнику…", 16)
	col.add_child(_word)
	col.add_child(CardParts.line(_who(party, group), 14, false, 0.8))


static func _who(party: Party, group: String) -> String:
	var count: Dictionary = {}
	for f: String in Battle.data()["groups"][group]:
		count[f] = int(count.get(f, 0)) + 1
	var names: Array = count.keys().map(func(f: String) -> String: return str(Battle.data()["foes"][f]["name"]) + (" ×%d" % count[f] if count[f] > 1 else ""))
	var t: String = ", ".join(names) + "."
	if party.fatigue() > 40.0:
		t += " Усталость ослабляет отряд."
	if party.prep != "":
		t += " Подготовка: %s." % str(Battle.data()["preps"][party.prep]["name"]).to_lower()
	return t


func _process(_dt: float) -> void:
	if forecast.ready():
		return
	forecast.work(MSEC)
	if forecast.ready():
		_word.text = "Опасность: %s. %s." % [forecast.word().to_lower(), forecast.note()]
		_pips.queue_redraw()


func _draw_pips() -> void:
	for i: int in 4:
		var on: bool = forecast.ready() and i <= forecast.level
		var at: Vector2 = Vector2(9 + i * 18, 10)
		_pips.draw_circle(at, 6.5, PIPS[forecast.level] if on else Color(UiLook.INK, 0.12))
		_pips.draw_arc(at, 6.5, 0.0, TAU, 20, Color(UiLook.INK, 0.55), 1.2, true)
