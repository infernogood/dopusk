extends SceneTree
## E2: главное меню без коробки, локализованный логотип и равные кнопки.
## Проверяет ru/en × default/pixel, состояния, модальные маркеры и безопасную вёрстку.

const MENU_PATH := "res://scenes/main_menu.tscn"
const ITEM_KEYS := ["Начать игру", "Настройки", "Создатели", "Выйти"]
const SIZES: Array[Vector2i] = [Vector2i(1280, 800), Vector2i(720, 1280)]

var menu: MainMenu
var errors := 0
var settings: Node
var saved_language := "ru"
var saved_font := "default"

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		push_error("FAIL: " + message)

func settle() -> void:
	await process_frame
	await process_frame

func run() -> void:
	root.size = SIZES[0]
	await settle()
	settings = root.get_node_or_null("UiSettings")
	if settings != null:
		saved_language = str(settings.language)
		saved_font = str(settings.font)
		settings.set_language("ru")
		settings.set_font("default")
	var packed: PackedScene = load(MENU_PATH)
	check(packed != null, "main_menu.tscn exists")
	menu = packed.instantiate() as MainMenu if packed != null else null
	check(menu != null, "root node is MainMenu")
	if menu == null:
		quit()
		return
	root.add_child(menu)
	await settle()
	menu.show_menu()
	await settle()

	_check_menu_structure(Vector2(1280, 800), "landscape initial")
	for locale: String in ["ru", "en"]:
		for font_mode: String in ["default", "pixel"]:
			_set_locale_font(locale, font_mode)
			await settle()
			_check_menu_structure(Vector2(1280, 800), "%s/%s" % [locale, font_mode])
			menu.open_settings()
			await settle()
			_check_settings_markers(locale, font_mode)
			check(not menu.menu_mist.is_visible_in_tree(), "%s/%s: mist hidden behind modal" % [locale, font_mode])
			check(not menu.title_logo.is_visible_in_tree(), "%s/%s: logo hidden behind modal" % [locale, font_mode])
			check(not menu.menu_box.is_visible_in_tree(), "%s/%s: menu list hidden behind modal" % [locale, font_mode])
			var card_style := menu.modal_card.get_theme_stylebox("panel") as StyleBoxFlat
			check(card_style != null, "%s/%s: modal surface has a style" % [locale, font_mode])
			if card_style != null:
				check(card_style.bg_color.a >= 0.84 and card_style.bg_color.a <= 0.88,
					"%s/%s: modal alpha %.2f" % [locale, font_mode, card_style.bg_color.a])
				check(card_style.corner_radius_top_left == 0, "%s/%s: modal corners are square" % [locale, font_mode])
			check(menu.modal_card.find_child("PanelGrain", false, false) != null,
				"%s/%s: modal has subtle grain overlay" % [locale, font_mode])
			menu._close_modal()
			await settle()

	await _check_continue_dialog()
	await _check_credits()

	# Узкий портрет дополнительно проверяет safe-area центрирование и равные ширины.
	root.size = SIZES[1]
	await settle()
	menu._on_viewport_resized()
	await settle()
	_check_menu_structure(Vector2(720, 1280), "portrait")

	if settings != null:
		settings.set_language(saved_language)
		settings.set_font(saved_font)
		await settle()
	if errors == 0:
		print("PASS: localized grunge menu ru/en × default/pixel, no MenuPlate/icons, equal buttons, marker gaps, modal isolation, landscape/portrait")
	menu.queue_free()
	await settle()
	quit()

func _set_locale_font(locale: String, font_mode: String) -> void:
	if settings != null:
		settings.set_language(locale)
		settings.set_font(font_mode)
	else:
		TranslationServer.set_locale(locale)
		menu._reload_fonts()
		menu._refresh_texts()
		menu._layout()

