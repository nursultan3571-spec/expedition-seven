class_name HeroPanel
extends PanelContainer
## Герой целиком: фигурка, сильное и слабое, билд. spec описан в Card.panel().

signal rebuilt                   # билд сменили, высота могла измениться


func _init(spec: Dictionary, small: bool, narrow: bool) -> void:
	var h: Hero = spec["hero"]
	add_theme_stylebox_override("panel", UiLook.box(Color(1.0, 0.97, 0.88, 0.55), Color(UiLook.INK, 0.25), 11.0))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fill(spec, h, small, narrow)


func _fill(spec: Dictionary, h: Hero, small: bool, narrow: bool) -> void:
	var col: VBoxContainer = CardParts.column(7)
	add_child(col)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(HeroFigure.new(h, 92.0 if small else 112.0))
	var who: VBoxContainer = CardParts.column(0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_child(CardParts.line(h.name, 22, true))
	who.add_child(CardParts.line("%s, %s" % [h.title(), h.people_name().to_lower()], 15))
	who.add_child(CardParts.line(h.role(), 15, true))
	if spec.get("tag", "") != "":
		var t: Control = CardParts.chip(spec["tag"], UiLook.GOLD.darkened(0.3))
		t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		who.add_child(t)
	top.add_child(who)
	col.add_child(top)
	if spec["stat"]:
		var u: BattleUnit = BattleUnit.from_hero(h)
		col.add_child(CardParts.bar("Усталость", h.fatigue, CardParts.BAD if h.fatigue > 70.0 else UiLook.GOLD))
		col.add_child(CardParts.bar("Настрой", h.mood, CardParts.GOOD))
		if not h.wound.is_empty():
			var w: Label = CardParts.line("Ранение: %s" % h.wound["name"], 15)
			w.add_theme_color_override("font_color", CardParts.BAD)
			col.add_child(w)
		col.add_child(CardParts.line("Здоровье %d, удар %d" % [roundi(u.hp), roundi(u.atk)], 14, false, 0.8))
	var facts: VBoxContainer = CardParts.column(3)
	col.add_child(facts)
	var info: Dictionary = HeroBook.kind(h.kind)
	var words: Array[Array] = [["Сильное", info["strong"]], ["Слабое", info["weak"]], ["В бою", HeroBook.data()["roles"][h.role()]]]
	if not spec["edit"]:
		words.append(["Билд", h.build_text()])
	words.append(["Характер", "%s: %s" % [h.temper_name(), HeroBook.temper(h.temper)["about"]]])
	for q: Array in words:
		facts.add_child(_fact(q[0], q[1]))
	if spec["edit"]:
		_add_build(col, spec, h, small, narrow)
	var act: Dictionary = spec["act"]
	if not act.is_empty():
		var gap: Control = Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(gap)
		col.add_child(CardButton.new(act))


static func _fact(name: String, text: String) -> Control:
	var l: RichTextLabel = RichTextLabel.new()
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("default_color", UiLook.INK)
	l.add_theme_font_size_override("normal_font_size", 15)
	l.push_color(Color(UiLook.INK, 0.62))
	l.add_text(name + "  ")
	l.pop()
	l.add_text(text)
	return l


func _add_build(col: VBoxContainer, spec: Dictionary, h: Hero, small: bool, narrow: bool) -> void:
	var groups: Array[Array] = HeroBook.choices(h.kind, h.build)
	if groups.is_empty():
		col.add_child(_fact("Билд", h.build_text()))
	for g: Array in groups:
		var part: VBoxContainer = CardParts.column(2)
		part.add_child(CardParts.line(g[1], 14, false, 0.7))
		var row: HFlowContainer = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		for v: String in g[2]:
			var b: Button = UiLook.button(v, func() -> void:
				h.build[g[0]] = v
				HeroBook.fix(h.kind, h.build)
				for c: Node in get_children():
					remove_child(c)
					c.queue_free()
				_fill(spec, h, small, narrow)
				rebuilt.emit(), true)
			b.set_pressed_no_signal(h.build[g[0]] == v)
			b.custom_minimum_size = Vector2(0, 44 if narrow else 34)
			b.add_theme_font_size_override("font_size", 14)
			row.add_child(b)
		part.add_child(row)
		col.add_child(part)
