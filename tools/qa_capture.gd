extends SceneTree
## Матрица скриншотов для визуального QA.
##
## Покрывает все 4 дефекта живой проверки:
## 1. карточка текущей задачи в пиксельном режиме (ru/en);
## 2. экран паузы в пиксельном режиме (ru/en);
## 3. бланк заявки крупным планом в en (перевод поля «От», шрифт);
## 4. модальные окна (телефон, журнал) и обратное переключение на дефолт.

const OUT := "res://build/qa/"

## Каталог можно переопределить аргументом пользователя:
## `--script tools/qa_capture.gd -- --out=res://build/qa_portrait/`
var out_dir: String = OUT

var scene: Node
var mode: MenuMode
var menu: MainMenu
var settings: Node
var ui: OperatorUI
var paper: RequestPaperDisplay
var shift: ShiftController

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("run")

func shot(name: String, settle: float = 0.35) -> void:
	await create_timer(settle).timeout
	await process_frame
	root.get_texture().get_image().save_png(out_dir + name + ".png")
	print("shot ", name, " [", TranslationServer.get_locale(), " ", str(settings.font if settings != null else "?"), "]")

## Бланк — это SubViewport 768×1152: снимаем его текстуру напрямую,
## иначе на общем плане текст не разобрать.
func paper_shot(name: String) -> void:
	paper.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := paper.viewport.get_texture().get_image()
	image.save_png(out_dir + name + ".png")
	print("shot ", name, " [", TranslationServer.get_locale(), " ", str(settings.font if settings != null else "?"), "]")

func run() -> void:
	settings = root.get_node_or_null("UiSettings")
	if settings != null:
		settings.set_language("ru")
		settings.set_font("default")
	scene = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await create_timer(1.2).timeout
	mode = scene.get_node("MenuMode")
	menu = mode.menu
	ui = scene.get_node("OperatorUI")
	paper = scene.get_node("RequestPaperDisplay")
	shift = scene.get_node("ShiftController")
	if menu == null:
		print("FAIL: меню не создано")
		quit()
		return

	# --- Меню: 2 шрифта, ru/en, настройки, создатели, диалог продолжения ---------
	await shot("menu_main")
	settings.set_font("pixel")
	await shot("menu_main_pixel")
	menu.open_settings()
	await shot("menu_settings_pixel")
	settings.set_font("default")
	await shot("menu_settings_rebuilt")
	settings.set_font("pixel")
	await create_timer(0.2).timeout
	menu.open_settings()
	await shot("menu_settings")
	settings.set_language("en")
	await create_timer(0.2).timeout
	menu.open_settings()
	await shot("menu_settings_en")
	menu._close_modal()
	await shot("menu_main_en")
	menu.open_credits()
	await shot("menu_credits_en")
	menu._close_modal()
	settings.set_language("ru")
	await create_timer(0.2).timeout
	menu.open_credits()
	await shot("menu_credits")
	menu._close_modal()
	var save := root.get_node_or_null("SaveService")
	if save != null:
		save.save_session(shift)
		menu._open_page("continue")
		await shot("menu_continue")
		save.clear_session()
		menu._close_modal()

	# --- Игра: карточка текущей задачи (дефект 1) ------------------------------
	# Карточка живёт, пока идёт инструктаж, поэтому снимаем её до получения заявки.
	settings.set_font("default")
	mode.start_game(false)
	await create_timer(1.8).timeout
	await shot("game_desk_default", 0.5)
	settings.set_font("pixel")
	await shot("game_desk_pixel", 0.5)
	settings.set_language("en")
	await shot("game_desk_en_pixel", 0.5)
	settings.set_language("ru")

	# --- Заявка, телефон, пауза в пиксельном режиме ----------------------------
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await shot("game_desk_pixel_fax", 0.4)
	# Что именно отпечаталось на физическом листе: снимок печати, а не живой бланк.
	var printed: Texture2D = (paper.surface.material_override as StandardMaterial3D).albedo_texture
	printed.get_image().save_png(out_dir + "paper_printed_ru_pixel.png")
	ui.open_item("Заявка")
	await shot("game_paper_reading_pixel", 0.8)
	ui.close()
	ui.open_item("Телефон")
	await shot("game_phone_pixel", 1.0)
	ui.close()
	ui.pause_requested.emit()
	await shot("game_pause_pixel")
	ui.pause_requested.emit()

	# --- Бланк крупным планом: 2 языка × 2 шрифта (дефекты 3 и 4) --------------
	await paper_shot("paper_ru_pixel")
	settings.set_language("en")
	await create_timer(0.3).timeout
	await paper_shot("paper_en_pixel")
	settings.set_font("default")
	await create_timer(0.3).timeout
	await paper_shot("paper_en_default")
	settings.set_language("ru")
	await create_timer(0.3).timeout
	await paper_shot("paper_ru_default")

	# --- Английский интерфейс целиком (телефон и пауза) ------------------------
	settings.set_font("pixel")
	settings.set_language("en")
	await create_timer(0.3).timeout
	ui.open_item("Телефон")
	await shot("game_phone_en_pixel", 1.0)
	ui.close()
	ui.pause_requested.emit()
	await shot("game_pause_en_pixel")
	ui.pause_requested.emit()

	# --- Обратное переключение на дефолтный шрифт -------------------------------
	settings.set_font("default")
	settings.set_language("ru")
	await create_timer(0.3).timeout
	ui.pause_requested.emit()
	await shot("game_pause_default")
	ui.pause_requested.emit()
	print("DONE")
	quit()
