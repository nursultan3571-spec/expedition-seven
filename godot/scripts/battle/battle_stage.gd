class_name BattleStage
extends Control
## Бой на экране: бойцы, полосы здоровья, числа и титры. Ход боя считает Battle, здесь только показ и темп.
## Свои слева, враги справа, стрелки во втором ряду. За бойцами — картина местности (SceneryView), если её дали.

signal finished
signal sounded(what: String)

const SPEEDS: Array[int] = [1, 2, 4]
const AFTER: float = 1.5         # сколько ещё смотрим на поле после конца
const FLIGHT: float = 0.22
const MAN: float = 1.2           # точек интерфейса в единице фигурки при _k = 1
const BIG: Array[String] = ["boar", "stone"]

var battle: Battle
var speed: int = 1
var light: Daylight = Daylight.new()
var top: float = 60.0            # ниже часов и кнопок
var picture: SceneryView:        # местность за бойцами
	set(v):
		picture = v
		v.show_behind_parent = true
		add_child(v)
		move_child(v, 0)

var _view: Dictionary[BattleUnit, Dictionary] = {}      # sheet, place, swing, flash, ward, gone
var _marks: Array[Dictionary] = []                      # числа и выстрелы в полёте
var _told: int = 0
var _debt: float = 0.0
var _left: float = -1.0
var _t: float = 0.0
var _caption: Label
var _row: HBoxContainer
var _speeds: Array[Button] = []
var _away: Button
var _k: float = 1.0


func _init(fight: Battle) -> void:
	battle = fight
	mouse_filter = Control.MOUSE_FILTER_STOP
	for side: Array[BattleUnit] in [fight.ours, fight.foes]:
		for u: BattleUnit in side:
			var line: Array = side.filter(func(q: BattleUnit) -> bool: return q.back == u.back)
			_view[u] = {"sheet": load(LookSheet.foe_path(u.art) if u.foe else LookSheet.hero_path(u.hero)), "at": line.find(u), "of": mini(3, line.size()), "swing": 0.0, "flash": 0.0, "ward": 0.0, "gone": 0.0}
	_caption = CardParts.line("Столкновение" if fight.prep == "" else "%s: подготовка действует" % Battle.data()["preps"][fight.prep]["name"], 21, true)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_outline_color", Color(UiLook.PAPER, 0.95))
	_caption.add_theme_constant_override("outline_size", 10)
	add_child(_caption)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	for k: int in SPEEDS:
		var b: Button = UiLook.button("×%d" % k, set_speed.bind(k), true)
		b.tooltip_text = "Темп боя"
		_speeds.append(b)
		_row.add_child(b)
	_away = UiLook.button("Отступить", _retreat)
	_row.add_child(_away)
	add_child(_row)
	set_speed(1)


func set_speed(k: int) -> void:
	speed = k
	for i: int in SPEEDS.size():
		_speeds[i].set_pressed_no_signal(SPEEDS[i] == k)


func _retreat() -> void:
	battle.retreat()
	_away.disabled = true
	_away.text = "Отходим…"
	_caption.text = "Отряд отходит. Врагам хватит пары ударов вдогонку."


func advance(dt: float) -> void:
	_t += dt
	for v: Dictionary in _view.values():
		v["swing"] = maxf(0.0, v["swing"] - dt * 4.0 * minf(2.0, speed))
		v["flash"] = maxf(0.0, v["flash"] - dt * 5.0)
		v["ward"] = maxf(0.0, v["ward"] - dt * 1.5)
	for u: BattleUnit in battle.foes:
		if u.st == BattleUnit.DEAD:
			_view[u]["gone"] += dt
	for m: Dictionary in _marks:
		m["life"] -= dt * maxf(1.0, speed * .7)
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m["life"] > 0.0)
	if _left >= 0.0:
		_left -= dt
		if _left < 0.0:
			set_process(false)
			finished.emit()
	else:
		_debt += dt * speed
		while _debt >= Battle.STEP and battle.end == "":
			_debt -= Battle.STEP
			battle.step(Battle.STEP)
		while _told < battle.events.size():
			_show(battle.events[_told])
			_told += 1
		if battle.end != "":
			_left = AFTER
			_away.disabled = true
			_caption.text = {"win": "Победа", "retreat": "Отряд отошёл", "loss": "Отряд разбит"}[battle.end]
			if battle.end == "win":
				sounded.emit("good")
	queue_redraw()


