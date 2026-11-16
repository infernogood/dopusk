class_name OperatorUI
extends CanvasLayer

signal view_changed(item: String)
signal pause_requested
signal restart_requested
signal shift_requested(number: int)
@export var shift: ShiftController
@export var panel: ElevatorPanelController
var shift_number: int = 1
var shift_count: int = 1
var fax: FaxPrinter
var tutorial: PhoneTutorial
var tutorial_hint: Label
var floor_label: Label
var status: Label
var hint: Label
var modal: PanelContainer
var content: VBoxContainer
var current_item: String = ""
var paused: bool = false
var overlay: Control
var shade: ColorRect
var back_button: Button
var guidance_card: PanelContainer
var guidance_title: Label
var controls: HBoxContainer

const INK := Color("eeeeec")
const MUTED := Color("a3a3a0")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 20
	theme.set_color("font_color", "Label", INK)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill := Color("30302f")
		var edge := Color("62625e")
		if state == "hover":
			fill = Color("41413e")
			edge = Color("aaaaa3")
		elif state == "pressed":
			fill = Color("222221")
		elif state == "disabled":
			fill = Color("20201f")
			edge = Color("383836")
		elif state == "focus":
			fill = Color(0, 0, 0, 0)
			edge = Color("d1d1c9")
		theme.set_stylebox(state, "Button", _surface(fill, edge, 8, 16))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("777773"))
	theme.set_font_size("font_size", "Button", 19)
	var track := _surface(Color("20201f"), Color("20201f"), 3, 2)
	theme.set_stylebox("scroll", "VScrollBar", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", _surface(Color("646460"), Color("646460"), 3, 2))
	root.theme = theme
	var left := _hud_block(root, false)
	status = _hud_label(left)
	var right := _hud_block(root, true)
	floor_label = _hud_label(right, true)
	guidance_card = PanelContainer.new()
	guidance_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	guidance_card.offset_left = 24
	guidance_card.offset_top = -128
	guidance_card.offset_right = 484
	guidance_card.offset_bottom = -24
	guidance_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guidance_card.add_theme_stylebox_override("panel", _surface(Color(0.075, 0.075, 0.072, 0.96), Color("4c4c48"), 12, 16))
	root.add_child(guidance_card)
	var task_row := HBoxContainer.new()
	task_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_row.add_theme_constant_override("separation", 16)
	guidance_card.add_child(task_row)
	var task_text := VBoxContainer.new()
	task_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_text.add_theme_constant_override("separation", 6)
	task_row.add_child(task_text)
	guidance_title = Label.new()
	guidance_title.text = "ТЕКУЩАЯ ЗАДАЧА"
	guidance_title.add_theme_font_size_override("font_size", 19)
	task_text.add_child(guidance_title)
	tutorial_hint = Label.new()
	tutorial_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_hint.add_theme_font_size_override("font_size", 16)
	tutorial_hint.add_theme_color_override("font_color", MUTED)
	task_text.add_child(tutorial_hint)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom.offset_left = -490
	bottom.offset_right = -24
	bottom.offset_top = -110
	bottom.offset_bottom = -24
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	hint = Label.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", MUTED)
	bottom.add_child(hint)
	controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.add_theme_constant_override("separation", 10)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(controls)
	back_button = _button(controls, "Назад к столу", close)
	var pause_button := _button(controls, "", func() -> void: pause_requested.emit())
	pause_button.custom_minimum_size = Vector2(56, 56)
	pause_button.tooltip_text = "Пауза"
	pause_button.accessibility_name = "Пауза"
	pause_button.icon = _pause_icon()
	pause_button.add_theme_constant_override("icon_max_width", 22)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.02, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	modal = PanelContainer.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.offset_left = 80
	modal.offset_right = -80
	modal.offset_top = 65
	modal.offset_bottom = -65
	overlay.add_child(modal)
	modal.add_theme_stylebox_override("panel", _surface(Color(0.065, 0.065, 0.063, 0.97), Color("50504b"), 14, 26))
	var scroll := ScrollContainer.new()
	modal.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	scroll.add_child(content)
	get_viewport().size_changed.connect(_layout_modal)
	shift.changed.connect(refresh)
	refresh()

func _hud_block(parent: Control, right: bool) -> VBoxContainer:
	var plate := PanelContainer.new()
	plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	plate.offset_left = -268 if right else 24
	plate.offset_right = -24 if right else 268
	plate.offset_top = 24
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(plate)
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 5)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(block)
	return block

