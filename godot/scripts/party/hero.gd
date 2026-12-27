class_name Hero
extends RefCounted
## Один герой: кто он, как устал и что о нём сказать. Боевые числа выводит Battle.

var id: int = 0
var name: String = ""
var sex: String = "m"            # m или f
var people: String = "H"         # H человек, E эльф, N норд
var kind: String = "guard"       # подкласс, ключ в heroes.json
var build: Dictionary = {}
var temper: String = "joy"       # характер
var charm: String = ""           # перчатка или кольцо, видно только в описании чародея клинка
var fatigue: float = 0.0         # 0..100
var mood: float = 62.0           # 0..100
var wound: Dictionary = {}       # name, need — сколько лекарств, nights — затянется само
var talks: int = 0               # сколько раз говорили у костра
var joined: float = 0.0


func role() -> String:
	return HeroBook.kind(kind).get("role", build.get("role", ""))


func title() -> String:
	return HeroBook.kind(kind)["name"]


func people_name() -> String:
	return HeroBook.data()["peoples"][people][sex]


func temper_name() -> String:
	return HeroBook.temper(temper)[sex]


func is_healer() -> bool:
	return kind == "druid" or (kind == "priest" and (build["way"] == "Целитель" or build["way2"] == "Целитель"))


## Лист фигурки: один на подкласс, народ, пол и видимое оружие.
func look() -> String:
	var arms: String = ""
	match kind:
		"guard": arms = {"Меч и щит": "_sword", "Копьё и щит": "_spear", "Молот и щит": "_hammer"}[build["wp"]]
		"bers": arms = "_axe" if build["wp"] == "Секира" else "_sword"
		"pala": arms = "_shield" if build["role"] == "Бастион" else "_sword"
	return "%s_%s%s%s" % [kind, people.to_lower(), sex, arms]


func build_text() -> String:
	var parts: PackedStringArray = []
	var gear: String = HeroBook.kind(kind).get("gear", "")
	if gear != "":
		parts.append(gear + (", " + charm if kind == "spell" else ""))
	for g: Array in HeroBook.choices(kind, build):
		parts.append(build[g[0]])
	return ", ".join(parts)


## Мужская или женская форма.
func form(m: String, f: String) -> String:
	return f if sex == "f" else m


## Строка вида «а|б»: вторая часть для героини.
func voice(line: String) -> String:
	var v: PackedStringArray = line.split("|")
	return v[1] if sex == "f" and v.size() > 1 else v[0]


## Реплика со словами автора.
func says(line: String) -> String:
	var v: String = voice(line)
	return "«%s%s — говорит %s." % [v, "»" if v.right(1) == "?" or v.right(1) == "!" else "»,", name]


## Падеж имени: gen кого, dat кому, acc кого, ins с кем. Иноязычные женские имена на согласную и на -и не склоняются.
func case_of(c: String) -> String:
	var last: String = name.right(1)
	var stem: String = name.left(-1)
	if last == "а":
		return stem + {"gen": "и" if "гкхжчшщ".contains(stem.right(1)) else "ы", "dat": "е", "acc": "у", "ins": "ой"}[c]
	if last == "ь":
		if sex == "f":
			return {"gen": stem + "и", "dat": stem + "и", "acc": name, "ins": name + "ю"}[c]
		return stem + {"gen": "я", "dat": "ю", "acc": "я", "ins": "ем"}[c]
	if sex == "m" and "бвгджзклмнпрстфхцчшщ".contains(last):
		return name + {"gen": "а", "dat": "у", "acc": "а", "ins": "ом"}[c]
	return name


## Подстановка в тексты встреч: $N $G $D $A $I — имя и его падежи, [он|она] — форма по полу.
func fill(text: String) -> String:
	for q: Array in [["$N", name], ["$G", case_of("gen")], ["$D", case_of("dat")], ["$A", case_of("acc")], ["$I", case_of("ins")]]:
		text = text.replace(q[0], q[1])
	var at: int = text.find("[")
	while at >= 0:
		var end: int = text.find("]", at)
		var pair: PackedStringArray = text.substr(at + 1, end - at - 1).split("|")
		text = text.left(at) + form(pair[0], pair[pair.size() - 1]) + text.substr(end + 1)
		at = text.find("[")
	return text


func tire(by: float) -> void:
	fatigue = clampf(fatigue + by, 0.0, 100.0)


func cheer(by: float) -> void:
	mood = clampf(mood + by, 0.0, 100.0)


func save() -> Dictionary:
	return {"id": id, "name": name, "sex": sex, "people": people, "kind": kind, "build": build.duplicate(), "temper": temper, "charm": charm, "fatigue": fatigue, "mood": mood, "wound": wound.duplicate(), "talks": talks, "joined": joined}


static func from(d: Dictionary) -> Hero:
	var h: Hero = Hero.new()
	h.id = int(d["id"])
	for k: String in ["name", "sex", "people", "kind", "temper", "charm"]:
		h.set(k, d[k])
	h.build = (d["build"] as Dictionary).duplicate()
	HeroBook.fix(h.kind, h.build)
	h.fatigue = d["fatigue"]
	h.mood = d["mood"]
	h.wound = (d["wound"] as Dictionary).duplicate()
	h.talks = int(d["talks"])
	h.joined = d["joined"]
	return h