func _show(e: Array) -> void:
	var a: BattleUnit = e[1]
	var b: BattleUnit = e[2]
	match e[0]:
		"hit", "shot", "bolt", "burn":
			_view[b]["flash"] = 1.0
			_number(b, str(e[3]), Color(1.0, .91, .68) if b.foe else Color(1.0, .62, .51))
			if e[0] == "burn":
				return
			if a != null:
				_view[a]["swing"] = 1.0
				if e[0] != "hit":
					_marks.append({"from": a, "to": b, "life": FLIGHT, "color": _bolt_color(a)})
			sounded.emit("hit" if e[0] == "hit" else "shot")
		"miss": _number(b, "мимо", Color(.84, .89, .88))
		"heal": _number(b, "+%d" % e[3], Color(.65, .91, .60))
		"ward": _view[b]["ward"] = 1.0
		"seal": _number(b, "печать", Color(.75, .89, 1.0))
		"stun": _number(b, "оглушён", Color(.75, .89, 1.0))
		"burst": _number(a, "чары", Color(.62, .84, 1.0))
		"inter":
			_number(a, "перехват", Color(1.0, .88, .54))
			_caption.text = "%s закрывает товарища" % a.name
		"fall":
			sounded.emit("fall")
			_caption.text = "%s %s%s" % [a.name, a.hero.form("упал", "упала"), " второй раз, нужна помощь" if a.falls > 1 else ""]
		"rise": _caption.text = "%s помогает %s подняться" % [b.name, a.hero.case_of("dat")] if b != null else "%s %s" % [a.name, a.hero.form("встаёт сам", "встаёт сама")]
		"saved": _caption.text = "%s %s" % [a.name, a.hero.form("спасён и больше не сражается", "спасена и больше не сражается")]
		"dead": _caption.text = "%s %s" % [a.name, a.hero.form("погиб", "погибла")]


static func _bolt_color(a: BattleUnit) -> Color:
	var kind: String = a.hero.kind if a.hero != null else ""
	return {"red": Color(1.0, .60, .29), "frost": Color(.66, .89, 1.0), "priest": Color(1.0, .92, .62)}.get(kind, Color(.95, .92, .82))


func _number(u: BattleUnit, text: String, color: Color) -> void:
	_marks.append({"unit": u, "text": text, "life": 1.0, "color": color, "side": randf_range(-22.0, 22.0)})


## Размер и место кнопок. screen — в точках интерфейса.
func place(screen: Vector2, header: float) -> void:
	size = screen
	top = header
	_k = clampf(minf(screen.x / 620.0, screen.y / 430.0), 1.08 if screen.y > screen.x else .62, 1.9)      # на телефоне места в высоту хватает
	_caption.size = Vector2(minf(screen.x - 24.0, 700.0), 60)
	_caption.position = Vector2((screen.x - _caption.size.x) * .5, header + 6.0)
	if picture != null:
		picture.size = screen
		var k: float = _k * MAN / Scenery.MAN
		picture.place(screen.y * .68 - Scenery.FULL * k, k, screen.x * .5)
	_row.reset_size()
	_row.position = Vector2((screen.x - _row.size.x) * .5, screen.y - _row.size.y - 14.0)


func _spot(u: BattleUnit) -> Vector2:
	var v: Dictionary = _view[u]
	var sp: float = clampf(size.x / 760.0, .57, 1.6)
	var row: int = v["at"] % 3
	var many: int = v["of"]
	var out: float = 215.0 if u.back else 74.0 + int(v["at"] / 3) * 78.0
	out += (62.0 if row == 1 else row * 8.0) if many > 1 else 20.0
	return Vector2(size.x * .5 + (out if u.foe else -out) * sp, size.y * .68 + (row - (many - 1) * .5) * 62.0 * _k + (12.0 if u.back else 0.0))


func _draw() -> void:
	if picture == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color(light.tint.x * .42, light.tint.y * .34, light.tint.z * .24, .50))
	var all: Array = _view.keys()
	all.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool: return _spot(a).y < _spot(b).y)
	for u: BattleUnit in all:
		_draw_unit(u)
	for u: BattleUnit in battle.ours:
		var tail: String = ""
		if u.st == BattleUnit.SAVED:
			tail = u.hero.form(", спасён", ", спасена")
		elif u.st == BattleUnit.DEAD:
			tail = u.hero.form(", погиб", ", погибла")
		_words(_spot(u) + Vector2(0, 20 * _k), u.name + tail, 15, Color(1.0, .96, .84), 5)
	for m: Dictionary in _marks:
		if m.has("text"):
			var c: Color = m["color"]
			c.a = minf(1.0, m["life"] * 2.0)
			_words(_spot(m["unit"]) + Vector2(m["side"], -(92.0 + (1.0 - m["life"]) * 34.0) * _k), m["text"], int(19 * _k), c, 7)
		else:
			var a: Vector2 = _spot(m["from"]) + Vector2(0, -38 * _k)
			var b: Vector2 = _spot(m["to"]) + Vector2(0, -38 * _k)
			var p: Vector2 = a.lerp(b, 1.0 - m["life"] / FLIGHT)
			draw_line(p - (b - a).normalized() * 22.0 * _k, p, m["color"], 3.4 * _k, true)


