class_name CardParts
extends RefCounted
## Из чего складываются карточки: строки, метки, таблица боя, разделы Летописи. Правил похода здесь нет.

const GOOD: Color = Color(0.24, 0.40, 0.17)
const BAD: Color = Color(0.62, 0.16, 0.11)


static func line(text: String, size: int = 16, title: bool = false, alpha: float = 1.0) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if title:
		l.add_theme_font_override("font", load(UiLook.TITLE_FONT))
	l.add_theme_color_override("font_color", Color(UiLook.INK, alpha))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func column(gap: int = 6) -> VBoxContainer:
	var c: VBoxContainer = VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Метки последствий: [к лучшему ли, текст].
static func chips(marks: Array) -> Control:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	for m: Array in marks:
		row.add_child(chip(m[1], GOOD if m[0] else BAD))
	return row


static func chip(text: String, color: Color) -> Control:
	var p: PanelContainer = PanelContainer.new()
	var b: StyleBoxFlat = UiLook.box(Color(color, 0.12), Color(color, 0.55), 9.0)
	b.content_margin_top = 2
	b.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = line(text, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_color", color)
	p.add_child(l)
	return p


static func bar(name: String, value: float, color: Color, words: String = "") -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l: Label = line(name, 14, false, 0.8)
	l.size_flags_horizontal = Control.SIZE_FILL
	l.custom_minimum_size.x = 82
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(l)
	var b: ProgressBar = ProgressBar.new()
	b.show_percentage = false
	b.value = value
	b.custom_minimum_size = Vector2(60, 9)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for q: Array in [["background", Color(UiLook.INK, 0.15)], ["fill", color]]:
		var s: StyleBoxFlat = StyleBoxFlat.new()
		s.bg_color = q[1]
		s.set_corner_radius_all(4)
		b.add_theme_stylebox_override(q[0], s)
	row.add_child(b)
	var v: Label = line(words if words != "" else str(roundi(value)), 14)
	v.size_flags_horizontal = Control.SIZE_FILL
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(v)
	return row


static func bullets(lines: Array) -> Control:
	var c: VBoxContainer = column(3)
	for t: String in lines:
		c.add_child(line("• " + t if lines.size() > 1 else t, 15))
	return c


## Отчёт о бое: цифры по героям и факты из расчёта.
static func battle(r: BattleReport) -> Control:
	var c: VBoxContainer = column(8)
	var g: GridContainer = GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 1)
	for t: String in ["Герой", "Урон", "Получено", "Отражено", "Лечение"]:
		g.add_child(_cell(t, true))
	for row: Array in r.table:
		for i: int in 5:
			g.add_child(_cell(str(row[i]), false, i > 0))
	c.add_child(g)
	if not r.lines.is_empty():
		c.add_child(bullets(r.lines))
	return c


static func _cell(text: String, head: bool, number: bool = false) -> Label:
	var l: Label = line(text, 13 if head else 15, false, 0.7 if head else 1.0)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_FILL
	if number:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


static func skills(heroes: Array[Hero]) -> Control:
	var words: Dictionary = HeroBook.data()["skills"]
	var parts: Array[Array] = []
	for h: Hero in heroes:
		var list: Array = ["%s. %s" % [h.title(), HeroBook.data()["roles"][h.role()]]]
		for g: Array in HeroBook.choices(h.kind, h.build):
			if g[0] != "role":
				list.append("%s: %s" % [h.build[g[0]], words[h.build[g[0]]]])
		if list.size() == 1:
			list.append(HeroBook.kind(h.kind)["strong"])
		parts.append([h.name, list])
	return sections(parts)


## Разделы с заголовками: [заголовок, строки]. На широкой карточке встают в два столбца.
static func sections(list: Array) -> Control:
	var g: ColumnsBox = ColumnsBox.new()
	for q: Array in list:
		var c: VBoxContainer = column(3)
		c.add_child(line(q[0], 19, true))
		c.add_child(bullets(q[1]))
		g.add_child(c)
	return g


## Крупные числа итога: [число, подпись].
static func facts(list: Array) -> Control:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 26)
	row.add_theme_constant_override("v_separation", 4)
	for f: Array in list:
		var c: VBoxContainer = column(-4)
		var n: Label = line(str(f[0]), 32, true)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		c.add_child(n)
		var w: Label = line(f[1], 14, false, 0.8)
		w.autowrap_mode = TextServer.AUTOWRAP_OFF
		c.add_child(w)
		c.size_flags_horizontal = Control.SIZE_FILL
		row.add_child(c)
	return row


static func log_text(entries: Array[Dictionary]) -> Control:
	var c: VBoxContainer = column(3)
	var day: int = 0
	for e: Dictionary in entries:
		if Words.day(e["hour"]) != day:
			day = Words.day(e["hour"])
			c.add_child(line("День %d" % day, 19, true))
		c.add_child(line("%s  %s. %s" % [Words.clock(e["hour"]), e["title"], e["text"]], 15))
	return c


## Длинное, что показываем по нажатию.
static func folded(title: String, build: Callable) -> Control:
	var c: VBoxContainer = column(6)
	var b: Button = UiLook.button(title, func() -> void: pass, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(b)
	b.toggled.connect(func(on: bool) -> void:
		if on:
			c.add_child(build.call())
		else:
			c.get_child(1).queue_free())
	return c
