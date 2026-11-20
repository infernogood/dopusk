class_name MainMenu
extends CanvasLayer
## Главное меню «Допуска»: живёт поверх 3D-столa в режиме MENU.
##
## Решение владельца: панель строго по центру экрана, компактная
## (`clamp(w*0.34, 300dp, 420dp)`), центр смещён на 6% высоты вниз, подложка
## полупрозрачная (alpha ≤ 0.85), поэтому абажур и CRT видны сквозь неё.
##
## Все строки — ключи `locales/strings.csv` (русский ключ + английская колонка).
## Все размеры проходят через `ui_scale` (масштаб вьюпорта, базовый вьюпорт 1280×800),
## сенсорные цели ≥ 48 dp, отступы учитывают `_safe_insets()`.

signal start_requested(continue_saved: bool)
signal quit_requested

const ICON_DIR := "res://assets/ui/icons/"
const SAVE_SERVICE := "/root/SaveService"
const SETTINGS_SERVICE := "/root/UiSettings"
const PANEL_WIDTH_RATIO := 0.34
const PANEL_MIN_WIDTH := 300.0
const PANEL_MAX_WIDTH := 404.0
const PANEL_CENTER_SHIFT := 0.0
const DIM_ALPHA := 0.10
const FADE_SECONDS := 0.45
const MODAL_ALPHA := 0.55

## Источники ссылок держим в константе: тесты сверяют их с ТЗ.
const CREATORS := [
	{
		"name": "Александр Грудин",
		"url": "https://github.com/Byntonna",
	},
	{
		"name": "Арсений Дейс",
		"url": "https://github.com/infernogood",
	},
]

var ui_scale: float = 1.0
var safe: Dictionary = {"l": 0.0, "t": 0.0, "r": 0.0, "b": 0.0}
var fonts: Dictionary = {}
var root: Control
var dim: ColorRect
var panel: PanelContainer
var menu_box: VBoxContainer
var title_label: Label
var buttons: Array[Button] = []
var modal_layer: Control
var modal_card: PanelContainer
var modal_box: VBoxContainer
var page: String = ""
var _laid_width: float = -1.0
var _laid_height: float = -1.0
var _laid_modal_width: float = -1.0
var _laid_modal_height: float = -1.0
var _modal_fit: int = 0
var _feedback_url: String = ""


func _ready() -> void:
	layer = 5
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reload_fonts()
	_build()
	get_viewport().size_changed.connect(_on_viewport_resized)
	var settings := _settings_service()
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(_on_settings_changed)
	_layout()


# --- Публичный API ---------------------------------------------------------

## Показывает главную страницу меню и забирает фокус (мышь и клавиатура).
func show_menu() -> void:
	visible = true
	_close_modal()
	_reload_fonts()
	_refresh_texts()
	root.modulate.a = 1.0
	_layout()
	_focus(buttons[0] if not buttons.is_empty() else null)


## Плавно гасит меню перед передачей управления игре.
func fade_out(seconds: float = FADE_SECONDS) -> void:
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(root, "modulate:a", 0.0, seconds)
	await tween.finished


func hide_menu() -> void:
	_close_modal()
	visible = false


## Программный запрос выхода (используется кнопкой и тестом).
func request_quit() -> void:
	quit_requested.emit()


## Открывает окно настроек (для тестов и внешних сценариев).
func open_settings() -> void:
	_open_page("settings")


## Открывает окно создателей (для тестов и внешних сценариев).
func open_credits() -> void:
	_open_page("credits")


## Пункты главного меню в порядке отображения.
func menu_items() -> Array[Button]:
	return buttons


# --- Построение ------------------------------------------------------------

func _build() -> void:
	root = Control.new()
	root.name = "MenuRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	dim = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.0, 0.0, 0.0, DIM_ALPHA)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", UiTheme.window(Color(0.06, 0.06, 0.058, 0.78), UiTheme.FRAME, 18.0, ui_scale))
	root.add_child(panel)

	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", _px(10.0))
	panel.add_child(menu_box)

	title_label = Label.new()
	title_label.name = "Title"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(title_label)

	menu_box.add_child(_rule())

	_add_item("play", "Начать игру", _on_start_pressed)
	_add_item("settings", "Настройки", func() -> void: open_settings())
	_add_item("credits", "Создатели", func() -> void: open_credits())
	_add_item("quit", "Выйти", request_quit)

	# Нижняя линия закрывает панель: без неё кнопки «висят» на подложке.
	menu_box.add_child(_rule())

	_build_modal()
	_refresh_texts()


