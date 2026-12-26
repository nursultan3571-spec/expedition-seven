class_name JourneyHud
extends CanvasLayer
## Кнопки похода, часы, тихие реплики и карточка снизу: остановка, развилка, вечер, сон, конец главы.
## Размеры в точках экрана, на плотных экранах всё крупнее.

const SAY_SECONDS: float = 4.6

var _game: Journey
var _root: Control
var _status: Label
var _where: Label
var _tools: HFlowContainer
var _speeds: Dictionary[float, Button] = {}
var _wide: Button
var _more: PanelContainer
var _fps: Label
var _card: PanelContainer
var _scroll: ScrollContainer
var _body: VBoxContainer
var _say: Label
var _say_left: float = 0.0
var _narrow: bool = false
var _screen: Vector2 = Vector2(1280, 760)
var _density: float = 1.0
var _frames: int = 0
var _settling: int = 0           # кадры, пока новая карточка раскладывается


func setup(game: Journey) -> void:
	_game = game
	layer = 5
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiLook.theme()
	add_child(_root)
	_build_status()
	_build_tools()
	_build_more()
	_say = Label.new()
	_say.add_theme_font_override("font", load(UiLook.TITLE_FONT))
	_say.add_theme_font_size_override("font_size", 21)
	_say.add_theme_color_override("font_color", UiLook.INK)
	_say.add_theme_color_override("font_outline_color", Color(UiLook.PAPER, 0.9))
	_say.add_theme_constant_override("outline_size", 10)
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_say)
	_card = PanelContainer.new()
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	_scroll.add_child(_body)
	_root.add_child(_card)


