class_name JourneyHud
extends CanvasLayer
## Всё поверх карты: часы, припасы, кнопки, тихие реплики. Карточку рисует CardView, бой — BattleStage.
## Размеры в точках экрана, на плотных экранах всё крупнее.

const SAY_SECONDS: float = 4.6

var cards: CardView
var bare: bool = false           # без часов и кнопок: сверху чужая панель высотой top
var top: float = 0.0

var _game: Journey
var _root: Control
var _status_box: PanelContainer
var _status_rows: Array[BoxContainer] = []      # две пары: часы с местом, припасы с усталостью
var _status: Label
var _where: Label
var _goods: Label
var _tired: ProgressBar
var _tools: HFlowContainer
var _speeds: Dictionary[float, Button] = {}
var _pace: Button                # на телефоне одна кнопка темпа вместо трёх
var _wide: Button
var _party: Button
var _menu: Button
var _rise: Button
var _fps: Label
var _say: Label
var _title: VistaTitle
var _hush: float = 0.0           # во время раскрытия часов и кнопок нет
var _say_left: float = 0.0
var _screen: Vector2 = Vector2(1280, 760)
var _density: float = 1.0
var _frames: int = 0


func setup(game: Journey) -> void:
	_game = game
	layer = 5
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiLook.theme()
	add_child(_root)
	_build_status()
	_build_tools()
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
	_title = VistaTitle.new()
	_root.add_child(_title)
	_rise = UiLook.button("Поднять отряд", func() -> void: _game.session.state.get_up())
	_rise.visible = false
	_root.add_child(_rise)
	cards = CardView.new()
	_root.add_child(cards)


func _build_status() -> void:
	_status_box = PanelContainer.new()
	_status_box.position = Vector2(12, 12)
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: VBoxContainer = CardParts.column(0)
	_status_box.add_child(col)
	for i: int in 2:
		_status_rows.append(BoxContainer.new())
		col.add_child(_status_rows[i])
	_status = CardParts.line("", 20, true)
	_where = CardParts.line("", 14)
	_goods = CardParts.line("", 14)
	for l: Label in [_status, _where, _goods]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		_status_rows[1 if l == _goods else 0].add_child(l)
	var row: Control = CardParts.bar("Усталость", 0.0, UiLook.GOLD, "  ")
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(row.get_child(0) as Label).custom_minimum_size.x = 0
	_tired = row.get_child(1)
	_tired.custom_minimum_size.x = 40
	row.get_child(2).free()
	_status_rows[1].add_child(row)
	_root.add_child(_status_box)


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
	_pace = UiLook.button("×1", func() -> void: _game.set_speed(Journey.SPEEDS[(Journey.SPEEDS.find(_game.speed) + 1) % Journey.SPEEDS.size()]))
	_pace.tooltip_text = "Темп дороги"
	_tools.add_child(_pace)
	_wide = UiLook.button("Весь край", _game.toggle_overview, true)
	_tools.add_child(_wide)
	_party = UiLook.button("Отряд", _game.open_party)
	_tools.add_child(_party)
	_menu = UiLook.button("Меню", _game.open_menu)
	_tools.add_child(_menu)
	_root.add_child(_tools)


func say(text: String) -> void:
	_say.text = text
	_say_left = SAY_SECONDS


## Бой показываем под часами и карточками.
func add_stage(stage: BattleStage) -> void:
	_root.add_child(stage)
	_root.move_child(stage, 0)


## Картина привала: над картой, под всем остальным.
func add_picture(p: Control) -> void:
	_root.add_child(p)
	_root.move_child(p, 0)


## Свободное место между часами и карточкой, в точках интерфейса.
func free_area() -> Rect2:
	var size: Vector2 = _screen / _density
	var from: float = header() / _density
	return Rect2(0, from, size.x, maxf(size.y * 0.25, size.y - from - maxf(cards.covered(), _rise.size.y + 36.0 if _rise.visible else 0.0)))


## Блоки для карточки меню: громкость и кадры в секунду.
func menu_blocks() -> Array[Callable]:
	return [_volume_block, _fps_block]


func _volume_block() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = CardParts.line("Громкость")
	l.size_flags_horizontal = Control.SIZE_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(l)
	var s: HSlider = HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = _game.volume
	s.custom_minimum_size = Vector2(160, 40)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.accessibility_name = "Громкость"
	s.value_changed.connect(_game.set_volume)
	row.add_child(s)
	return row


func _fps_block() -> Control:
	_fps = CardParts.line("", 14, false, 0.8)
	return _fps


