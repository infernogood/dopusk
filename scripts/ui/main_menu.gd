class_name MainMenu
extends CanvasLayer
## Главное меню «Допуска»: живёт поверх 3D-стола в режиме MENU.
##
## Локализованный гранж-титул и четыре центрированных пункта стоят поверх
## мягкой radial-дымки; прямоугольной панели и иконок в главном меню нет.
##
## Все строки — ключи `locales/strings.csv` (русский ключ + английская колонка).
## Все размеры проходят через `ui_scale` (масштаб вьюпорта, базовый вьюпорт 1280×800),
## сенсорные цели ≥ 48 dp, отступы учитывают `_safe_insets()`.

signal start_requested(continue_saved: bool)
signal quit_requested

const ICON_DIR := "res://assets/ui/icons/"
const SAVE_SERVICE := "/root/SaveService"
const SETTINGS_SERVICE := "/root/UiSettings"
const MENU_COLUMN_WIDTH := 292.0
const PANEL_CENTER_SHIFT := 0.0
const TITLE_RU := "res://assets/ui/title_ru.png"
const TITLE_EN := "res://assets/ui/title_en.png"
const MIST_TEXTURE := "res://assets/ui/menu_mist.png"
const VIGNETTE_ALPHA := 0.24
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
var dim: TextureRect
var menu_mist: TextureRect
var menu_box: VBoxContainer
var title_logo: TextureRect
var buttons: Array[Button] = []
var spacers: Array[Control] = []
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

	dim = TextureRect.new()
	dim.name = "Dim"
	dim.texture = _vignette()
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	menu_mist = TextureRect.new()
	menu_mist.name = "MenuMist"
	menu_mist.texture = load(MIST_TEXTURE) as Texture2D
	menu_mist.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_mist.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	menu_mist.modulate = Color(1, 1, 1, 0.72)
	menu_mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_mist)

	menu_box = VBoxContainer.new()
	menu_box.name = "Menu"
	menu_box.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_box.add_theme_constant_override("separation", _px(4.0))
	root.add_child(menu_box)

	title_logo = TextureRect.new()
	title_logo.name = "TitleLogo"
	title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_box.add_child(title_logo)

	_spacer(16.0)
	_add_item("Начать игру", _on_start_pressed)
	_add_item("Настройки", func() -> void: open_settings())
	_add_item("Создатели", func() -> void: open_credits())
	_spacer(16.0)
	_add_item("Выйти", request_quit)

	_build_modal()
	_refresh_texts()


## Пустая прокладка между заголовком, пунктами и «Выйти».
func _spacer(base: float) -> void:
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.set_meta("base", base)
	gap.custom_minimum_size = Vector2(0.0, _px(base))
	menu_box.add_child(gap)
	spacers.append(gap)


## Мягкая виньетка вместо прямоугольной шторки: центр темнее, край прозрачный.
func _vignette() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, VIGNETTE_ALPHA))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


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
	modal_card.add_theme_stylebox_override("panel", _modal_style())
	modal_layer.add_child(modal_card)
	UiTheme.add_grain(modal_card, 0.055)
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", _px(10.0))
	modal_card.add_child(modal_box)