func _build_modal() -> void:
	modal_layer = Control.new()
	modal_layer.name = "Modal"
	modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_layer.visible = false
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(modal_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, MODAL_ALPHA)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_layer.add_child(shade)
	modal_card = PanelContainer.new()
	modal_card.name = "Card"
	modal_card.add_theme_stylebox_override("panel", UiTheme.window(Color(0.065, 0.065, 0.063, 0.85), UiTheme.FRAME, 16.0, ui_scale))
	modal_layer.add_child(modal_card)
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", _px(10.0))
	modal_card.add_child(modal_box)


func _add_item(icon: String, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = key.validate_node_name() + "Button"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.icon = _icon(icon)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, _touch(52.0))
	button.add_theme_font_override("font", fonts.get("mono"))
	button.add_theme_constant_override("h_separation", int(_px(14.0)))
	button.add_theme_constant_override("icon_max_width", int(_px(20.0)))
	button.add_theme_color_override("font_color", UiTheme.INK)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.pressed.connect(action)
	menu_box.add_child(button)
	buttons.append(button)
	return button


func _rule() -> HSeparator:
	var line := HSeparator.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_stylebox_override("separator", UiTheme.rule())
	return line


# --- Страницы меню --------------------------------------------------------

func _open_page(target: String) -> void:
	page = target
	_modal_fit = 0
	_laid_modal_width = -1.0
	_laid_modal_height = -1.0
	modal_layer.visible = true
	# Меню уступает место странице: иначе список пунктов просвечивает сквозь карточку.
	if panel != null:
		panel.visible = false
	for child in modal_box.get_children():
		modal_box.remove_child(child)
		child.queue_free()
	match target:
		"settings":
			_build_settings()
		"credits":
			_build_credits()
		"continue":
			_build_continue()
	_layout_modal()


func _close_modal() -> void:
	page = ""
	if modal_layer != null:
		modal_layer.visible = false
	if panel != null:
		panel.visible = true
		_layout()
	if not buttons.is_empty():
		_focus(buttons[0])


func _build_settings() -> void:
	modal_box.add_child(_heading("Настройки"))
	modal_box.add_child(_rule())
	modal_box.add_child(_caption("Язык"))
	var languages := HBoxContainer.new()
	languages.add_theme_constant_override("separation", _px(10.0))
	modal_box.add_child(languages)
	_add_choice(languages, "Русский", "ru", _settings_language() == "ru", func() -> void: _set_language("ru"))
	_add_choice(languages, "English", "en", _settings_language() == "en", func() -> void: _set_language("en"))
	modal_box.add_child(_caption("Шрифт"))
	var fonts_column := VBoxContainer.new()
	fonts_column.add_theme_constant_override("separation", _px(8.0))
	modal_box.add_child(fonts_column)
	_add_choice(fonts_column, UiTheme.FONT_LABEL_DEFAULT, "default", _settings_font() == "default", func() -> void: _set_font("default"))
	_add_choice(fonts_column, UiTheme.FONT_LABEL_PIXEL, "pixel", _settings_font() == "pixel", func() -> void: _set_font("pixel"))
	modal_box.add_child(_rule())
	modal_box.add_child(_footer_button("Назад", "back", _close_modal))


func _build_credits() -> void:
	modal_box.add_child(_heading("Создатели"))
	modal_box.add_child(_rule())
	for card: Dictionary in CREATORS:
		modal_box.add_child(_creator_card(str(card["name"]), str(card["url"])))
	modal_box.add_child(_rule())
	modal_box.add_child(_footer_button("Назад", "back", _close_modal))


func _build_continue() -> void:
	modal_box.add_child(_heading("Продолжить смену"))
	modal_box.add_child(_rule())
	var text := _caption("Найдена сохранённая смена. Продолжить с того же места?")
	text.add_theme_color_override("font_color", UiTheme.MUTED)
	modal_box.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _px(10.0))
	modal_box.add_child(row)
	var resume := _add_choice(row, "Продолжить", "check", true, func() -> void:
		modal_layer.visible = false
		page = ""
		start_requested.emit(true))
	resume.name = "ResumeButton"
	var fresh := _add_choice(row, "Новая смена", "", false, func() -> void:
		modal_layer.visible = false
		page = ""
		start_requested.emit(false))
	fresh.name = "NewShiftButton"
	# Фокус по умолчанию — «Продолжить».
	_focus(resume)