func _build_status() -> void:
	var p: PanelContainer = PanelContainer.new()
	p.position = Vector2(12, 12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	p.add_child(col)
	_status = Label.new()
	_status.add_theme_font_override("font", load(UiLook.TITLE_FONT))
	_status.add_theme_font_size_override("font_size", 20)
	col.add_child(_status)
	_where = Label.new()
	_where.add_theme_font_size_override("font_size", 14)
	col.add_child(_where)
	_root.add_child(p)


func _build_tools() -> void:
	_tools = HFlowContainer.new()
	_tools.alignment = FlowContainer.ALIGNMENT_END
	_tools.add_theme_constant_override("h_separation", 6)
	_tools.add_theme_constant_override("v_separation", 6)
	for k: float in Journey.SPEEDS:
		var b: Button = UiLook.button("×%d" % int(k), func() -> void: _game.set_speed(k), true)
		b.tooltip_text = "Темп дороги"
		_speeds[k] = b
		_tools.add_child(b)
	_wide = UiLook.button("Весь край", _game.toggle_overview, true)
	_tools.add_child(_wide)
	_tools.add_child(UiLook.button("Ещё", func() -> void: _more.visible = not _more.visible, true))
	_root.add_child(_tools)


func _build_more() -> void:
	_more = PanelContainer.new()
	_more.visible = false
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_more.add_child(col)
	var s: Button = UiLook.button("Звук", func() -> void: _game.sound.toggle(), true)
	s.button_pressed = true
	col.add_child(s)
	_fps = Label.new()
	col.add_child(_fps)
	col.add_child(UiLook.button("Начать поход заново", func() -> void:
		_more.visible = false
		_game.restart()))
	_root.add_child(_more)


func say(text: String) -> void:
	_say.text = text
	_say_left = SAY_SECONDS


## Сколько точек экрана снизу занято карточкой.
func covered() -> float:
	if not _card.visible or _settling > 0:
		return 0.0
	return minf(_card.size.y + 14.0, _screen.y / _density * 0.78) * _density


## Сколько точек экрана сверху занято часами и кнопками.
func header() -> float:
	return (_tools.position.y + _tools.size.y + 6.0) * _density


## Карточка по состоянию похода.
func refresh() -> void:
	var st: JourneyState = _game.state
	for k: float in _speeds:
		_speeds[k].set_pressed_no_signal(is_equal_approx(_game.speed, k))
	_wide.set_pressed_no_signal(_game.overview)
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_card.visible = st.mode != JourneyState.Mode.ROAD and not _game.overview
	_settling = 3
	match st.mode:
		JourneyState.Mode.STOP: _stop_card(st)
		JourneyState.Mode.FORK: _fork_card(st)
		JourneyState.Mode.EVENING:
			_text("Темнеет", "Рядом сухое место под деревьями. До рассвета дорога никуда не денется.")
			_actions([["Встать на ночлег", _game.make_camp, true], ["Идти дальше", _game.walk_on, false]])
		JourneyState.Mode.CAMP:
			_text("Ночлег", "Костёр трещит, отряд спит.")
			_actions([["Поднять отряд раньше", st.wake, false]])
		JourneyState.Mode.END: _end_card(st)


func _stop_card(st: JourneyState) -> void:
	var p: Dictionary = _game.trip.places[st.place]
	_text(p["name"], p["text"])
	var acts: Array = [["К последней развилке" if _game.trip.is_last_fork(st.place) else "В путь", _game.go_on, true]]
	_add_common(acts, st)
	_actions(acts)


func _fork_card(st: JourneyState) -> void:
	var last: bool = _game.trip.is_last_fork(st.place)
	_text("Последняя развилка" if last else "Какой дорогой пойдём?", "Обе дороги уводят из края навсегда." if last else "")
	var row: BoxContainer = VBoxContainer.new() if _narrow else HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for id: String in _game.trip.choices(st.place):
		row.add_child(_road_button(id, st))
	_body.add_child(row)
	var acts: Array = [["Выберите дорогу" if _game.chosen == "" else ("Выйти из края навсегда" if last else "Идти этой дорогой"), _game.take_chosen, true]]
	if last:
		acts.append(["Вернуться в стан", _game.stay, false])
	_add_common(acts, st)
	var made: Array[Button] = _actions(acts)
	made[0].disabled = _game.chosen == ""


func _add_common(acts: Array, st: JourneyState) -> void:
	if st.can_camp():
		acts.append(["Встать на ночлег", _game.make_camp, false])
	if st.can_return():
		acts.append(["Вернуться к месту «%s»" % _game.trip.places[st.last_fork]["name"], st.go_back, false])


func _road_button(id: String, st: JourneyState) -> Control:
	var road: Dictionary = _game.trip.roads[id]
	var box: MarginContainer = MarginContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b: Button = UiLook.button("", func() -> void: _game.choose(id), true)
	b.set_pressed_no_signal(_game.chosen == id)
	b.accessibility_name = road["name"]
	box.add_child(b)
	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	pad.add_child(col)
	var kind: String = str(road["kind"])
	col.add_child(_line(road["name"], 18, true))
	col.add_child(_line("%s, около %s%s" % [kind.left(1).to_upper() + kind.substr(1), JourneyData.hours_text(float(road["hours"])), ". Уже пройдена" if st.route.has(id) else ""], 14, false, 0.78))
	col.add_child(_line(road["see"], 14))
	box.add_child(pad)
	return box


func _end_card(st: JourneyState) -> void:
	var names: Array = st.route.map(func(id: String) -> String: return _game.trip.roads[id]["name"])
	var days: int = st.day()
	_text("Впереди %s" % _game.trip.places[st.place]["name"], "Глава пройдена за %d %s, ночлегов: %d. Дороги похода: %s." % [days, JourneyData.plural(days, "день", "дня", "дней"), st.nights, ", ".join(names)])
	_actions([["Пройти другой дорогой", _game.restart, true], ["Посмотреть весь край", _game.toggle_overview, false]])


func _line(text: String, size: int, title: bool = false, alpha: float = 1.0) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if title:
		l.add_theme_font_override("font", load(UiLook.TITLE_FONT))
	l.modulate.a = alpha
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _text(title: String, text: String) -> void:
	_body.add_child(_line(title, 25, true))
	if text != "":
		_body.add_child(_line(text, 16))


func _actions(acts: Array) -> Array[Button]:
	var made: Array[Button] = []
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for a: Array in acts:
		var act: Callable = a[1]
		var b: Button = UiLook.button(a[0], func() -> void: act.call())
		if a[2]:
			b.add_theme_font_override("font", load(UiLook.TITLE_FONT))
			b.add_theme_font_size_override("font_size", 19)
		made.append(b)
		row.add_child(b)
	_body.add_child(row)
	return made


func present(screen: Vector2, density: float) -> void:
	_frames += 1
	_screen = screen
	_density = density
	var size: Vector2 = screen / density
	_root.scale = Vector2(density, density)
	_root.size = size
	if _narrow != (size.x < 640.0):
		_narrow = size.x < 640.0
		refresh()
	var st: JourneyState = _game.state
	var h: float = st.hour_of_day()
	_status.text = "День %d, %02d:%02d" % [st.day(), int(h), int(fposmod(h, 1.0) * 60.0)]
	_where.text = _game.trip.places[st.place]["name"] if st.mode == JourneyState.Mode.STOP or st.mode == JourneyState.Mode.FORK or st.mode == JourneyState.Mode.END or st.road == "" else str(_game.trip.roads[st.road]["name"])
	_tools.size = Vector2(minf(330.0, size.x - 190.0), 0)
	_tools.position = Vector2(size.x - _tools.size.x - 12.0, 12.0)
	_more.reset_size()
	_more.position = Vector2(size.x - _more.size.x - 12.0, _tools.position.y + _tools.size.y + 8.0)
	if _more.visible and _frames % 20 == 0:
		_fps.text = "Кадров в секунду: %d" % Engine.get_frames_per_second() + (", чёткость %d%%" % int(screen_quality() * 100.0) if screen_quality() < 1.0 else "")
	_place_card(size)
	_say_left = maxf(0.0, _say_left - get_process_delta_time())
	_say.modulate.a = smoothstep(0.0, 0.7, _say_left) * (1.0 - smoothstep(SAY_SECONDS - 0.5, SAY_SECONDS, _say_left)) if st.mode == JourneyState.Mode.ROAD else 0.0
	_say.size = Vector2(minf(size.x - 32.0, 620.0), 70)
	_say.position = Vector2((size.x - _say.size.x) * 0.5, size.y - _say.size.y - 26.0)


func screen_quality() -> float:
	return _game.screen_quality.quality


func _place_card(size: Vector2) -> void:
	if not _card.visible:
		return
	_settling = maxi(0, _settling - 1)
	_card.modulate.a = 1.0 if _settling == 0 else 0.0
	var wide: float = 900.0 if _game.state.mode == JourneyState.Mode.FORK else 620.0
	var w: float = minf(size.x - 16.0, wide)
	_body.custom_minimum_size.x = w - 30.0
	_scroll.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y, size.y * 0.72)
	_card.size = Vector2(w, 0)
	_card.position = Vector2((size.x - w) * 0.5, size.y - _card.size.y - 12.0)
