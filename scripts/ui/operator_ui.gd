class_name OperatorUI
extends CanvasLayer

signal view_changed(item: String)
signal pause_requested
signal restart_requested
signal menu_requested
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
var pause_button: Button
var guidance_card: PanelContainer
var guidance_title: Label
var controls: HBoxContainer
var left_plate: PanelContainer
var right_plate: PanelContainer
var bottom_box: VBoxContainer
var hud_font: Font
var body_font: Font
var heading_font: Font
var ui_scale: float = 1.0
var safe: Dictionary = {"l": 0.0, "t": 0.0, "r": 0.0, "b": 0.0}
var font_mode: String = "default"
var ui_root: Control
var phone_card: VBoxContainer

const INK := UiTheme.INK
const MUTED := UiTheme.MUTED
const BASE_VIEWPORT := UiTheme.BASE_VIEWPORT
## Минимальный размер сенсорной цели в базовых пикселях (48 dp на устройстве).
const MIN_TOUCH := UiTheme.MIN_TOUCH
const SETTINGS_SERVICE := "/root/UiSettings"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Шаблоны Авроры собираются с fontconfig=no, поэтому системные шрифты
	# недоступны: только .ttf из res://assets/fonts (UiTheme.fonts).
	_reload_fonts(_settings_font())
	_refresh_metrics()
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)
	_apply_theme()
	left_plate = _hud_plate(ui_root, false)
	status = _hud_label(left_plate, false)
	right_plate = _hud_plate(ui_root, true)
	floor_label = _hud_label(right_plate, true)
	guidance_card = PanelContainer.new()
	guidance_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	guidance_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guidance_card.add_theme_stylebox_override("panel", _surface(Color(0.075, 0.075, 0.072, 0.96), Color("4c4c48"), 12, 16))
	ui_root.add_child(guidance_card)
	var task_row := HBoxContainer.new()
	task_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_row.add_theme_constant_override("separation", _fs(16))
	guidance_card.add_child(task_row)
	var task_text := VBoxContainer.new()
	task_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_text.add_theme_constant_override("separation", _fs(6))
	task_row.add_child(task_text)
	guidance_title = Label.new()
	guidance_title.text = tr("ТЕКУЩАЯ ЗАДАЧА")
	guidance_title.add_theme_font_size_override("font_size", _fs(19))
	task_text.add_child(guidance_title)
	tutorial_hint = Label.new()
	tutorial_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_hint.add_theme_font_size_override("font_size", _fs(16))
	tutorial_hint.add_theme_color_override("font_color", MUTED)
	task_text.add_child(tutorial_hint)
	bottom_box = VBoxContainer.new()
	bottom_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bottom_box)
	hint = Label.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", _fs(15))
	hint.add_theme_color_override("font_color", MUTED)
	bottom_box.add_child(hint)
	controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.add_theme_constant_override("separation", _fs(10))
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_box.add_child(controls)
	back_button = _button(controls, tr("Назад к столу"), close)
	pause_button = _button(controls, "", func() -> void: pause_requested.emit())
	pause_button.custom_minimum_size = Vector2(maxf(_px(56.0), MIN_TOUCH), maxf(_px(56.0), MIN_TOUCH))
	pause_button.tooltip_text = tr("Пауза")
	pause_button.accessibility_name = tr("Пауза")
	pause_button.icon = _pause_icon()
	pause_button.add_theme_constant_override("icon_max_width", int(_px(22.0)))
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(overlay)
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.02, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	modal = PanelContainer.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(modal)
	modal.add_theme_stylebox_override("panel", _surface(Color(0.065, 0.065, 0.063, 0.97), Color("50504b"), 14, 26))
	var scroll := ScrollContainer.new()
	modal.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", _fs(18))
	scroll.add_child(content)
	get_viewport().size_changed.connect(_on_viewport_resized)
	shift.changed.connect(refresh)
	var settings := get_node_or_null(SETTINGS_SERVICE)
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(_on_settings_changed)
	_apply_layout()
	refresh()


## Реакция на смену языка/шрифта в настройках: шрифт и тексты без перезагрузки.
func _on_settings_changed() -> void:
	apply_fonts(_settings_font())
	_apply_layout()


