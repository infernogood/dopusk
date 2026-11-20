extends SceneTree
## E2: структура главного меню (пункты, иконки, окна настроек/создателей/продолжения).
##
## Меню строится в headless (сцена `main_menu.tscn` инстанцируется напрямую), но
## `MenuMode` в headless его не создаёт — это проверяет test_menu_mode.

const MENU_PATH := "res://scenes/main_menu.tscn"
const ITEM_KEYS := ["Начать игру", "Настройки", "Создатели", "Выйти"]

var menu: MainMenu
var errors: int = 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		push_error("FAIL: " + message)


func run() -> void:
	# Headless открывает viewport 64x64 — вёрстка считается по нему. Задаём рабочий размер.
	root.size = Vector2i(1280, 800)
	await process_frame
	var packed: PackedScene = load(MENU_PATH)
	check(packed != null, "main_menu.tscn exists")
	menu = packed.instantiate() as MainMenu
	check(menu != null, "root node is MainMenu")
	root.add_child(menu)
	await process_frame
	await process_frame
	menu.show_menu()
	await process_frame

	# 1. Четыре пункта в порядке ТЗ, у каждого иконка и кириллица.
	var items := menu.menu_items()
	check(items.size() == 4, "4 menu items, got %d" % items.size())
	for i in mini(items.size(), ITEM_KEYS.size()):
		var button: Button = items[i]
		check(button.text == tr(ITEM_KEYS[i]), "item %d caption %s" % [i, button.text])
		check(button.icon != null, "item %d has an icon" % i)
		check(button.custom_minimum_size.y >= 48.0, "item %d touch height %s" % [i, button.custom_minimum_size.y])
		for state: String in ["normal", "hover", "pressed", "focus"]:
			check(button.get_theme_stylebox(state) != null, "item %d state %s" % [i, state])
		# hover должен быть мягче focus, иначе состояния неразличимы на ощупь.
		var hover := button.get_theme_stylebox("hover") as StyleBoxFlat
		var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
		check(hover != null and focus != null, "item %d hover/focus styleboxes" % i)
		if hover != null and focus != null:
			check(hover.border_color.v < focus.border_color.v, "item %d hover edge is dimmer than focus" % i)
			check(hover.bg_color.v > button.get_theme_stylebox("normal").bg_color.v, "item %d hover is lighter than normal" % i)

	# 2. Панель по центру и с полупрозрачной подложкой.
	var panel := menu.panel
	check(panel != null, "menu panel exists")
	var vp := menu.get_viewport().get_visible_rect().size
	var center_offset := absf(panel.position.x + panel.size.x * 0.5 - vp.x * 0.5)
	check(center_offset <= 2.0, "panel horizontally centered, offset %s" % center_offset)
	var box := panel.get_theme_stylebox("panel") as StyleBoxFlat
	check(box != null, "panel stylebox is StyleBoxFlat")
	if box != null:
		check(box.corner_radius_top_left >= 6 and box.corner_radius_top_left <= 20, "panel corner radius %d" % box.corner_radius_top_left)
		check(box.bg_color.a >= 0.72 and box.bg_color.a <= 0.9, "panel alpha %s" % box.bg_color.a)

	# 2b. Из меню убраны пояснения: только заголовок, две линии и четыре пункта.
	check(menu.find_child("Subtitle", true, false) == null, "no subtitle node in the main menu")
	check(menu.find_child("Hint", true, false) == null, "no hint node in the main menu")
	check(_labels(menu.menu_box).size() == 1, "only the title label is left in the menu: %s" % [_labels(menu.menu_box)])
	check(menu.menu_box.get_child_count() == 7, "title + 2 rules + 4 items = 7 children, got %d" % menu.menu_box.get_child_count())
	# Панель сжалась до содержимого: никакого запаса под удалённые подписи не осталось.
	await process_frame
	var content_h: float = menu.menu_box.get_combined_minimum_size().y
	var padding: float = 36.0 * menu.ui_scale
	check(panel.size.y <= content_h + padding + 2.0, "panel height %s fits its content %s + padding %s" % [panel.size.y, content_h, padding])
	check(panel.size.y <= vp.y * 0.55, "panel is compact, height %s of %s" % [panel.size.y, vp.y])
	var vcenter: float = float(menu.safe["t"]) + (vp.y - float(menu.safe["t"]) - float(menu.safe["b"])) * 0.5 + vp.y * MainMenu.PANEL_CENTER_SHIFT
	var v_offset := absf(panel.position.y + panel.size.y * 0.5 - vcenter)
	check(v_offset < 4.0, "panel stays vertically centered, offset %s" % v_offset)

	# 3. Настройки: язык, оба шрифта, «Назад»; выбор помечен галочкой. Образца шрифта нет.
	menu.open_settings()
	await process_frame
	var captions := _captions(menu.modal_box)
	check(captions.has("Русский") and captions.has("English"), "language choices %s" % [captions])
	check(captions.has(UiTheme.FONT_LABEL_DEFAULT), "default font label")
	check(captions.has(UiTheme.FONT_LABEL_PIXEL), "pixel font label")
	check(captions.has("Назад"), "back button")
	check(menu.modal_box.find_child("FontSample", true, false) == null, "font sample frame is gone")
	check(_find_label(menu.modal_box, "FontPreview") == null, "font sample label is gone")
	var settings_texts := _labels(menu.modal_box)
	check(not settings_texts.has(tr("Образец шрифта")), "no font-sample caption: %s" % [settings_texts])
	check(not settings_texts.has(tr("Съешь ещё этих мягких французских булок")), "no pangram preview: %s" % [settings_texts])
	check(not settings_texts.has(tr("Настройки сохраняются автоматически")), "no autosave note: %s" % [settings_texts])
	# Ровно: заголовок, линия, «Язык», ряд языков, «Шрифт», колонка шрифтов, линия, «Назад».
	check(menu.modal_box.get_child_count() == 8, "settings page has 8 children, got %d" % menu.modal_box.get_child_count())
	var selected := 0
	for button: Button in _buttons(menu.modal_box):
		if button.get_meta("active", false):
			selected += 1
			# Галочка вынесена в правый слот отдельным узлом, чтобы не сдвигать текст.
			check(button.find_child("Check", true, false) != null, "active choice has a check mark: %s" % button.text)
	check(selected == 2, "one language and one font are marked active, got %d" % selected)
	check(menu.panel.visible == false, "menu list hidden behind the settings page")

	# 4. Карточка настроек не растягивается на весь экран.
	await process_frame
	check(menu.modal_card.size.y < vp.y * 0.9, "settings card height %s of %s" % [menu.modal_card.size.y, vp.y])

	# 5. Создатели: две карточки с точными ссылками из ТЗ, без лишней подписи.
	menu.open_credits()
	await process_frame
	var urls: Array[String] = []
	for button: Button in _buttons(menu.modal_box):
		if not button.tooltip_text.is_empty():
			urls.append(button.tooltip_text)
	check(urls.size() == 2, "two creator cards, got %d" % urls.size())
	check(urls.has("https://github.com/Byntonna"), "Grudin url %s" % [urls])
	check(urls.has("https://github.com/infernogood"), "Deys url %s" % [urls])
	var credits_texts := _labels(menu.modal_box)
	check(not credits_texts.has(tr("Иконка GitHub открывает профиль в браузере.")), "no github hint: %s" % [credits_texts])
	# Заголовок, линия, две карточки, «Назад» — без пустой зоны между карточками и кнопкой.
	check(menu.modal_box.get_child_count() == 6, "credits page has 6 children (heading, rule, 2 cards, rule, back), got %d" % menu.modal_box.get_child_count())
	await process_frame
	check(menu.modal_card.size.y < vp.y * 0.9, "credits card height %s of %s" % [menu.modal_card.size.y, vp.y])

	# 6. Диалог продолжения: фокус по умолчанию на «Продолжить».
	menu._close_modal()
	await process_frame
	check(menu.panel.visible, "menu list returns after closing a page")
	menu._open_page("continue")
	await process_frame
	var resume := menu.modal_box.find_child("ResumeButton", true, false) as Button
	var fresh := menu.modal_box.find_child("NewShiftButton", true, false) as Button
	check(resume != null and resume.text == tr("Продолжить"), "resume button")
	check(fresh != null and fresh.text == tr("Новая смена"), "new shift button")
	var focus := menu.get_viewport().gui_get_focus_owner()
	check(focus == resume, "focus starts on resume, got %s" % [focus])

	if errors == 0:
		print("PASS: 4 items with icons, centered compact panel, settings 2 choices only, credits urls, resume dialog focus")
	menu.queue_free()
	await process_frame
	quit()


func _buttons(parent: Node) -> Array[Button]:
	var result: Array[Button] = []
	for node: Node in parent.find_children("*", "Button", true, false):
		result.append(node as Button)
	return result


func _captions(parent: Node) -> Array[String]:
	var result: Array[String] = []
	for button: Button in _buttons(parent):
		result.append(button.text)
	return result


func _find_label(parent: Node, name: String) -> Label:
	return parent.find_child(name, true, false) as Label


func _labels(parent: Node) -> Array[String]:
	var result: Array[String] = []
	for node: Node in parent.find_children("*", "Label", true, false):
		result.append((node as Label).text)
	return result