func _add_choice(parent: Node, key: String, icon: String, active: bool, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Активный вариант помечаем галочкой и светлой рамкой: иконки вида «ru»/«pixel»
	# не существуют, поэтому признак выбора не может зависеть от имени кода.
	button.icon = _icon(icon) if (not active and _icon_exists(icon)) else null
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon = false
	button.custom_minimum_size = Vector2(0.0, _touch(50.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", fonts.get("mono"))
	button.add_theme_constant_override("icon_max_width", int(_px(18.0)))
	button.add_theme_font_size_override("font_size", _fs(17))
	button.set_meta("key", key)
	button.set_meta("choice_icon", icon)
	button.set_meta("active", active)
	button.pressed.connect(action)
	UiTheme.style_button(button, ui_scale, 12.0)
	if active:
		# Выбранный вариант: светлее подложка + рамка в 2 px + галочка в правом слоте.
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var style := UiTheme.button(state, ui_scale, 12.0)
			style.border_color = UiTheme.INK
			style.set_border_width_all(2)
			var fill := style.bg_color
			style.bg_color = Color(fill.r + 0.05, fill.g + 0.05, fill.b + 0.05, minf(fill.a + 0.12, 0.95))
			# Место под галочку слева: длинная подпись шрифта не должна с ней слипаться.
			style.content_margin_left += _px(28.0)
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", Color.WHITE)
	parent.add_child(button)
	if active:
		# Галочка выбранного варианта слева, как в радиосписке: якоря держат её сами,
		# поэтому она не съезжает при любой ширине кнопки.
		var mark := TextureRect.new()
		mark.name = "Check"
		mark.texture = _icon("check")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var side := _px(18.0)
		mark.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		mark.offset_left = _px(14.0)
		mark.offset_right = _px(14.0) + side
		mark.offset_top = 0.0
		mark.offset_bottom = 0.0
		button.add_child(mark)
	return button


func _icon_exists(name: String) -> bool:
	return not name.is_empty() and ResourceLoader.exists(ICON_DIR + name + ".svg")


func _creator_card(name: String, url: String) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(0.0, _touch(56.0))
	card.add_theme_font_override("font", fonts.get("mono"))
	card.tooltip_text = url
	card.pressed.connect(func() -> void: _open_url(url))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = _px(14.0)
	row.offset_right = -_px(14.0)
	row.add_theme_constant_override("separation", _px(14.0))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var glyph := TextureRect.new()
	glyph.texture = _icon("github")
	glyph.custom_minimum_size = Vector2(_px(24.0), _px(24.0))
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var title := Label.new()
	title.text = tr(name)
	title.add_theme_font_override("font", fonts.get("bold"))
	title.add_theme_font_size_override("font_size", _fs(18))
	title.add_theme_color_override("font_color", UiTheme.INK)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)
	var link := Label.new()
	link.text = url.trim_prefix("https://")
	link.add_theme_font_override("font", fonts.get("mono"))
	link.add_theme_font_size_override("font_size", _fs(14))
	link.add_theme_color_override("font_color", UiTheme.MUTED)
	link.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(link)
	return card


func _heading(key: String) -> Label:
	var label := Label.new()
	label.text = tr(key)
	label.add_theme_font_override("font", fonts.get("bold"))
	label.add_theme_font_size_override("font_size", _fs(24))
	label.add_theme_color_override("font_color", UiTheme.INK)
	return label


func _caption(key: String) -> Label:
	var label := Label.new()
	label.text = tr(key)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", fonts.get("mono"))
	label.add_theme_font_size_override("font_size", _fs(15))
	return label


func _footer_button(key: String, icon: String, action: Callable) -> Button:
	# Чистая фабрика: в контейнер кнопку добавляет вызывающий. Иначе
	# `modal_box.add_child(_footer_button(...))` добавлял один и тот же узел дважды
	# и Godot ругался «already has a parent» на каждой перестройке страницы.
	var button := Button.new()
	button.text = tr(key)
	button.icon = _icon(icon)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(0.0, _touch(50.0))
	button.add_theme_font_override("font", fonts.get("mono"))
	button.add_theme_constant_override("icon_max_width", int(_px(18.0)))
	button.add_theme_font_size_override("font_size", _fs(17))
	button.pressed.connect(action)
	return button


# --- Действия --------------------------------------------------------------

func _on_start_pressed() -> void:
	if _has_session():
		_open_page("continue")
		return
	start_requested.emit(false)


func _open_url(url: String) -> void:
	_feedback_url = url
	if not url.is_empty():
		OS.shell_open(url)


func _set_language(code: String) -> void:
	var settings := _settings_service()
	if settings != null and settings.has_method("set_language"):
		settings.set_language(code)
	_on_settings_changed()


func _set_font(mode: String) -> void:
	var settings := _settings_service()
	if settings != null and settings.has_method("set_font"):
		settings.set_font(mode)
	_on_settings_changed()


func _on_settings_changed() -> void:
	_reload_fonts()
	_refresh_texts()
	_layout()
	if not page.is_empty():
		var keep := page
		_open_page(keep)


# --- Оформление ------------------------------------------------------------

func _reload_fonts() -> void:
	ui_scale = UiTheme.scale_for(_viewport_size())
	fonts = UiTheme.fonts(_settings_font())
	safe = UiTheme.safe_insets(_viewport_size())
	if root != null:
		var theme := Theme.new()
		theme.default_font = fonts.get("sans") as Font
		theme.default_font_size = _fs(18)
		theme.set_color("font_color", "Label", UiTheme.INK)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			theme.set_stylebox(state, "Button", UiTheme.button(state, ui_scale, 14.0))
		theme.set_color("font_color", "Button", UiTheme.INK)
		theme.set_color("font_hover_color", "Button", Color.WHITE)
		theme.set_color("font_focus_color", "Button", Color.WHITE)
		theme.set_color("font_pressed_color", "Button", UiTheme.INK)
		theme.set_color("font_disabled_color", "Button", Color("777773"))
		theme.set_font_size("font_size", "Button", _fs(18))
		root.theme = theme
	if panel != null:
		panel.add_theme_stylebox_override("panel", UiTheme.window(Color(0.06, 0.06, 0.058, 0.78), UiTheme.FRAME, 18.0, ui_scale))
	if modal_card != null:
		modal_card.add_theme_stylebox_override("panel", UiTheme.window(Color(0.065, 0.065, 0.063, 0.85), UiTheme.FRAME, 16.0, ui_scale))


func _refresh_texts() -> void:
	if title_label == null:
		return
	title_label.text = tr("ДОПУСК")
	title_label.add_theme_font_override("font", fonts.get("bold"))
	title_label.add_theme_font_size_override("font_size", _fs(30))
	title_label.add_theme_color_override("font_color", UiTheme.INK)
	var keys := ["Начать игру", "Настройки", "Создатели", "Выйти"]
	for i in mini(keys.size(), buttons.size()):
		var button: Button = buttons[i]
		button.text = tr(keys[i])
		button.add_theme_font_override("font", fonts.get("mono"))
		button.add_theme_font_size_override("font_size", _fs(19))
		button.custom_minimum_size = Vector2(0.0, _touch(52.0))
		button.add_theme_constant_override("icon_max_width", int(_px(20.0)))
		UiTheme.style_button(button, ui_scale, 16.0)


# --- Вёрстка ---------------------------------------------------------------

func _layout() -> void:
	if panel == null:
		return
	var vp := _viewport_size()
	var margin := _px(18.0)
	var inner_width: float = maxf(240.0, vp.x - float(safe["l"]) - float(safe["r"]) - margin * 2.0)
	var width := clampf(inner_width * PANEL_WIDTH_RATIO, PANEL_MIN_WIDTH * ui_scale, PANEL_MAX_WIDTH * ui_scale)
	width = minf(width, inner_width)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	# Колонке задаём ширину ДО замера высоты: иначе подписи с переносом считают
	# высоту при нулевой ширине и панель раздувается на весь экран.
	var content_width := maxf(120.0, width - _px(36.0))
	menu_box.custom_minimum_size = Vector2(content_width, 0.0)
	# Заголовку тоже задаём ширину: без неё Label считает мин. высоту для нулевой
	# ширины (слово на строку) и кэширует её.
	for label: Label in [title_label]:
		if label != null:
			label.custom_minimum_size = Vector2(content_width, 0.0)
	panel.size = Vector2(width, 0.0)
	panel.reset_size()
	# Узкий экран: панель не может быть уже своего содержимого, иначе подпись
	# вылезает за рамку (кнопки и подсказка не переносятся).
	width = minf(maxf(width, panel.size.x), inner_width)
	content_width = maxf(120.0, width - _px(36.0))
	menu_box.custom_minimum_size = Vector2(content_width, 0.0)
	for label: Label in [title_label]:
		if label != null:
			label.custom_minimum_size = Vector2(content_width, 0.0)
	var inner_height: float = maxf(160.0, vp.y - float(safe["t"]) - float(safe["b"]) - margin * 2.0)
	var height := clampf(menu_box.get_combined_minimum_size().y + _px(36.0), _touch(120.0), inner_height)
	var x := float(safe["l"]) + margin + (inner_width - width) / 2.0
	var center := float(safe["t"]) + (vp.y - float(safe["t"]) - float(safe["b"])) / 2.0
	var y := center - height / 2.0 + vp.y * PANEL_CENTER_SHIFT
	var bottom_limit := vp.y - float(safe["b"]) - margin
	if y + height > bottom_limit:
		# Низкий экран: панель прижимается к низу, но остаётся по центру.
		y = maxf(float(safe["t"]) + margin, bottom_limit - height)
	panel.position = Vector2(x, y)
	panel.size = Vector2(width, height)
	_layout_modal()
	# Первый проход считает высоту по устаревшей вёрстке (ширина была 0):
	# после смены ширины пересчитываем один раз отложенно.
	if absf(width - _laid_width) > 0.5 or absf(height - _laid_height) > 0.5:
		_laid_width = width
		_laid_height = height
		call_deferred("_layout")


func _layout_modal() -> void:
	if modal_card == null or not modal_layer.visible:
		return
	var vp := _viewport_size()
	var margin := _px(18.0)
	var inner_width: float = maxf(240.0, vp.x - float(safe["l"]) - float(safe["r"]) - margin * 2.0)
	var inner_height: float = maxf(200.0, vp.y - float(safe["t"]) - float(safe["b"]) - margin * 2.0)
	var width := minf(_px(400.0), inner_width)
	# Ширину колонки задаём ДО замера высоты: иначе подписи с переносом
	# верстаются по нулевой ширине и карточка вырастает на весь экран.
	var content_width := maxf(180.0, width - _px(36.0))
	modal_box.custom_minimum_size = Vector2(content_width, 0.0)
	# Подписям тоже: Label считает мин. высоту для своей текущей ширины и кэширует
	# её, а после пересборки страницы ширина ещё старая — карточка «залипала»
	# высотой на весь экран (видно при живой смене языка/шрифта).
	for child in modal_box.get_children():
		if child is Label:
			(child as Label).custom_minimum_size = Vector2(content_width, 0.0)
	modal_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	modal_card.size = Vector2(width, 0.0)
	modal_card.reset_size()
	# Высоту берём по минимуму содержимого, а не по текущему размеру карточки:
	# размер мог остаться от прошлой страницы и защёлкнуть неверную высоту.
	var measured := modal_box.get_combined_minimum_size().y + _px(36.0)
	var height := clampf(measured, _touch(140.0), inner_height)
	var x := float(safe["l"]) + margin + (inner_width - width) / 2.0
	var y := float(safe["t"]) + margin + (inner_height - height) / 2.0
	modal_card.position = Vector2(x, y)
	modal_card.size = Vector2(width, height)
	# Пересчитываем отложенно, пока ширина/высота не сойдутся: подписи с переносом
	# верстаются только после того, как колонка получила ширину.
	if absf(width - _laid_modal_width) > 0.5 or absf(height - _laid_modal_height) > 0.5:
		_laid_modal_width = width
		_laid_modal_height = height
		if _modal_fit < 3:
			_modal_fit += 1
			call_deferred("_layout_modal")


func _on_viewport_resized() -> void:
	_reload_fonts()
	_refresh_texts()
	_layout()


func _focus(target: Control) -> void:
	if target != null and is_inside_tree():
		target.grab_focus()


func _px(value: float) -> float:
	return value * ui_scale


func _fs(base_size: int) -> int:
	return maxi(11, int(round(float(base_size) * ui_scale)))


func _touch(base_size: float) -> float:
	return maxf(_px(base_size), UiTheme.MIN_TOUCH)


func _viewport_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else UiTheme.BASE_VIEWPORT


func _icon(name: String) -> Texture2D:
	var path := ICON_DIR + name + ".svg"
	if not ResourceLoader.exists(path):
		return null
	var resource: Variant = load(path)
	return resource as Texture2D


func _settings_service() -> Node:
	return get_node_or_null(SETTINGS_SERVICE)


func _settings_language() -> String:
	var settings := _settings_service()
	if settings != null and "language" in settings:
		return str(settings.language)
	return "ru"


func _settings_font() -> String:
	var settings := _settings_service()
	if settings != null and "font" in settings:
		return str(settings.font)
	return "default"


func _has_session() -> bool:
	var service := get_node_or_null(SAVE_SERVICE)
	return service != null and service.has_method("has_session") and service.has_session()


# --- Ввод ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel"):
		if not page.is_empty():
			_close_modal()
			get_viewport().set_input_as_handled()
		elif DisplayServer.get_name() != "headless":
			# Esc на главной странице не выходит из игры случайно.
			pass
