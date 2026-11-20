extends SceneTree
## E2: настройки интерфейса (`user://settings.json`).
##
## Проверяет дефолты при отсутствии и битом файле, запись/чтение, смену языка
## через `TranslationServer` и горячую смену шрифта HUD на Terminus TTF.

const SETTINGS_PATH := "user://settings.json"


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var settings: Node = root.get_node_or_null("UiSettings")
	assert(settings != null, "UiSettings autoload must be registered")

	# 1. Нет файла — дефолты.
	settings.clear_file_for_test() if settings.has_method("clear_file_for_test") else _remove_settings()
	settings._reload()
	assert(settings.language == "ru")
	assert(settings.font == "default")

	# 2. Битый файл — дефолты, а не падение.
	_write("не json вовсе")
	settings._reload()
	assert(settings.language == "ru")
	assert(settings.font == "default")
	assert(not str(settings.last_error).is_empty())

	# 3. Запись и чтение.
	settings.set_language("en")
	assert(settings.is_english())
	assert(TranslationServer.get_locale().begins_with("en"))
	assert(settings.save())
	assert(FileAccess.file_exists(SETTINGS_PATH))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	assert(parsed is Dictionary)
	assert(str((parsed as Dictionary).get("language", "")) == "en")
	settings.set_font("pixel")
	assert(str((JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH)) as Dictionary).get("font", "")) == "pixel")

	# 4. Значения не из списка не принимаются.
	settings.set_language("de")
	assert(settings.language == "en")
	settings.set_font("comic")
	assert(settings.font == "pixel")

	# 5. Горячая смена шрифта HUD: у Terminus свой путь ресурса.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var ui: OperatorUI = scene.get_node("OperatorUI")
	ui.apply_fonts("default")
	var default_font := ui.hud_font
	ui.apply_fonts("pixel")
	assert(ui.hud_font != default_font, "pixel mode must swap the HUD font")
	assert(ui.hud_font.resource_path.contains("TerminusTTF"), "pixel font must be Terminus TTF, got %s" % ui.hud_font.resource_path)
	assert(ui.status.get_theme_font("font") == ui.hud_font)
	assert(ui.heading_font.resource_path.contains("Terminus"))
	for label: Label in [ui.guidance_title, ui.tutorial_hint, ui.hint]:
		assert(label.get_theme_font("font") != null)
	ui.apply_fonts("default")
	assert(ui.hud_font.resource_path.contains("LiberationMono"))

	# 6. Пиксельный режим охватывает ВСЕ поверхности, а не только HUD:
	#    тема по умолчанию (карточка задачи, пауза, модальные окна), бланк
	#    заявки и эфир CRT раньше оставались Liberation.
	settings.set_font("default")
	settings.set_font("pixel")
	await process_frame
	assert((ui.ui_root.theme.default_font as Font).resource_path.contains("Terminus"),
		"theme default font must be Terminus in pixel mode")
	assert(ui.guidance_title.get_theme_font("font").resource_path.contains("Terminus"))
	assert(ui.tutorial_hint.get_theme_font("font").resource_path.contains("Terminus"))
	assert(ui.hint.get_theme_font("font").resource_path.contains("Terminus"))
	# Кнопки паузы создаются в `refresh()` из темы — проверяем на живом экране паузы.
	ui.paused = true
	ui.refresh()
	var pause_fonts: Array[String] = []
	for node: Node in ui.content.find_children("*", "Button", true, false):
		pause_fonts.append((node as Button).get_theme_font("font").resource_path)
	assert(pause_fonts.size() >= 3, "pause screen must have buttons, got %d" % pause_fonts.size())
	for path: String in pause_fonts:
		assert(path.contains("Terminus"), "pause button font must be Terminus, got %s" % path)
	for node: Node in ui.content.find_children("*", "Label", true, false):
		var path := (node as Label).get_theme_font("font").resource_path
		assert(path.contains("Terminus"), "pause label font must be Terminus, got %s" % path)
	ui.paused = false
	ui.refresh()
	# Бланк заявки и CRT следуют настройке сами (без участия HUD).
	var paper: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	assert(paper.font_mode == "pixel", "request blank follows the font setting")
	assert(paper.body.get_theme_font("font").resource_path.contains("Terminus"),
		"request blank must be Terminus in pixel mode")
	assert(crt.status_label.get_theme_font("font").resource_path.contains("Terminus"),
		"CRT feed must be Terminus in pixel mode")
	# И обратно: переключатель работает в обе стороны.
	settings.set_font("default")
	await process_frame
	assert(paper.body.get_theme_font("font").resource_path.contains("LiberationMono"))
	assert(crt.status_label.get_theme_font("font").resource_path.contains("LiberationMono"))
	assert((ui.ui_root.theme.default_font as Font).resource_path.contains("LiberationSans"))

	# Возвращаем дефолтные настройки, чтобы не влиять на другие тесты.
	settings.set_language("ru")
	settings.set_font("default")
	_remove_settings()
	print("PASS: settings defaults, broken file, save/read, language switch, hot font swap, all surfaces")
	scene.queue_free()
	await create_timer(0.2).timeout
	quit()


func _write(text: String) -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	assert(file != null)
	file.store_string(text)
	file.close()


func _remove_settings() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("settings.json"):
		dir.remove("settings.json")