func _hud_label(parent: Node, right: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Noto Sans Mono", "monospace"])
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", INK)
	parent.add_child(label)
	return label

func _hud_rule(parent: Node) -> void:
	var line := HSeparator.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxLine.new()
	style.color = Color(0.5, 0.5, 0.48, 0.45)
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	parent.add_child(line)

func _button(parent: Node, text: String, action: Callable, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 48)
	button.disabled = disabled
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _label(text: String, size: int = 21, parent: Node = null) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	(content if parent == null else parent).add_child(label)
	return label

func open_item(item: String) -> void:
	if paused or (shift.phase == ShiftController.Phase.FINISHED and (not shift.closing_call_pending or item != "Телефон")) or item == "Журнал":
		return
	if item == "Заявка" and not shift.document_ready:
		hint.text = fax.guidance() if fax != null else "Сначала получите заявку."
		return
	current_item = item
	if tutorial != null:
		tutorial.visit(item)
	refresh()

func close() -> void:
	current_item = ""
	refresh()

func refresh() -> void:
	# The final shift signal arrives before the panel's action_taken signal closes it.
	if shift.phase == ShiftController.Phase.FINISHED and shift.closing_call_pending and current_item != "Телефон":
		current_item = ""
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	content.add_theme_constant_override("separation", 12 if paused else 18)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL if paused else Control.SIZE_FILL
	content.alignment = BoxContainer.ALIGNMENT_BEGIN
	shift_number = shift.shift_number
	shift_count = shift.shift_count
	status.text = "СМЕНА %d/%d" % [shift_number, shift_count]
	var request_floor := shift.current_request()
	floor_label.text = "ЭТАЖ: %d" % request_floor.floor_number if request_floor != null else "ЭТАЖ: —"
	hint.text = "" if current_item.is_empty() else "Esc / Назад к столу — закончить осмотр"
	tutorial_hint.text = tutorial.guidance() if tutorial != null and not paused else ""
	if tutorial != null and tutorial.active() and tutorial.answered and not tutorial.intro_complete and current_item == "Телефон" and not paused:
		tutorial_hint.text = "Диспетчер на линии • «Продолжить» — следующая реплика"
	tutorial_hint.visible = not tutorial_hint.text.is_empty()
	if fax != null and shift.phase == ShiftController.Phase.REQUEST and not shift.document_ready and not paused and (tutorial == null or not tutorial.active()):
		tutorial_hint.text = fax.guidance()
		tutorial_hint.visible = not tutorial_hint.text.is_empty()
	var blocking := paused or (shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending)
	back_button.visible = not current_item.is_empty() and not blocking
	guidance_card.visible = tutorial_hint.visible and not blocking
	guidance_title.text = "Получить заявку" if shift.phase == ShiftController.Phase.REQUEST else "ТЕКУЩАЯ ЗАДАЧА"
	controls.visible = not blocking
	hint.visible = not blocking
	var wide := blocking
	overlay.visible = wide or current_item == "Телефон"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP if wide else Control.MOUSE_FILTER_IGNORE
	shade.visible = wide
	_layout_modal()
	view_changed.emit("" if shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending else current_item)
	if not overlay.visible:
		return
	if paused:
		var pause_mark := TextureRect.new()
		pause_mark.texture = _pause_icon()
		pause_mark.custom_minimum_size = Vector2(32, 32)
		pause_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pause_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pause_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(pause_mark)
		var title := _label("СМЕНА ПРИОСТАНОВЛЕНА", 24)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var header_gap := Control.new()
		header_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(header_gap)
		_button(content, "Продолжить", func() -> void: pause_requested.emit())
		_button(content, "Начать смену заново", func() -> void: restart_requested.emit())
		if shift.has_shift(2) and shift_number == 1:
			_button(content, "Перейти к смене 2", func() -> void: shift_requested.emit(2))
		elif shift.has_shift(1) and shift_number == 2:
			_button(content, "Вернуться к смене 1", func() -> void: shift_requested.emit(1))
		var bottom_gap := Control.new()
		bottom_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(bottom_gap)
		return
	if shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending:
		_heading("СМЕНА ЗАВЕРШЕНА", "document")
		_label("Оценка: " + shift.assessment(), 24)
		_summary()
		if shift_number == 1 and shift.has_shift(2):
			_button(content, "Перейти к смене 2", func() -> void: shift_requested.emit(2))
		_button(content, "Начать новую смену", func() -> void: restart_requested.emit())
		_label("РАЗБОР ЗАЯВОК", 24)
		for record: DeliveryRecord in shift.journal:
			_record_card(record)
		return
	_heading(current_item.to_upper(), "")
	match current_item:
		"Телефон":
			if tutorial != null:
				var speech := _label(tutorial.phone_text(), 22)
				speech.add_theme_constant_override("line_spacing", 6)
				if shift.closing_call_pending:
					_button(content, "Завершить разговор", tutorial.finish_call)
				elif tutorial.active():
					if not tutorial.intro_complete:
						var footer := HBoxContainer.new()
						footer.add_theme_constant_override("separation", 16)
						content.add_child(footer)
						var page := _label("Инструктаж %d / %d" % [tutorial.page + 1, tutorial.intro_lines().size()], 16, footer)
						page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						page.size_flags_vertical = Control.SIZE_SHRINK_CENTER
						page.add_theme_color_override("font_color", MUTED)
						var advance := _button(footer, "Приступить" if tutorial.page == tutorial.intro_lines().size() - 1 else "Продолжить", tutorial.advance)
						advance.custom_minimum_size.x = 230
						advance.icon = load("res://assets/ui/arrow.svg")
						advance.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
						advance.add_theme_constant_override("icon_max_width", 18)
						advance.add_theme_stylebox_override("normal", _surface(Color("373734"), Color("86867e"), 8, 16))

			else:
				_label("Линия свободна. Управление лифтом находится на отдельном пульте.")
	var secondary := HBoxContainer.new()
	secondary.alignment = BoxContainer.ALIGNMENT_END
	secondary.add_theme_constant_override("separation", 12)
	content.add_child(secondary)
	if tutorial != null and tutorial.active():
		_secondary_button(secondary, "Пропустить обучение", tutorial.skip)
	_secondary_button(secondary, "Закрыть", close)


func _summary() -> void:
	_label("Проверено: %d / %d • верных решений: %d
Ошибок: %d • ошибочных допусков: %d • ошибочных отказов: %d" % [shift.journal.size(), shift.requests.size(), shift.score, shift.error_count(true) + shift.error_count(false), shift.error_count(true), shift.error_count(false)], 21)

func _record_card(record: DeliveryRecord) -> void:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("20201e")
	style.border_color = Color("666660") if record.correct else Color("aaaaa0")
	style.set_corner_radius_all(8)
	style.set_border_width_all(1)
	style.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", style)
	content.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	_label("№ %s • %s" % [record.request.request_id, record.outcome()], 23, column)
	_label("Решение: %s • %s" % ["допустить" if record.allowed else "отклонить", record.route()], 20, column)
	var request := record.request
	_label("%s • этаж %d
По заявке: %s, %d мест, %.1f–%.1f кг
Прибыло: %s, %d мест, %.1f кг" % [request.sender, request.floor_number, request.expected_type, request.expected_count, request.min_mass, request.max_mass, request.actual_type, request.actual_count, request.actual_mass], 18, column)
	_label(record.explanation(), 18, column)


func _surface(fill: Color, edge: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style

func _badge(parent: Node, icon: String, side: int) -> void:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(side, side)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", _surface(Color("30302d"), Color("55554f"), 9, 10))
	parent.add_child(badge)
	var image := TextureRect.new()
	image.texture = load("res://assets/ui/%s.svg" % icon)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(image)

func _heading(title: String, icon: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	if not icon.is_empty():
		_badge(row, icon, 52)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	var heading := _label(title, 29, column)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans", "Noto Sans", "sans-serif"])
	font.font_weight = 700
	heading.add_theme_font_override("font", font)
	_hud_rule(column)

func _secondary_button(parent: Node, caption: String, action: Callable) -> void:
	var button := _button(parent, caption, action)
	button.custom_minimum_size = Vector2(120, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", MUTED)
	# Every state uses identical padding so hover never clips the caption.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var fill := Color(0, 0, 0, 0)
		var edge := Color("55554f")
		if state in ["hover", "hover_pressed"]:
			fill = Color("41413e")
			edge = Color("aaaaa3")
		elif state == "pressed":
			fill = Color("222221")
		elif state == "focus":
			edge = INK
		button.add_theme_stylebox_override(state, _surface(fill, edge, 8, 16))

func _pause_icon() -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><g fill="#eeeeec"><rect x="5" y="3" width="5" height="18" rx="1"/><rect x="14" y="3" width="5" height="18" rx="1"/></g></svg>')
	return ImageTexture.create_from_image(image)

func _layout_modal() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if paused:
		var width := minf(500.0, viewport_size.x - 48.0)
		var height := minf(460.0, viewport_size.y - 48.0)
		modal.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		modal.offset_left = -width / 2.0
		modal.offset_right = width / 2.0
		modal.offset_top = -height / 2.0
		modal.offset_bottom = height / 2.0
	elif shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending:
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modal.offset_left = 80
		modal.offset_right = -80
		modal.offset_top = 65
		modal.offset_bottom = -65
	else:
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modal.anchor_left = 1.0
		modal.offset_left = -minf(600.0, viewport_size.x - 48.0)
		modal.offset_right = -24
		modal.offset_top = 140
		modal.offset_bottom = -132
