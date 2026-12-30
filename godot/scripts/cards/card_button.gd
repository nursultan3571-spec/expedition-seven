class_name CardButton
extends MarginContainer
## Кнопка карточки с подписью в несколько строк. act описан в Card.make_act().

signal used                      # нажали: щелчок и прочее, что не касается правил

var button: Button


func _init(act: Dictionary, title_size: int = 17) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button = UiLook.button("", func() -> void:
		used.emit()
		(act["do"] as Callable).call())
	button.accessibility_name = act["text"]
	button.disabled = act["off"]
	if act["main"] or act.get("on", false):
		button.add_theme_stylebox_override("normal", UiLook.box(Color(0.90, 0.76, 0.48, 0.97), Color(UiLook.INK, 0.6)))
		button.add_theme_stylebox_override("hover", UiLook.box(Color(0.95, 0.82, 0.55, 0.98), Color(UiLook.INK, 0.75)))
	elif act["bad"]:
		button.add_theme_stylebox_override("normal", UiLook.box(Color(0.94, 0.80, 0.70, 0.95), Color(CardParts.BAD, 0.6)))
	add_child(button)
	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for q: Array in [["left", 12], ["right", 12], ["top", 7], ["bottom", 7]]:
		pad.add_theme_constant_override("margin_" + q[0], q[1])
	add_child(pad)
	var col: VBoxContainer = CardParts.column(0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if act["off"]:
		col.modulate.a = 0.55
	pad.add_child(col)
	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(CardParts.line(act["text"], title_size, true))
	if act["tag"] != "":
		var t: Control = CardParts.chip(act["tag"], UiLook.GOLD.darkened(0.35))
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(t)
	col.add_child(head)
	if act["note"] != "":
		col.add_child(CardParts.line(act["note"], 14, false, 0.8))
	if act.get("see", "") != "":
		col.add_child(CardParts.line(act["see"], 14))
	if act.get("mark", "") != "":
		var m: Label = CardParts.line(act["mark"], 14, true)
		m.add_theme_color_override("font_color", CardParts.BAD)
		col.add_child(m)
