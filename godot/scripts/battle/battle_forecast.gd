class_name BattleForecast
extends RefCounted
## Примерная опасность: 70 быстрых прогонов того же боя. Считается порциями, чтобы не останавливать кадры.

const RUNS: int = 70
const WORDS: Array[String] = ["Низкая", "Умеренная", "Высокая", "Смертельная"]
const NOTES: Array[String] = ["Справитесь, если не случится глупость", "Кто-то может упасть", "Возможна гибель", "Скорее всего, вы здесь погибнете"]

var level: int = 0
var runs: int = 0

var _party: Array[Hero]
var _group: String
var _prep: String
var _battle: Battle
var _wins: int = 0
var _deaths: int = 0
var _falls: int = 0


func _init(party: Array[Hero], group: String, prep: String) -> void:
	_party = party.duplicate()
	_group = group
	_prep = prep


func ready() -> bool:
	return runs >= RUNS


## Считать не дольше msec миллисекунд. Без ограничения — до конца.
func work(msec: float = INF) -> void:
	var until: float = Time.get_ticks_usec() + msec * 1000.0
	while not ready() and Time.get_ticks_usec() < until:
		if _battle == null:
			_battle = Battle.new(_party, _group, _prep, 1000 + runs * 77, true)
		for i: int in 40:
			_battle.step(0.1)
		if _battle.end != "":
			_wins += int(_battle.end == "win")
			_deaths += int(_battle.ours.any(func(u: BattleUnit) -> bool: return u.st == BattleUnit.DEAD))
			_falls += int(_battle.ours.any(func(u: BattleUnit) -> bool: return u.falls > 0))
			_battle = null
			runs += 1
	if ready():
		var d: float = float(_deaths) / RUNS
		var f: float = float(_falls) / RUNS
		level = 0 if d < .03 and f < .45 else (1 if d < .15 else (2 if d < .45 else 3))


func word() -> String:
	return WORDS[level]


func note() -> String:
	return NOTES[level]


func win_share() -> float:
	return float(_wins) / RUNS