func _settings_font() -> String:
	var settings := get_node_or_null(SETTINGS_SERVICE)
	if settings != null and "font" in settings:
		return str(settings.font)
	return "default"

## Перезагружает шрифты подписи/текста/заголовков для режима `default|pixel`.
## Никаких системных шрифтов: только .ttf из res://assets/fonts.
func _reload_fonts(mode: String) -> void:
	font_mode = mode if mode in ["default", "pixel"] else "default"
	var set: Dictionary = UiTheme.fonts(font_mode)
	hud_font = set.get("mono") as Font
	body_font = set.get("sans") as Font
	heading_font = set.get("bold") as Font


## Горячая смена шрифта всего интерфейса без перезагрузки сцены.
func apply_fonts(mode: String) -> void:
	_reload_fonts(mode)
	_apply_theme()
	_apply_font_sizes()
	refresh()


func _apply_theme() -> void:
	if ui_root == null:
		return
	var theme := Theme.new()
	if body_font != null:
		theme.default_font = body_font
	theme.default_font_size = _fs(20)
	theme.set_color("font_color", "Label", INK)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "Button", UiTheme.button(state, ui_scale, 16.0))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("777773"))
	theme.set_font_size("font_size", "Button", _fs(19))
	var track := UiTheme.button("disabled", ui_scale, 2.0, 3)
	track.bg_color = Color("20201f")
	track.border_color = Color("20201f")
	theme.set_stylebox("scroll", "VScrollBar", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab := UiTheme.button("normal", ui_scale, 2.0, 3)
		grab.bg_color = Color("646460")
		grab.border_color = Color("646460")
		theme.set_stylebox(state, "VScrollBar", grab)
	ui_root.theme = theme


func _fs(base_size: int) -> int:
	return maxi(12, int(round(float(base_size) * ui_scale)))

func _px(value: float) -> float:
	return value * ui_scale

func _refresh_metrics() -> void:
	var viewport_size := get_viewport().get_visible_rect().size if is_inside_tree() else BASE_VIEWPORT
	ui_scale = UiTheme.scale_for(viewport_size)
	safe = UiTheme.safe_insets(viewport_size)

## Отступы безопасной зоны в координатах вьюпорта (реализация — в UiTheme).
func _safe_insets() -> Dictionary:
	return UiTheme.safe_insets(get_viewport().get_visible_rect().size)

func _on_viewport_resized() -> void:
	_refresh_metrics()
	_apply_layout()
	refresh()

func _apply_layout() -> void:
	if status == null or guidance_card == null or bottom_box == null:
		return
	var margin := _px(24.0)
	var left: float = safe["l"] + margin
	var top: float = safe["t"] + margin
	var right: float = safe["r"] + margin
	var bottom: float = safe["b"] + margin
	if left_plate != null:
		left_plate.offset_left = left
		left_plate.offset_right = left + _px(244.0)
		left_plate.offset_top = top
	if right_plate != null:
		right_plate.offset_left = -(right + _px(244.0))
		right_plate.offset_right = -right
		right_plate.offset_top = top
	guidance_card.offset_left = left
	guidance_card.offset_right = left + _px(460.0)
	guidance_card.offset_top = -(bottom + _px(104.0))
	guidance_card.offset_bottom = -bottom
	bottom_box.offset_left = -(right + _px(466.0))
	bottom_box.offset_right = -right
	bottom_box.offset_top = -(bottom + _px(86.0))
	bottom_box.offset_bottom = -bottom
	if back_button != null:
		back_button.custom_minimum_size = Vector2(maxf(_px(150.0), 96.0), maxf(_px(48.0), MIN_TOUCH))
	if pause_button != null:
		pause_button.custom_minimum_size = Vector2(maxf(_px(56.0), MIN_TOUCH), maxf(_px(56.0), MIN_TOUCH))
	_apply_font_sizes()
	_layout_modal()

func _apply_font_sizes() -> void:
	if status == null:
		return
	for label: Label in [status, floor_label]:
		if hud_font != null:
			label.add_theme_font_override("font", hud_font)
		label.add_theme_font_size_override("font_size", _fs(22))
	hint.add_theme_font_size_override("font_size", _fs(15))
	guidance_title.add_theme_font_size_override("font_size", _fs(19))
	tutorial_hint.add_theme_font_size_override("font_size", _fs(16))

func _hud_plate(parent: Control, right: bool) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(plate)
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", _fs(5))
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(block)
	return plate

func _hud_label(plate: PanelContainer, right: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	if hud_font != null:
		label.add_theme_font_override("font", hud_font)
	label.add_theme_font_size_override("font_size", _fs(22))
	label.add_theme_color_override("font_color", INK)
	plate.get_child(0).add_child(label)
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
	button.custom_minimum_size = Vector2(maxf(_px(150.0), 96.0), maxf(_px(48.0), MIN_TOUCH))
	button.disabled = disabled
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _label(text: String, size: int = 21, parent: Node = null) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(size))
	(content if parent == null else parent).add_child(label)
	return label

func open_item(item: String) -> void:
	if paused or (shift.phase == ShiftController.Phase.FINISHED and (not shift.closing_call_pending or item != "Телефон")) or item == "Журнал":
		return
	if item == "Заявка" and not shift.document_ready:
		hint.text = fax.guidance() if fax != null else tr("Сначала получите заявку.")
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
	content.add_theme_constant_override("separation", _fs(12 if paused else 18))
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL if paused else Control.SIZE_FILL
	content.alignment = BoxContainer.ALIGNMENT_BEGIN
	shift_number = shift.shift_number
	shift_count = shift.shift_count
	status.text = tr("СМЕНА %d/%d") % [shift_number, shift_count]
	var request_floor := shift.current_request()
	floor_label.text = tr("ЭТАЖ: %d") % request_floor.floor_number if request_floor != null else tr("ЭТАЖ: —")
	var touch_ui := DisplayServer.is_touchscreen_available()
	hint.text = "" if current_item.is_empty() else (tr("Назад к столу — закончить осмотр") if touch_ui else tr("Esc / Назад к столу — закончить осмотр"))
	tutorial_hint.text = tutorial.guidance() if tutorial != null and not paused else ""
	if tutorial != null and tutorial.active() and tutorial.answered and not tutorial.intro_complete and current_item == "Телефон" and not paused:
		tutorial_hint.text = tr("Диспетчер на линии • «Продолжить» — следующая реплика")
	tutorial_hint.visible = not tutorial_hint.text.is_empty()
	if fax != null and shift.phase == ShiftController.Phase.REQUEST and not shift.document_ready and not paused and (tutorial == null or not tutorial.active()):
		tutorial_hint.text = fax.guidance()
		tutorial_hint.visible = not tutorial_hint.text.is_empty()
	var blocking := paused or (shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending)
	back_button.visible = not current_item.is_empty() and not blocking
	guidance_card.visible = tutorial_hint.visible and not blocking
	guidance_title.text = tr("Получить заявку") if shift.phase == ShiftController.Phase.REQUEST else tr("ТЕКУЩАЯ ЗАДАЧА")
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
		pause_mark.custom_minimum_size = Vector2(_px(32.0), _px(32.0))
		pause_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pause_mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pause_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(pause_mark)
		var title := _label(tr("СМЕНА ПРИОСТАНОВЛЕНА"), 24)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var header_gap := Control.new()
		header_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(header_gap)
		_button(content, tr("Продолжить"), func() -> void: pause_requested.emit())
		_button(content, tr("Начать смену заново"), func() -> void: restart_requested.emit())
		if shift.has_shift(2) and shift_number == 1:
			_button(content, tr("Перейти к смене 2"), func() -> void: shift_requested.emit(2))
		elif shift.has_shift(1) and shift_number == 2:
			_button(content, tr("Вернуться к смене 1"), func() -> void: shift_requested.emit(1))
		_button(content, tr("Главное меню"), func() -> void: menu_requested.emit())
		var bottom_gap := Control.new()
		bottom_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(bottom_gap)
		return
	if shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending:
		_heading(tr("СМЕНА ЗАВЕРШЕНА"), "document")
		_label(tr("Оценка: ") + shift.assessment(), 24)
		_summary()
		if shift_number == 1 and shift.has_shift(2):
			_button(content, tr("Перейти к смене 2"), func() -> void: shift_requested.emit(2))
		_button(content, tr("Начать новую смену"), func() -> void: restart_requested.emit())
		_label(tr("РАЗБОР ЗАЯВОК"), 24)
		for record: DeliveryRecord in shift.journal:
			_record_card(record)
		return
	_heading(tr(current_item).to_upper(), "")
	match current_item:
		"Телефон":
			_phone_header()
			if tutorial != null:
				var speech := _label(tutorial.phone_text(), 22)
				speech.add_theme_constant_override("line_spacing", _fs(6))
				if shift.closing_call_pending:
					_button(content, tr("Завершить разговор"), tutorial.finish_call)
				elif tutorial.active():
					if not tutorial.intro_complete:
						var footer := HBoxContainer.new()
						footer.add_theme_constant_override("separation", _fs(16))
						content.add_child(footer)
						var page := _label(tr("Инструктаж %d / %d") % [tutorial.page + 1, tutorial.intro_lines().size()], 16, footer)
						page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						page.size_flags_vertical = Control.SIZE_SHRINK_CENTER
						page.add_theme_color_override("font_color", MUTED)
						var advance := _button(footer, tr("Приступить") if tutorial.page == tutorial.intro_lines().size() - 1 else tr("Продолжить"), tutorial.advance)
						advance.custom_minimum_size.x = maxf(_px(230.0), 160.0)
						advance.icon = load("res://assets/ui/arrow.svg")
						advance.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
						# Шеврон не должен упираться в рамку.
						advance.add_theme_constant_override("h_separation", int(_px(18.0)))
						advance.add_theme_constant_override("icon_max_width", int(_px(18.0)))
						advance.add_theme_stylebox_override("normal", _surface(Color("373734"), Color("86867e"), 8, 16))

			else:
				_label(tr("Линия свободна. Управление лифтом находится на отдельном пульте."))
	var secondary := HBoxContainer.new()
	secondary.alignment = BoxContainer.ALIGNMENT_END
	secondary.add_theme_constant_override("separation", _fs(12))
	content.add_child(secondary)
	if tutorial != null and tutorial.active():
		_secondary_button(secondary, tr("Пропустить обучение"), tutorial.skip)
	_secondary_button(secondary, tr("Закрыть"), close)


func _summary() -> void:
	_label(tr("Проверено: %d / %d • верных решений: %d
Ошибок: %d • ошибочных допусков: %d • ошибочных отказов: %d") % [shift.journal.size(), shift.requests.size(), shift.score, shift.error_count(true) + shift.error_count(false), shift.error_count(true), shift.error_count(false)], 21)

func _record_card(record: DeliveryRecord) -> void:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("20201e")
	style.border_color = Color("666660") if record.correct else Color("aaaaa0")
	style.set_corner_radius_all(8)
	style.set_border_width_all(1)
	style.set_content_margin_all(int(_px(14.0)))
	card.add_theme_stylebox_override("panel", style)
	content.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", _fs(6))
	card.add_child(column)
	_label(tr("№ %s • %s") % [record.request.request_id, record.outcome()], 23, column)
	_label(tr("Решение: %s • %s") % [tr("допустить") if record.allowed else tr("отклонить"), record.route()], 20, column)
	var request := record.request
	_label(tr("%s • этаж %d
По заявке: %s, %d мест, %.1f–%.1f кг
Прибыло: %s, %d мест, %.1f кг") % [tr(request.sender), request.floor_number, tr(request.expected_type), request.expected_count, request.min_mass, request.max_mass, tr(request.actual_type), request.actual_count, request.actual_mass], 18, column)
	_label(record.explanation(), 18, column)


func _surface(fill: Color, edge: Color, radius: int, padding: int) -> StyleBoxFlat:
	return UiTheme.window(fill, edge, float(padding), ui_scale, radius)


## Шапка карточки звонка: иконка телефона, «Телефон» и этаж.
func _phone_header() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.window(Color(0.1, 0.1, 0.096, 0.82), UiTheme.FRAME, 12.0, ui_scale))
	content.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _fs(12))
	card.add_child(row)
	_badge(row, "phone", int(_px(44.0)))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", _fs(2))
	row.add_child(column)
	var title := Label.new()
	title.text = tr("Линия диспетчера")
	if heading_font != null:
		title.add_theme_font_override("font", heading_font)
	title.add_theme_font_size_override("font_size", _fs(19))
	column.add_child(title)
	var request := shift.current_request()
	var floor_text := Label.new()
	floor_text.text = tr("ЭТАЖ: %d") % request.floor_number if request != null else tr("ЭТАЖ: —")
	floor_text.add_theme_font_size_override("font_size", _fs(15))
	floor_text.add_theme_color_override("font_color", MUTED)
	column.add_child(floor_text)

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
	row.add_theme_constant_override("separation", _fs(20))
	content.add_child(row)
	if not icon.is_empty():
		_badge(row, icon, int(_px(52.0)))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	var heading := _label(title, 29, column)
	if heading_font != null:
		heading.add_theme_font_override("font", heading_font)
	_hud_rule(column)

func _secondary_button(parent: Node, caption: String, action: Callable) -> void:
	var button := _button(parent, caption, action)
	button.custom_minimum_size = Vector2(maxf(_px(120.0), 96.0), maxf(_px(54.0), MIN_TOUCH))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", _fs(17))
	# Вторичные кнопки чуть светлее приглушённого текста: на экране Авроры
	# в тёмном цеху MUTED читается плохо.
	button.add_theme_color_override("font_color", Color("c6c6c1"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	# Every state uses identical padding so hover never clips the caption.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := UiTheme.button(state, ui_scale, 16.0)
		if state == "normal":
			style.bg_color = Color(0, 0, 0, 0)
			style.border_color = Color("55554f")
		elif state == "hover":
			style.bg_color = Color("41413e")
		elif state == "pressed":
			style.bg_color = Color("222221")
		button.add_theme_stylebox_override(state, style)

func _pause_icon() -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><g fill="#eeeeec"><rect x="5" y="3" width="5" height="18" rx="1"/><rect x="14" y="3" width="5" height="18" rx="1"/></g></svg>')
	return ImageTexture.create_from_image(image)

func _layout_modal() -> void:
	if modal == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var margin := _px(24.0)
	var inner := Vector2(
		maxf(320.0, viewport_size.x - float(safe["l"]) - float(safe["r"]) - margin * 2.0),
		maxf(240.0, viewport_size.y - float(safe["t"]) - float(safe["b"]) - margin * 2.0))
	# Единый полупрозрачный стиль окна: радиус 8, альфа 0.78–0.85, рамка 1 px.
	var window_alpha := 0.85 if paused else (0.82 if current_item == "Телефон" else 0.9)
	modal.add_theme_stylebox_override("panel", UiTheme.window(Color(0.065, 0.065, 0.063, window_alpha), UiTheme.FRAME, 22.0, ui_scale))
	if paused:
		var width := minf(_px(500.0), inner.x)
		var height := minf(_px(460.0), inner.y)
		modal.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		modal.offset_left = -width / 2.0
		modal.offset_right = width / 2.0
		modal.offset_top = -height / 2.0
		modal.offset_bottom = height / 2.0
	elif shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending:
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modal.offset_left = float(safe["l"]) + _px(80.0)
		modal.offset_right = -(float(safe["r"]) + _px(80.0))
		modal.offset_top = float(safe["t"]) + _px(65.0)
		modal.offset_bottom = -(float(safe["b"]) + _px(65.0))
	else:
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modal.anchor_left = 1.0
		modal.offset_left = -minf(_px(600.0), inner.x)
		modal.offset_right = -(float(safe["r"]) + margin)
		# Ниже верх и выше низ, чем было (140/132): кнопки «Продолжить» и «Завершить»
		# должны попадать в окно без прокрутки, а подсказка «Esc / Назад к столу»
		# под панелью остаётся целиком видимой (она стоит на y≈692).
		modal.offset_top = float(safe["t"]) + _px(112.0)
		modal.offset_bottom = -(float(safe["b"]) + _px(124.0))
