class_name Card
extends RefCounted
## Описание карточки: что сказать и что можно сделать. Рисует её CardView, проверки нажимают кнопки по подписи.

var title: String
var text: String
var voice: String = ""                   # реплика спутника
var picture: Callable = Callable()       # строит картину над заголовком, пусто — без неё
var wide: bool = false
var large: bool = false                  # крупный заголовок, для заставки
var pairs: bool = false                  # кнопки в два столбца
var roads: Array[Dictionary] = []        # выбор дороги: act плюс see — что видно с развилки
var blocks: Array[Callable] = []         # каждая строит Control, когда карточку показывают
var panels: Array[Dictionary] = []       # герои: hero, edit — менять ли билд, stat — показать состояние, act
var acts: Array[Dictionary] = []         # кнопки снизу


func _init(heading: String, lead: String = "") -> void:
	title = heading
	text = lead


## more: note — подпись, tag — чьё это умение, main — главная кнопка, bad — необратимо, off — недоступна.
static func make_act(label: String, act: Callable, more: Dictionary = {}) -> Dictionary:
	var a: Dictionary = {"text": label, "do": act, "note": "", "tag": "", "main": false, "bad": false, "off": false}
	a.merge(more, true)
	return a


func add(label: String, act: Callable, more: Dictionary = {}) -> Card:
	acts.append(make_act(label, act, more))
	return self


func block(build: Callable) -> Card:
	blocks.append(build)
	return self


func panel(hero: Hero, more: Dictionary = {}) -> Card:
	var p: Dictionary = {"hero": hero, "edit": false, "stat": false, "act": {}}
	p.merge(more, true)
	panels.append(p)
	return self


## Всё, что можно нажать, по порядку на экране.
func buttons() -> Array[Dictionary]:
	var all: Array[Dictionary] = roads.duplicate()
	for p: Dictionary in panels:
		if not (p["act"] as Dictionary).is_empty():
			all.append(p["act"])
	all.append_array(acts)
	return all