func _add_item(key: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = key.validate_node_name() + "Button"
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon = null
	button.custom_minimum_size = Vector2(0.0, _touch(54.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", fonts.get("mono"))
	button.add_theme_color_override("font_color", UiTheme.INK)
	button.add_theme_color_override("font_hover_color", UiTheme.INK)
	button.add_theme_color_override("font_focus_color", UiTheme.INK)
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
	if menu_box != null:
		menu_box.visible = false
	if menu_mist != null:
		menu_mist.visible = false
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
	if menu_box != null:
		menu_box.visible = true
	if menu_mist != null:
		menu_mist.visible = true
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
	# Главное действие — плотная светлая плашка с тёмным текстом и БЕЗ иконки:
	# галочка/иконка на ней наезжала на буквы «Пр» на реальном разрешении.
	var resume_pressed := func() -> void:
		modal_layer.visible = false
		page = ""
		start_requested.emit(true)
	var resume := _add_choice(row, "Продолжить", "check", true, resume_pressed, false)
	resume.name = "ResumeButton"
	# Главное действие — светлая плотная плашка с тёмным текстом, как активный
	# пункт PLAY в референсе: полупрозрачная полоска читалась как «грязный фон».
	for state: String in ["normal", "hover", "hover_pressed", "pressed", "focus"]:
		var style := UiTheme.button(state, ui_scale, 12.0)
		style.bg_color = Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.88) if state != "pressed" else UiTheme.PRESSED_BAND
		style.border_width_left = 0
		resume.add_theme_stylebox_override(state, style)
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		resume.add_theme_color_override(key, Color("211A13"))
	var fresh := _add_choice(row, "Новая смена", "", false, func() -> void:
		modal_layer.visible = false
		page = ""
		start_requested.emit(false))
	fresh.name = "NewShiftButton"
	# Фокус по умолчанию — «Продолжить».
	_focus(resume)


## `with_mark = false` — вариант с активным видом, но без галочки-узла «Check»
## (диалог продолжения смены: подпись главного действия не должна с ней слипаться).
func _add_choice(parent: Node, key: String, icon: String, active: bool, action: Callable, with_mark: bool = true) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Активный вариант помечаем галочкой и светлой рамкой: иконки вида «ru»/«pixel»
	# не существуют, поэтому признак выбора не может зависеть от имени кода.
	button.icon = _icon(icon) if (not active and _icon_exists(icon)) else null
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon = false
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(state, UiTheme.INK)
	button.custom_minimum_size = Vector2(0.0, _touch(54.0))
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
		# Выбранный вариант: плоская плашка + полоса 3 px слева + галочка в своём слоте.
		# Больше ничего: рамок по периметру в этой стилистике нет.
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var style := UiTheme.button(state, ui_scale, 12.0)
			style.border_width_left = 3
			style.border_color = UiTheme.ACCENT
			if state == "normal":
				style.bg_color = Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.08)
			# Место под галочку слева: между её правым краем (14+18 px) и текстом
			# остаётся ≥ 8 px и в ru/en, и в Terminus/Liberation.
			if with_mark:
				style.content_margin_left += _px(30.0)
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", UiTheme.INK)
	parent.add_child(button)
	if active and with_mark:
		# Галочка выбранного варианта слева, как в радиосписке: якоря держат её сами,
		# поэтому она не съезжает при любой ширине кнопки.
		var mark := TextureRect.new()
		mark.name = "Check"
		mark.texture = _icon("check")
		mark.modulate = UiTheme.ACCENT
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
	glyph.modulate = UiTheme.MUTED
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
	label.add_theme_color_override("font_color", UiTheme.MUTED)
	return label


func _footer_button(key: String, icon: String, action: Callable) -> Button:
	# Чистая фабрика: в контейнер кнопку добавляет вызывающий. Иначе
	# `modal_box.add_child(_footer_button(...))` добавлял один и тот же узел дважды
	# и Godot ругался «already has a parent» на каждой перестройке страницы.
	var button := Button.new()
	button.text = tr(key)
	button.icon = _icon(icon)
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(state, UiTheme.INK)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(0.0, _touch(54.0))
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
		# Тень текста: надписи читаются на любом фоне 3D-сцены без плашек.
		theme.set_color("font_shadow_color", "Label", UiTheme.SHADOW)
		theme.set_constant("shadow_offset_x", "Label", 1)
		theme.set_constant("shadow_offset_y", "Label", 2)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			theme.set_stylebox(state, "Button", UiTheme.button(state, ui_scale, 14.0))
		theme.set_color("font_color", "Button", UiTheme.INK)
		theme.set_color("font_hover_color", "Button", UiTheme.INK)
		theme.set_color("font_focus_color", "Button", UiTheme.INK)
		theme.set_color("font_pressed_color", "Button", UiTheme.INK)
		theme.set_color("font_disabled_color", "Button", UiTheme.MUTED)
		theme.set_color("font_shadow_color", "Button", UiTheme.SHADOW)
		theme.set_constant("shadow_offset_x", "Button", 1)
		theme.set_constant("shadow_offset_y", "Button", 2)
		theme.set_font_size("font_size", "Button", _fs(18))
		root.theme = theme
	if modal_card != null:
		modal_card.add_theme_stylebox_override("panel", _modal_style())


## Подложка меню: тот же матовый стиль `UiTheme.window`, что у страниц.
func _modal_style() -> StyleBoxFlat:
	return UiTheme.window(Color(0.051, 0.043, 0.035, 0.86), 24.0, ui_scale)


func _refresh_texts() -> void:
	if title_logo == null:
		return
	var english := _settings_language() == "en"
	title_logo.texture = load(TITLE_EN if english else TITLE_RU) as Texture2D
	for gap: Control in spacers:
		gap.custom_minimum_size = Vector2(0.0, _px(float(gap.get_meta("base", 18.0))))
	var keys := ["Начать игру", "Настройки", "Создатели", "Выйти"]
	for i in mini(keys.size(), buttons.size()):
		var button: Button = buttons[i]
		button.text = tr(keys[i]).to_upper()
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.icon = null
		button.add_theme_font_override("font", fonts.get("mono"))
		button.add_theme_font_size_override("font_size", _fs(20))
		button.custom_minimum_size = Vector2(0.0, _touch(54.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(button, ui_scale, 12.0)


# --- Вёрстка ---------------------------------------------------------------

func _layout() -> void:
	if menu_box == null or title_logo == null:
		return
	var vp := _viewport_size()
	var margin := _px(18.0)
	var available_width := maxf(_px(180.0), vp.x - float(safe["l"]) - float(safe["r"]) - margin * 2.0)
	var width := minf(_px(MENU_COLUMN_WIDTH), available_width)
	var inner_height := maxf(_px(240.0), vp.y - float(safe["t"]) - float(safe["b"]) - margin * 2.0)
	menu_box.custom_minimum_size = Vector2(width, 0.0)
	title_logo.custom_minimum_size = Vector2(width, width * 240.0 / 1024.0)
	menu_box.size = Vector2(width, 0.0)
	menu_box.reset_size()
	var height := minf(menu_box.get_combined_minimum_size().y, inner_height)
	var center_x := float(safe["l"]) + (vp.x - float(safe["l"]) - float(safe["r"])) * 0.5
	var center_y := float(safe["t"]) + (vp.y - float(safe["t"]) - float(safe["b"])) * 0.5 + vp.y * PANEL_CENTER_SHIFT
	menu_box.position = Vector2(center_x - width * 0.5, center_y - height * 0.5)
	menu_box.size = Vector2(width, height)
	# Дымка остаётся радиальной и полностью прозрачна по периферии.
	var mist_size := minf(maxf(width * 1.68, height * 1.10), minf(available_width, inner_height))
	menu_mist.size = Vector2(mist_size, mist_size)
	menu_mist.position = Vector2(center_x - mist_size * 0.5, center_y - mist_size * 0.5)
	_layout_modal()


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
	# Паддинг карточки — 24 px с каждой стороны.
	var content_width := maxf(180.0, width - _px(48.0))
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
	# Ширина по факту содержимого: Liberation-подписи шире Terminus, и без
	# перемера карточка растёт только вправо и уезжает от центра на 13–23 px.
	width = minf(maxf(width, modal_card.size.x), inner_width)
	# Высоту берём по минимуму содержимого, а не по текущему размеру карточки:
	# размер мог остаться от прошлой страницы и защёлкнуть неверную высоту.
	var measured := modal_box.get_combined_minimum_size().y + _px(48.0)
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
