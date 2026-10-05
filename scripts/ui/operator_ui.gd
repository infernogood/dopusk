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
@export var operator_number: int = 12
@export_range(0, 23) var start_hour: int = 23
@export_range(0, 59) var start_minute: int = 0
var fax: FaxPrinter
var tutorial: PhoneTutorial
var tutorial_hint: Label
var clock_seconds: float = 0.0
var clock_label: Label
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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 20
	root.theme = theme
	var left := _hud_block(root, false)
	status = _hud_label(left)
	_hud_rule(left)
	_hud_label(left).text = "ОПЕРАТОР №%02d" % operator_number
	var right := _hud_block(root, true)
	floor_label = _hud_label(right, true)
	_hud_rule(right)
	clock_label = _hud_label(right, true)
	reset_clock()
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -110
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	tutorial_hint = Label.new()
	tutorial_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_hint.add_theme_color_override("font_color", Color("e0c693"))
	bottom.add_child(tutorial_hint)
	hint = Label.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(hint)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(bar)
	back_button = _button(bar, "Назад к столу", close)
	_button(bar, "Пауза", func() -> void: pause_requested.emit())
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	shade = ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.03, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	modal = PanelContainer.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.offset_left = 80
	modal.offset_right = -80
	modal.offset_top = 65
	modal.offset_bottom = -65
	overlay.add_child(modal)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("18282b")
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	modal.add_theme_stylebox_override("panel", style)
	var scroll := ScrollContainer.new()
	modal.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	shift.changed.connect(refresh)
	refresh()

func _hud_block(parent: Control, right: bool) -> VBoxContainer:
	var block := VBoxContainer.new()
	block.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	block.offset_left = -294 if right else 26
	block.offset_right = -26 if right else 294
	block.offset_top = 30
	block.offset_bottom = 112
	block.add_theme_constant_override("separation", 3)
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(block)
	return block

func _hud_label(parent: Node, right: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Noto Sans Mono", "monospace"])
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("aeb5ac"))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label

func _hud_rule(parent: Node) -> void:
	var line := HSeparator.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxLine.new()
	style.color = Color(0.65, 0.69, 0.64, 0.45)
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	parent.add_child(line)

func reset_clock() -> void:
	var definition := shift.current_definition()
	var hour := definition.start_hour if definition != null else start_hour
	var minute := definition.start_minute if definition != null else start_minute
	clock_seconds = float(hour * 3600 + minute * 60)
	_update_clock()

func _process(delta: float) -> void:
	if not get_tree().paused and shift.phase != ShiftController.Phase.FINISHED:
		clock_seconds += delta
	_update_clock()

func _update_clock() -> void:
	var minutes := int(clock_seconds / 60.0) % (24 * 60)
	clock_label.text = "%02d:%02d" % [minutes / 60, minutes % 60]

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
	var wide := blocking
	overlay.visible = wide or current_item == "Телефон"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP if wide else Control.MOUSE_FILTER_IGNORE
	shade.visible = wide
	modal.anchor_left = 0.0 if wide else 0.59
	modal.offset_top = 65 if wide else 124
	modal.offset_left = 80 if wide else 0
	modal.offset_right = -80 if wide else -20
	modal.offset_bottom = -65 if blocking else -175
	view_changed.emit("" if shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending else current_item)
	if not overlay.visible:
		return
	if paused:
		_label("СМЕНА ПРИОСТАНОВЛЕНА", 30)
		_label("Движение лифта остановлено.")
		_button(content, "Продолжить", func() -> void: pause_requested.emit())
		_button(content, "Начать смену заново", func() -> void: restart_requested.emit())
		if shift.has_shift(2) and shift_number == 1:
			_button(content, "Перейти к смене 2", func() -> void: shift_requested.emit(2))
		elif shift.has_shift(1) and shift_number == 2:
			_button(content, "Вернуться к смене 1", func() -> void: shift_requested.emit(1))
		_label("Переключение начнёт выбранную смену заново.", 18)
		return
	if shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending:
		_label("СМЕНА ЗАВЕРШЕНА", 30)
		_label("Оценка: " + shift.assessment(), 24)
		_summary()
		if shift_number == 1 and shift.has_shift(2):
			_button(content, "Перейти к смене 2", func() -> void: shift_requested.emit(2))
		_button(content, "Начать новую смену", func() -> void: restart_requested.emit())
		_label("РАЗБОР ЗАЯВОК", 24)
		for record: DeliveryRecord in shift.journal:
			_record_card(record)
		return
	_label(current_item.to_upper(), 30)
	match current_item:
		"Телефон":
			if tutorial != null:
				_label(tutorial.phone_text(), 23)
				if shift.closing_call_pending:
					_button(content, "Завершить разговор", tutorial.finish_call)
				elif tutorial.active():
					if not tutorial.intro_complete:
						_label("Инструктаж %d / %d" % [tutorial.page + 1, tutorial.intro_lines().size()], 18)
						_button(content, "Приступить" if tutorial.page == tutorial.intro_lines().size() - 1 else "Продолжить", tutorial.advance)
					_button(content, "Пропустить обучение", tutorial.skip)
			else:
				_label("Линия свободна. Управление лифтом находится на отдельном пульте.")
	_button(content, "Закрыть", close)


func _summary() -> void:
	_label("Проверено: %d / %d • верных решений: %d
Ошибок: %d • ошибочных допусков: %d • ошибочных отказов: %d" % [shift.journal.size(), shift.requests.size(), shift.score, shift.error_count(true) + shift.error_count(false), shift.error_count(true), shift.error_count(false)], 21)

func _record_card(record: DeliveryRecord) -> void:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("122023")
	style.border_color = Color("6d9d81") if record.correct else Color("c47865")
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
