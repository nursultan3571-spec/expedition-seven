class_name Chronicle
extends RefCounted
## Память похода: записи по часам, открытия и отметки о решениях. Отметки читают встречи, лагерь, лавка и итог главы.

var hour: float = 0.0            # который сейчас час, ставит JourneyState
var entries: Array[Dictionary] = []      # hour, title, text
var finds: Array[String] = []
var flags: Dictionary = {}


func write(title: String, text: String = "") -> void:
	entries.append({"hour": hour, "title": title, "text": text})


## true, если такого открытия ещё не было.
func find(text: String) -> bool:
	if finds.has(text):
		return false
	finds.append(text)
	return true


func has(flag: String) -> bool:
	return flags.has(flag)


## Что изменилось в крае после отряда. list — строки aftermath из данных встреч.
func aftermath(list: Array) -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in list:
		if has(a["flag"]) and not (a.has("unless") and has(a["unless"])):
			out.append(a["text"])
	return out


func save() -> Dictionary:
	return {"entries": entries.duplicate(true), "finds": finds.duplicate(), "flags": flags.duplicate()}


func restore(d: Dictionary) -> void:
	entries.assign((d["entries"] as Array).duplicate(true))
	finds.assign(d["finds"])
	flags = (d["flags"] as Dictionary).duplicate()
