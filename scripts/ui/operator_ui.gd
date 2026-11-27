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
var modal_scroll: ScrollContainer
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
## Сходимость высоты бокового окна: реплики с автопереносом меряются не сразу.
var _laid_side_height := -1.0
var _side_fit := 0
## Сходимость высоты паузы: контент строится уже после первого замера.
var _pause_fit := 0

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
	guidance_card.add_theme_stylebox_override("panel", _card_style(Color(0.051, 0.043, 0.035, 0.86), int(_px(16.0)), 3, UiTheme.ACCENT))
	ui_root.add_child(guidance_card)
	UiTheme.add_grain(guidance_card, 0.05)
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
	# Кнопки стоят прямо на 3D-сцене: им нужна своя полупрозрачная тёмная плашка.
	_plate_button(back_button, 16.0)
	_plate_button(pause_button, 16.0)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(overlay)
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.02, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	modal = PanelContainer.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(modal)
	modal.add_theme_stylebox_override("panel", UiTheme.window(Color(0.051, 0.043, 0.035, 0.86), 24.0, ui_scale))
	UiTheme.add_grain(modal, 0.055)
	modal_scroll = ScrollContainer.new()
	modal_scroll.name = "ModalScroll"
	modal.add_child(modal_scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", _fs(18))
	modal_scroll.add_child(content)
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
	# Тень текста: надписи читаются на любом фоне 3D-сцены без плашек.
	theme.set_color("font_shadow_color", "Label", UiTheme.SHADOW)
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 2)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "Button", UiTheme.button(state, ui_scale, 16.0))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_color("font_shadow_color", "Button", UiTheme.SHADOW)
	theme.set_constant("shadow_offset_x", "Button", 1)
	theme.set_constant("shadow_offset_y", "Button", 2)
	theme.set_font_size("font_size", "Button", _fs(19))
	var track := UiTheme.window(Color(0.051, 0.043, 0.035, 0.88), 2.0, ui_scale)
	theme.set_stylebox("scroll", "VScrollBar", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab := UiTheme.window(Color(0.788, 0.478, 0.239, 0.72), 2.0, ui_scale)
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
	var style := _card_style(Color(0.051, 0.043, 0.035, 0.84), int(_px(9.0)), 2, UiTheme.ACCENT)
	if right:
		style.border_width_left = 0
		style.border_width_right = 2
	plate.add_theme_stylebox_override("panel", style)
	parent.add_child(plate)
	var block := VBoxContainer.new()
	block.name = "HudText"
	block.add_theme_constant_override("separation", _fs(5))
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(block)
	UiTheme.add_grain(plate, 0.045)
	return plate

func _hud_label(plate: PanelContainer, right: bool = false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	if hud_font != null:
		label.add_theme_font_override("font", hud_font)
	label.add_theme_font_size_override("font_size", _fs(22))
	label.add_theme_color_override("font_color", INK)
	var block := plate.find_child("HudText", false, false) as VBoxContainer
	if block != null:
		block.add_child(label)
	return label

func _hud_rule(parent: Node) -> void:
	var line := HSeparator.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxLine.new()
	style.color = UiTheme.LINE
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	parent.add_child(line)


## Карточка/подложка: только заливка и одна линия слева (без рамок по периметру).
func _card_style(fill: Color, padding: int, left_width: int = 0, left_color: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(0)
	style.set_border_width_all(0)
	style.set_content_margin_all(maxi(1, padding))
	if left_width > 0:
		style.border_width_left = left_width
		style.border_color = left_color
	return style


## Кнопка на 3D-сцене: своя матовая плашка в normal, плашки темы — в остальных состояниях.
func _plate_button(button: Button, padding: float) -> void:
	if button == null:
		return
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var style := UiTheme.button(state, ui_scale, padding)
		if state == "normal":
			style.bg_color = Color(0.051, 0.043, 0.035, 0.86)
		button.add_theme_stylebox_override(state, style)

func _button(parent: Node, text: String, action: Callable, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(maxf(_px(150.0), 96.0), maxf(_px(48.0), MIN_TOUCH))
	button.disabled = disabled
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(state, INK)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

## Кнопка меню паузы: в покое едва заметная плашка — четыре строки не должны
## выглядеть голым текстом на матовом окне.
func _pause_button(parent: Node, caption: String, action: Callable, disabled: bool = false) -> Button:
	var button := _button(parent, caption, action, disabled)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var style := UiTheme.button(state, ui_scale, 14.0)
		if state == "normal":
			style.bg_color = Color(0.925, 0.894, 0.824, 0.045)
		button.add_theme_stylebox_override(state, style)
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
	# Новое содержимое — новая сходимость высоты окна.
	_laid_side_height = -1.0
	_side_fit = 0
	_pause_fit = 0
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	# Итоги смены — тоже компактные: запись журнала не должна срезаться посреди глифов.
	var compact := paused or current_item == "Телефон" or (shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending)
	content.add_theme_constant_override("separation", _fs(12 if compact else 18))
	content.size_flags_vertical = Control.SIZE_FILL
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
	if modal_scroll != null:
		modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if paused else ScrollContainer.SCROLL_MODE_AUTO
	back_button.visible = not current_item.is_empty() and not blocking
	guidance_card.visible = tutorial_hint.visible and not blocking
	guidance_title.text = tr("Получить заявку") if shift.phase == ShiftController.Phase.REQUEST else tr("ТЕКУЩАЯ ЗАДАЧА")
	controls.visible = not blocking
	hint.visible = not blocking
	var wide := blocking
	overlay.visible = wide or current_item == "Телефон"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP if wide else Control.MOUSE_FILTER_IGNORE
	shade.visible = wide
	# Окно верстается в КОНЦЕ refresh(): контент (и высота паузы) ещё не построен,
	# ранний _layout_modal() зажимал паузу в минимум 140 px со скроллом.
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
		_hud_rule(content)
		_pause_button(content, tr("Продолжить"), func() -> void: pause_requested.emit())
		_pause_button(content, tr("Начать смену заново"), func() -> void: restart_requested.emit())
		if shift_number == 2 and shift.has_shift(1):
			_pause_button(content, tr("Вернуться к смене 1"), func() -> void: shift_requested.emit(1))
		else:
			_pause_button(content, tr("Перейти к смене 2"), func() -> void: shift_requested.emit(2), not shift.has_shift(2))
		_pause_button(content, tr("Главное меню"), func() -> void: menu_requested.emit())
		# Все кнопки уже в дереве: только теперь меряем полную высоту окна.
		_layout_modal()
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
		_layout_modal()
		return
	# Заголовок окна предмета компактнее служебного: телефон не должен скроллиться.
	_heading(tr(current_item).to_upper(), "", 24)
	match current_item:
		"Телефон":
			_phone_header()
			if tutorial != null:
				var speech := _label(tutorial.phone_text(), 24)
				speech.add_theme_constant_override("line_spacing", _fs(5))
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
						# Шеврон не должен упираться в край плашки.
						advance.add_theme_constant_override("h_separation", int(_px(18.0)))
						advance.add_theme_constant_override("icon_max_width", int(_px(18.0)))
						# Главное действие — светлая плотная плашка с тёмным текстом:
						# полупрозрачная полоска не читалась как «главная» рядом с вторичными.
						for state: String in ["normal", "hover", "hover_pressed", "pressed", "focus"]:
							var plate := UiTheme.button(state, ui_scale, 16.0)
							if state == "normal":
								plate.bg_color = Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.88)
							elif state == "pressed":
								plate.bg_color = UiTheme.PRESSED_BAND
							elif state == "focus":
								plate.bg_color = UiTheme.FOCUS_BAND
							advance.add_theme_stylebox_override(state, plate)
						for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
							advance.add_theme_color_override(key, Color("0B0C0D"))
						for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
							advance.add_theme_color_override(key, Color("0B0C0D"))

			else:
				_label(tr("Линия свободна. Управление лифтом находится на отдельном пульте."))
	var secondary := HBoxContainer.new()
	secondary.alignment = BoxContainer.ALIGNMENT_END
	secondary.add_theme_constant_override("separation", _fs(12))
	content.add_child(secondary)
	if tutorial != null and tutorial.active():
		_secondary_button(secondary, tr("Пропустить обучение"), tutorial.skip)
	_secondary_button(secondary, tr("Закрыть"), close)
	_layout_modal()


func _summary() -> void:
	_label(tr("Проверено: %d / %d • верных решений: %d
Ошибок: %d • ошибочных допусков: %d • ошибочных отказов: %d") % [shift.journal.size(), shift.requests.size(), shift.score, shift.error_count(true) + shift.error_count(false), shift.error_count(true), shift.error_count(false)], 21)

func _record_card(record: DeliveryRecord) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style(
		Color(0.925, 0.894, 0.824, 0.045),
		int(_px(14.0)),
		2,
		Color(0.788, 0.478, 0.239, 0.62) if record.correct else Color(0.65, 0.62, 0.56, 0.48)))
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

## Шапка карточки звонка: иконка телефона и подпись с этажом — без коробки.
func _phone_header() -> void:
	var request := shift.current_request()
	var caption := Label.new()
	caption.text = tr("Линия диспетчера") + " • " + (tr("ЭТАЖ: %d") % request.floor_number if request != null else tr("ЭТАЖ: —"))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_theme_font_size_override("font_size", _fs(15))
	caption.add_theme_color_override("font_color", MUTED)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(caption)


func _heading(title: String, icon: String, size: int = 29) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _fs(20))
	content.add_child(row)
	if not icon.is_empty():
		var glyph := TextureRect.new()
		glyph.texture = load("res://assets/ui/%s.svg" % icon)
		glyph.modulate = INK
		glyph.custom_minimum_size = Vector2(_px(28.0), _px(28.0))
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(glyph)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(column)
	var heading := _label(title, size, column)
	if heading_font != null:
		heading.add_theme_font_override("font", heading_font)
	_hud_rule(column)

func _secondary_button(parent: Node, caption: String, action: Callable) -> void:
	var button := _button(parent, caption, action)
	button.custom_minimum_size = Vector2(maxf(_px(120.0), 96.0), maxf(_px(54.0), MIN_TOUCH))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", _fs(17))
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	# Отступы во всех состояниях одинаковы, меняется только плашка подсветки.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := UiTheme.button(state, ui_scale, 16.0)
		if state == "normal":
			style.bg_color = Color(0.925, 0.894, 0.824, 0.04)
		button.add_theme_stylebox_override(state, style)

func _pause_icon() -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><g fill="#ECE4D2"><rect x="5" y="3" width="5" height="18" rx="1"/><rect x="14" y="3" width="5" height="18" rx="1"/></g></svg>')
	return ImageTexture.create_from_image(image)

func _layout_modal() -> void:
	if modal == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var margin := _px(24.0)
	var inner := Vector2(
		maxf(320.0, viewport_size.x - float(safe["l"]) - float(safe["r"]) - margin * 2.0),
		maxf(240.0, viewport_size.y - float(safe["t"]) - float(safe["b"]) - margin * 2.0))
	# Матовое окно без рамки: пауза плотнее (сквозь 0.84 читается бланк
	# на столе), телефон — 0.84, итоги смены — 0.80.
	var fill_alpha := 0.86
	var window_style := UiTheme.window(Color(0.051, 0.043, 0.035, fill_alpha), 24.0, ui_scale)
	if current_item == "Телефон" and not paused:
		# Единственная тонкая янтарная полоса: без вложенных рамок.
		window_style.border_width_left = 3
		window_style.border_color = UiTheme.ACCENT
	modal.add_theme_stylebox_override("panel", window_style)
	if paused:
		var width := minf(_px(500.0), inner.x)
		var content_width := maxf(120.0, width - _px(48.0))
		# Label с автопереносом считает мин. высоту от своей ширины и кэширует её:
		# ширину назначаем ДО замера, иначе «СМЕНА ПРИОСТАНОВЛЕНА» меряется
		# по нулевой ширине («столбиком») и окно вырастает до низа экрана.
		for child in content.get_children():
			if child is Label and (child as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
				(child as Label).size.x = content_width
		# Высота по содержимому: фиксированные 460 px оставляли мёртвую зону
		# под «Главное меню» при 23 px над заголовком.
		var height := clampf(content.get_combined_minimum_size().y + _px(48.0), maxf(_px(140.0), MIN_TOUCH), inner.y)
		modal.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		modal.offset_left = -width / 2.0
		modal.offset_right = width / 2.0
		modal.offset_top = -height / 2.0
		modal.offset_bottom = height / 2.0
		# Контент паузы строится в refresh() ДО замера. Контейнер прокрутки
		# отключён для этой страницы, а окно включает полный минимум + padding.
		if _pause_fit < 3:
			_pause_fit += 1
			call_deferred("_layout_modal")
	elif shift.phase == ShiftController.Phase.FINISHED and not shift.closing_call_pending:
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modal.offset_left = float(safe["l"]) + _px(80.0)
		modal.offset_right = -(float(safe["r"]) + _px(80.0))
		# Компактнее прежних 65/65: вторая запись журнала срезалась посреди глифов.
		modal.offset_top = float(safe["t"]) + _px(48.0)
		modal.offset_bottom = -(float(safe["b"]) + _px(28.0))
	else:
		# Боковое окно (телефон/заявка/пульт) — по высоте ровно по содержимому:
		# раньше оно тянулось до низа экрана, и под «Закрыть» оставалась
		# мёртвая зона до 340 px (в портрете — 690 px).
		var top := float(safe["t"]) + _px(96.0)
		var side_width := minf(_px(680.0), inner.x)
		if current_item == "Телефон":
			# Телефон строит реплику с автопереносом. После смены языка/шрифта
			# Label может сохранить высоту, измеренную при нулевой ширине; до
			# замера окна задаём ему реальную ширину содержимого (с учётом полей).
			var content_width := maxf(120.0, side_width - _px(48.0) - _px(3.0))
			for node: Node in content.find_children("*", "Label", true, false):
				var label := node as Label
				if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
					label.size.x = content_width
					label.update_minimum_size()
			content.update_minimum_size()
		var height := clampf(
			content.get_combined_minimum_size().y + _px(52.0),
			_px(240.0),
			viewport_size.y - top - float(safe["b"]) - _px(24.0))
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if viewport_size.x < viewport_size.y:
			# Портрет: ширины не хватает, чтобы окно «прижималось» к правому краю
			# (поля выходили 110/15) — центрируем по горизонтали.
			modal.anchor_left = 0.5
			modal.anchor_right = 0.5
			modal.offset_left = -side_width / 2.0
			modal.offset_right = side_width / 2.0
		else:
			modal.anchor_left = 1.0
			modal.anchor_right = 1.0
			modal.offset_left = -side_width
			modal.offset_right = -(float(safe["r"]) + margin)
		modal.offset_top = top
		modal.offset_bottom = -(viewport_size.y - (top + height))
		# Реплика с автопереносом меряется только после получения ширины:
		# высота сходится отложенными проходами (как у карточек главного меню),
		# иначе футер с кнопками уходит под клип (портрет, туториал).
		if absf(height - _laid_side_height) > 0.5 and _side_fit < 3:
			_laid_side_height = height
			_side_fit += 1
			call_deferred("_layout_modal")