func _check_menu_structure(viewport_size: Vector2, tag: String) -> void:
	var items := menu.menu_items()
	check(items.size() == 4, "%s: exactly four menu actions, got %d" % [tag, items.size()])
	check(menu.find_child("MenuPlate", true, false) == null, "%s: no MenuPlate/external rectangular panel" % tag)
	check(menu.menu_box.get_parent() == menu.root and not (menu.menu_box.get_parent() is PanelContainer),
		"%s: text cluster has no enclosing panel" % tag)
	check(menu.menu_mist.texture != null and menu.menu_mist.texture.resource_path == "res://assets/ui/menu_mist.png",
		"%s: radial mist asset behind the cluster" % tag)
	check(menu.menu_mist.get_index() < menu.menu_box.get_index(), "%s: mist is behind title and buttons" % tag)
	check(menu.title_logo is TextureRect and menu.title_logo.texture != null, "%s: title is a TextureRect logo" % tag)
	var expected_logo := "res://assets/ui/title_en.png" if TranslationServer.get_locale().begins_with("en") else "res://assets/ui/title_ru.png"
	if menu.title_logo.texture != null:
		check(menu.title_logo.texture.resource_path == expected_logo,
			"%s: localized logo %s, expected %s" % [tag, menu.title_logo.texture.resource_path, expected_logo])
		var texture_size := menu.title_logo.texture.get_size()
		check(texture_size.x / maxf(texture_size.y, 1.0) > 3.5, "%s: logo keeps its wide aspect ratio" % tag)
	check(menu.menu_box.get_child_count() == 7, "%s: logo + 2 spacers + exactly 4 buttons" % tag)
	var widths: Array[float] = []
	for i in mini(items.size(), ITEM_KEYS.size()):
		var button := items[i]
		check(button.text == tr(ITEM_KEYS[i]).to_upper(), "%s: item %d caption '%s'" % [tag, i, button.text])
		check(button.icon == null, "%s: item %d has no icon" % [tag, i])
		check(button.alignment == HORIZONTAL_ALIGNMENT_CENTER, "%s: item %d text is centered" % [tag, i])
		check(button.size_flags_horizontal == Control.SIZE_EXPAND_FILL, "%s: item %d expands to column width" % [tag, i])
		check(button.custom_minimum_size.y >= 52.0, "%s: item %d minimum touch height %s" % [tag, i, button.custom_minimum_size.y])
		check(button.size.y >= 52.0, "%s: item %d rendered height %s" % [tag, i, button.size.y])
		widths.append(button.size.x)
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var style := button.get_theme_stylebox(state) as StyleBoxFlat
			check(style != null, "%s: item %d state %s is flat" % [tag, i, state])
			if style != null:
				check(style.corner_radius_top_left == 0, "%s: item %d %s has sharp corners" % [tag, i, state])
				if i > 0:
					var reference := items[0].get_theme_stylebox(state) as StyleBoxFlat
					check(reference != null and style.bg_color.is_equal_approx(reference.bg_color),
						"%s: item %d %s highlight matches item 0" % [tag, i, state])
					if reference != null:
						check(is_equal_approx(style.content_margin_left, reference.content_margin_left)
							and is_equal_approx(style.content_margin_right, reference.content_margin_right),
							"%s: item %d %s uses identical highlight geometry" % [tag, i, state])
		var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
		var hover := button.get_theme_stylebox("hover") as StyleBoxFlat
		var pressed := button.get_theme_stylebox("pressed") as StyleBoxFlat
		var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
		if normal != null and hover != null and pressed != null and focus != null:
			check(normal.bg_color.a == 0.0, "%s: item %d normal is transparent" % [tag, i])
			check(absf(hover.bg_color.a - 0.12) < 0.01, "%s: item %d hover alpha %.2f" % [tag, i, hover.bg_color.a])
			check(absf(pressed.bg_color.a - 0.36) < 0.01, "%s: item %d pressed alpha %.2f" % [tag, i, pressed.bg_color.a])
			check(focus.bg_color.a > hover.bg_color.a, "%s: item %d focus differs from hover" % [tag, i])
	for width in widths:
		check(widths.is_empty() or absf(width - widths[0]) <= 1.0, "%s: all four button widths match (%s)" % [tag, widths])
	if not widths.is_empty():
		var safe := menu.safe
		var actual_viewport := menu.get_viewport().get_visible_rect().size
		var expected_center := float(safe["l"]) + (actual_viewport.x - float(safe["l"]) - float(safe["r"])) * 0.5
		check(absf(menu.menu_box.get_global_rect().get_center().x - expected_center) <= 2.0,
			"%s: column respects safe-area horizontal center" % tag)
		check(menu.menu_box.get_global_rect().position.y >= float(safe["t"]) - 1.0,
			"%s: column starts inside safe area" % tag)
		check(menu.menu_box.get_global_rect().end.y <= actual_viewport.y - float(safe["b"]) + 1.0,
			"%s: all actions fit above safe-area bottom" % tag)
	if items.size() == 4:
		var exit_gap_dp := (items[3].get_global_rect().position.y - items[2].get_global_rect().end.y) / menu.ui_scale
		check(exit_gap_dp >= 20.0 and exit_gap_dp <= 24.0,
			"%s: exit action has a 20–24 dp lead-in, got %.1f" % [tag, exit_gap_dp])