func _draw_unit(u: BattleUnit) -> void:
	var v: Dictionary = _view[u]
	var gone: float = v["gone"]
	if u.foe and gone > .8:
		return
	var p: Vector2 = _spot(u)
	if u.helps != null:
		p = _spot(u.helps) + Vector2(24 * _k, 3)
	if not u.back:
		p.x += sin(v["swing"] * PI) * 32.0 * clampf(size.x / 760.0, .5, 1.6) * (-1.0 if u.foe else 1.0)
	var color: Color = Color(light.tint.x, light.tint.y, light.tint.z).clamp().lerp(Color.WHITE, .45)
	color = color.lerp(Color(1.0, .55, .45), v["flash"] * .55)
	color.a = (1.0 - gone / .8) if u.foe else (.6 if u.safe_t > 0.0 else 1.0)
	var cell: Rect2
	var k: float
	var foot: float
	if u.foe:
		cell = LookSheet.foe_cell(8 + LookSheet.swing(v["swing"]) if v["swing"] > .02 else LookSheet.foe_idle(_t + u.index * 1.3, u.art))
		k = _k * 1.12 / LookSheet.FOE_UNIT
		foot = LookSheet.FOE_FOOT
	else:
		var f: int = LookSheet.idle(_t + u.index * 1.1)
		if u.st != BattleUnit.UP:
			f = LookSheet.FALLEN
		elif u.helps != null:
			f = LookSheet.SIT
		elif v["swing"] > .02:
			f = LookSheet.SWING + LookSheet.swing(v["swing"])
		cell = LookSheet.hero_cell(f)
		k = _k * MAN / LookSheet.HERO_UNIT
		foot = LookSheet.HERO_FOOT
	var body: Rect2 = Rect2(-Vector2(cell.size.x * .5, cell.size.y * foot) * k, cell.size * k)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, -Scenery.shadow_way(light), p))      # тень того же рисунка, положенная набок
	draw_texture_rect_region(v["sheet"], body, cell, Color(.10, .07, .14, (.42 - .26 * light.night) * color.a))
	draw_set_transform(p)
	draw_texture_rect_region(v["sheet"], body, cell, color)
	draw_set_transform(Vector2.ZERO)
	if not (u.foe and u.st == BattleUnit.DEAD):
		_draw_bars(u, p)
	if v["ward"] > 0.0:
		draw_set_transform(p + Vector2(0, -30 * _k), 0.0, Vector2(.65, 1.0))
		draw_arc(Vector2.ZERO, 40.0 * _k, 0.0, TAU, 40, Color(1.0, .90, .60, v["ward"] * .7), 3.0, true)
		draw_set_transform(Vector2.ZERO)


func _draw_bars(u: BattleUnit, p: Vector2) -> void:
	var w: float = 54.0 * _k
	if u.st == BattleUnit.UP:
		var at: Vector2 = p + Vector2(-w * .5, -(118.0 if BIG.has(u.art) else 84.0) * _k)
		draw_rect(Rect2(at - Vector2.ONE, Vector2(w + 2.0, 8.0)), Color(.11, .08, .06))
		draw_rect(Rect2(at, Vector2(w * clampf(u.hp / u.most, 0.0, 1.0), 6.0)), Color(.77, .28, .18) if u.foe else Color(.49, .73, .35))
		if u.shield > .5:
			draw_rect(Rect2(at - Vector2(0, 4), Vector2(w * clampf(u.shield / 20.0, 0.0, 1.0), 3.0)), Color(1.0, .90, .60))
	elif u.st == BattleUnit.DOWN or u.st == BattleUnit.CRIT:
		# упал — полоса растёт до подъёма, упал второй раз — убывает время на помощь
		var share: float = 1.0 - u.rise_in / Battle.RISE_SELF if u.st == BattleUnit.DOWN else u.rise_in / Battle.CRIT_TIME
		var at: Vector2 = p + Vector2(-w * .5, -44.0 * _k)
		draw_rect(Rect2(at - Vector2.ONE, Vector2(w + 2.0, 9.0)), Color(.11, .08, .06))
		draw_rect(Rect2(at, Vector2(w * clampf(share, 0.0, 1.0), 7.0)), Color(.91, .69, .29) if u.st == BattleUnit.DOWN else Color(.77, .28, .18))


func _words(at: Vector2, text: String, font_size: int, color: Color, edge: int) -> void:
	var font: Font = load(UiLook.TITLE_FONT)
	var p: Vector2 = at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * .5, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, edge, Color(.10, .07, .05, color.a * .85))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
