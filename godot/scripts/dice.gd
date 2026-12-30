class_name Dice
extends RefCounted
## Случайность с зерном, mulberry32. Та же, что в HTML-демке: одно зерно даёт один и тот же поход.

const STEP: int = 0x6D2B79F5
const WORD: int = 0xFFFFFFFF

var state: int = 0               # 32 бита, этого достаточно для сохранения


func _init(dice: int = 0) -> void:
	state = dice & WORD


## Число от 0 до 1, единица не выпадает.
func roll() -> float:
	state = (state + STEP) & WORD
	var t: int = ((state ^ (state >> 15)) * (state | 1)) & WORD
	t = ((t + (((t ^ (t >> 7)) * (t | 61)) & WORD)) & WORD) ^ t
	return (t ^ (t >> 14)) / 4294967296.0


func index(count: int) -> int:
	return int(roll() * count)


func pick(from: Array) -> Variant:
	return from[index(from.size())]