func _check_settings_markers(locale: String, font_mode: String) -> void:
	var buttons := _buttons(menu.modal_box)
	var active := 0
	for button: Button in buttons:
		if not button.get_meta("active", false):
			continue
		active += 1
		var mark := button.find_child("Check", false, false) as TextureRect
		check(mark != null, "%s/%s: active choice '%s' has a marker" % [locale, font_mode, button.text])
		if mark == null:
			continue
		var style := button.get_theme_stylebox("normal") as StyleBoxFlat
		check(style != null and style.border_width_left >= 2,
			"%s/%s: active choice '%s' has one accent strip" % [locale, font_mode, button.text])
		if style != null:
			check(style.border_color.is_equal_approx(UiTheme.ACCENT), "%s/%s: active marker uses amber, not a white frame" % [locale, font_mode])
			var text_left := button.get_global_rect().position.x + style.content_margin_left
			var gap := text_left - mark.get_global_rect().end.x
			check(gap >= 6.0 * menu.ui_scale, "%s/%s: '%s' marker/text gap %.1f" % [locale, font_mode, button.text, gap])
	check(active == 2, "%s/%s: exactly language and font choices are active, got %d" % [locale, font_mode, active])

func _check_continue_dialog() -> void:
	menu._open_page("continue")
	await settle()
	var resume := menu.modal_box.find_child("ResumeButton", true, false) as Button
	var fresh := menu.modal_box.find_child("NewShiftButton", true, false) as Button
	check(resume != null and resume.text == tr("Продолжить"), "continue dialog has Resume")
	if resume != null:
		check(resume.icon == null, "ResumeButton has no icon")
		check(resume.find_child("Check", true, false) == null, "ResumeButton has no check overlay")
		check(resume.get_node_or_null("Check") == null, "ResumeButton has no direct check child")
		var style := resume.get_theme_stylebox("normal") as StyleBoxFlat
		check(style != null and style.content_margin_left == style.content_margin_right,
			"ResumeButton reserves no check lane")
	check(fresh != null and fresh.find_child("Check", true, false) == null, "NewShiftButton has no check overlay")
	check(menu.menu_box.is_visible_in_tree() == false and menu.menu_mist.is_visible_in_tree() == false,
		"continue page hides main menu and mist")
	menu._close_modal()
	await settle()

func _check_credits() -> void:
	menu.open_credits()
	await settle()
	var urls: Array[String] = []
	for button: Button in _buttons(menu.modal_box):
		if not button.tooltip_text.is_empty():
			urls.append(button.tooltip_text)
	check(urls.size() == 2, "credits has two creator links")
	check(urls.has("https://github.com/Byntonna") and urls.has("https://github.com/infernogood"), "credits URLs stay intact")
	menu._close_modal()
	await settle()

func _buttons(parent: Node) -> Array[Button]:
	var result: Array[Button] = []
	for node: Node in parent.find_children("*", "Button", true, false):
		result.append(node as Button)
	return result
