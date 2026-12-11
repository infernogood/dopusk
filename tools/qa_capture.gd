extends SceneTree
## Матрица тёплой индустриальной UI-системы.
## Снимает ru/en × default/pixel: меню, настройки, создателей, продолжение,
## игровой HUD, туториал телефона и паузу. Запускается повторно в портрете.
##
## Пример: --script tools/qa_capture.gd -- --out=res://build/qa_portrait/

const DEFAULT_OUT := "res://build/qa/"
var out_dir := DEFAULT_OUT
var scene: Node
var mode: MenuMode
var menu: MainMenu
var settings: Node
var ui: OperatorUI
var shift: ShiftController
var save_service: Node

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	if OS.has_environment("DOPUSK_QA_SPEED"):
		Engine.time_scale = maxf(1.0, OS.get_environment("DOPUSK_QA_SPEED").to_float())
	call_deferred("run")

func shot(name: String, wait_seconds: float = 0.35) -> void:
	await create_timer(wait_seconds).timeout
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out_dir + name + ".png")
	print("shot ", name, " [", TranslationServer.get_locale(), " ", str(settings.font if settings != null else "?"), ", ", root.size, "]")

func run() -> void:
	settings = root.get_node_or_null("UiSettings")
	save_service = root.get_node_or_null("SaveService")
	if settings == null:
		push_error("FAIL: UiSettings autoload is unavailable")
		quit(1)
		return
	settings.set_language("ru")
	settings.set_font("default")
	scene = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await create_timer(1.2).timeout
	mode = scene.get_node("MenuMode")
	menu = mode.menu
	ui = scene.get_node("OperatorUI")
	shift = scene.get_node("ShiftController")
	if menu == null:
		push_error("FAIL: menu is not available in graphical QA")
		quit(1)
		return

	# --- Главная страница: оба языка и оба встроенных семейства шрифтов. ---
	for locale: String in ["ru", "en"]:
		for font_mode: String in ["default", "pixel"]:
			_apply(locale, font_mode)
			menu.show_menu()
			await shot("menu_%s_%s" % [locale, font_mode])

	# --- Настройки: выбранные language/font markers, локализация и шрифт. ---
	for locale: String in ["ru", "en"]:
		for font_mode: String in ["default", "pixel"]:
			_apply(locale, font_mode)
			menu.open_settings()
			await shot("settings_%s_%s" % [locale, font_mode])
		menu._close_modal()

	# --- Создатели и диалог продолжения. ---
	for locale: String in ["ru", "en"]:
		for font_mode: String in ["default", "pixel"]:
			_apply(locale, font_mode)
			menu.open_credits()
			await shot("credits_%s_%s" % [locale, font_mode])
			menu._close_modal()
			if save_service != null and save_service.has_method("save_session"):
				save_service.save_session(shift)
				menu._open_page("continue")
				await shot("continue_%s_%s" % [locale, font_mode])
				menu._close_modal()

	# --- Игровой HUD и обучающий звонок. ---
	mode.start_game(false)
	await create_timer(1.6).timeout
	for locale: String in ["ru", "en"]:
		for font_mode: String in ["default", "pixel"]:
			_apply(locale, font_mode)
			await shot("hud_%s_%s" % [locale, font_mode], 0.45)
			ui.open_item("Телефон")
			await shot("phone_tutorial_%s_%s" % [locale, font_mode], 0.75)
			ui.close()
			ui.pause_requested.emit()
			await shot("pause_%s_%s" % [locale, font_mode], 0.45)
			ui.pause_requested.emit()
			await process_frame

	if save_service != null and save_service.has_method("clear_session"):
		save_service.clear_session()
	print("DONE: QA matrix saved to ", out_dir, " viewport=", root.size)
	quit()

func _apply(locale: String, font_mode: String) -> void:
	settings.set_language(locale)
	settings.set_font(font_mode)