## Сколько точек экрана снизу занято карточкой.
func covered() -> float:
	return cards.covered() * _density


## Сколько точек экрана сверху занято часами и кнопками.
func header() -> float:
	if bare:
		return top * _density
	return (maxf(_tools.position.y + _tools.size.y, _status_box.position.y + _status_box.size.y) + 6.0) * _density if _tools.visible or _status_box.visible else 0.0


func refresh() -> void:
	for k: float in _speeds:
		_speeds[k].set_pressed_no_signal(is_equal_approx(_game.speed, k))
	_pace.text = "×%d" % int(_game.speed)
	_wide.set_pressed_no_signal(_game.overview)


func present(screen: Vector2, density: float) -> void:
	_frames += 1
	_screen = screen
	_density = density
	var size: Vector2 = screen / density
	_root.scale = Vector2(density, density)
	_root.size = size
	var game: Session = _game.session
	var st: JourneyState = game.state
	var asleep: bool = st.camp != null and st.camp.asleep
	var show: VistaShow = _game.vista.show
	var watching: bool = show != null and show.is_on()
	_hush = move_toward(_hush, 1.0 if watching and show.phase != VistaShow.Phase.RISE else 0.0, get_process_delta_time() * 2.5)
	_title.present(show.info["title"] if watching else "", VistaTitle.power_at(show.info, show.time) if watching and show.phase == VistaShow.Phase.GAZE else 0.0, size, 0.60)
	_status_box.visible = game.live and _hush < 1.0 and not bare
	_tools.visible = game.live and not bare and game.battle == null and not asleep and _hush < 1.0
	_tools.modulate.a = 1.0 - _hush
	if game.live:
		_fill_status(st)
	_menu.disabled = not _game.deck.is_free()
	_party.disabled = _menu.disabled or st.party.heroes.is_empty()
	_arrange_top(size)
	_rise.visible = asleep
	_rise.reset_size()
	_rise.position = Vector2((size.x - _rise.size.x) * 0.5, size.y - _rise.size.y - 26.0)
	if is_instance_valid(_fps) and _frames % 20 == 0:
		_fps.text = "Кадров в секунду: %d" % Engine.get_frames_per_second() + (", чёткость %d%%" % int(_game.screen_quality.quality * 100.0) if _game.screen_quality.quality < 1.0 else "")
	cards.place(size)
	cards.visible = cards.card != null and not _game.overview
	# высокая карточка закрывает часы и кнопки целиком, а не наполовину
	var free: float = 0.0 if cards.reaches(_status_box.position.y + _status_box.size.y) else 1.0
	_status_box.modulate.a = free * (1.0 - _hush)
	_tools.visible = _tools.visible and free > 0.0
	_say_left = maxf(0.0, _say_left - get_process_delta_time())
	_say.modulate.a = smoothstep(0.0, 0.7, _say_left) * (1.0 - smoothstep(SAY_SECONDS - 0.5, SAY_SECONDS, _say_left)) if st.mode == JourneyState.Mode.ROAD and cards.card == null and game.battle == null and not watching else 0.0
	_say.size = Vector2(minf(size.x - 32.0, 620.0), 70)
	_say.position = Vector2((size.x - _say.size.x) * 0.5, size.y - _say.size.y - 26.0)


## Часы слева, кнопки справа. На телефоне часы в две строки во всю ширину, кнопки под ними.
func _arrange_top(size: Vector2) -> void:
	var narrow: bool = size.x < 640.0
	for r: BoxContainer in _status_rows:
		r.vertical = not narrow
		r.add_theme_constant_override("separation", 14 if narrow else 0)
	_pace.visible = narrow
	for b: Button in _speeds.values():
		b.visible = not narrow
	_status_box.reset_size()
	if narrow:
		_status_box.size.x = size.x - 24.0
		_tools.size = Vector2(size.x - 24.0, 0)
		_tools.position = Vector2(12.0, _status_box.position.y + _status_box.size.y + 6.0)
	else:
		_tools.size = Vector2(minf(480.0, size.x - _status_box.size.x - 34.0), 0)
		_tools.position = Vector2(size.x - _tools.size.x - 12.0, 12.0)


func _fill_status(st: JourneyState) -> void:
	_status.text = "День %d, %s" % [st.day(), Words.clock(st.hour)]
	_where.text = st.where()
	_goods.text = "Еда %d  Монеты %d  Лекарства %d" % [st.party.food, st.party.coin, st.party.med]
	_tired.value = st.party.fatigue()
	_party.text = "Отряд %d/%d" % [st.party.heroes.size(), Party.MOST]
