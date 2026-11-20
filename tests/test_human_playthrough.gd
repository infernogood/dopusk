extends SceneTree

# A timing model, not a measurement of a real person's comprehension or vision.
# Drives viewport input and compares text and displayed pictogram texture identities.
# Texture comparison stands in for vision; this is not image recognition.
var scene: Node
var ui: OperatorUI
var paper: RequestPaperDisplay
var crt: CRTDisplay
var speed: float = 1.0
var words_per_minute: float = 180.0
var started: int
var rows: Array[Dictionary] = []
var totals: Dictionary = {}
var reading_rules_once: bool = false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run this test with graphics: it uses real viewport input.")
		quit(1)
		return
	if OS.has_environment("DOPUSK_PLAYTEST_SPEED"):
		speed = maxf(1.0, OS.get_environment("DOPUSK_PLAYTEST_SPEED").to_float())
	if OS.has_environment("DOPUSK_READING_WPM"):
		words_per_minute = maxf(30.0, OS.get_environment("DOPUSK_READING_WPM").to_float())
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	ui = scene.get_node("OperatorUI")
	paper = scene.get_node("RequestPaperDisplay")
	crt = scene.get_node("CRTDisplay")
	Engine.time_scale = speed
	await process_frame
	await start_from_menu()
	started = Time.get_ticks_msec()
	await select_item("Телефон")
	for page in 4:
		await read_text(scene.get_node("PhoneTutorial").phone_text(), "Инструктаж")
		await press_ui("Приступить" if page == 3 else "Продолжить")
	for delivery in 8:
		var begin := Time.get_ticks_msec()
		await wait_until(func() -> bool: return scene.get_node("Fax").state == FaxPrinter.State.READY, "Печать")
		await select_item("Факс")
		await wait_until(func() -> bool: return paper.available and ui.current_item == "Заявка" and not scene.get_node("DeskCamera").is_transitioning(), "Перенос листа")
		await read_text(paper.heading.text + "\n" + paper.body.text, "Чтение заявки")
		if not reading_rules_once:
			await read_text(paper.rules_text.text, "Чтение правил")
			reading_rules_once = true
		var expected := parse_paper(paper.body.text)
		var expected_mark := paper.cargo_icon.texture.resource_path
		await select_item("Пульт")
		await press_panel("call")
		await wait_until(func() -> bool: return not crt.mass_value.text.begins_with("—") and crt.glitch_remaining == 0.0, "Ожидание лифта")
		await select_item("Монитор")
		await read_text(crt.cargo_label.text + " " + crt.mass_value.text, "Чтение CRT")
		var actual := parse_crt()
		# Approximate time to inspect the image and count boxes; no image recognition.
		await dwell(2.0 + actual["count"] * 1.2, "Осмотр груза")
		await select_item("Заявка")
		await dwell(3.0, "Повторная сверка")
		var marks_match: bool = actual["marks"].all(func(mark: String) -> bool: return mark == expected_mark)
		var allow: bool = marks_match and expected["count"] == actual["count"] and actual["mass"] >= expected["min"] and actual["mass"] <= expected["max"]
		await dwell(2.0, "Решение")
		await select_item("Пульт")
		await press_panel("allow" if allow else "reject")
		await wait_until(func() -> bool: return scene.get_node("ElevatorPanel").can_activate("next"), "Доставка или возврат")
		await press_panel("next")
		rows.append({"request": delivery + 1, "decision": "Допуск" if allow else "Отказ", "seconds": (Time.get_ticks_msec() - begin) / 1000.0 * speed})
		print("Заявка %d/8: %s, %.1f с" % [delivery + 1, rows.back()["decision"], rows.back()["seconds"]])
	await select_item("Телефон")
	await read_text(scene.get_node("PhoneTutorial").phone_text(), "Финальный разговор")
	await press_ui("Завершить разговор")
	assert(scene.get_node("ShiftController").journal.size() == 8)
	assert(scene.get_node("ShiftController").score == 8)
	assert(ui.overlay.visible and not scene.get_node("ShiftController").closing_call_pending)
	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	var report := {"wall_seconds": elapsed, "modeled_seconds": elapsed * speed, "speed": speed, "reading_wpm": words_per_minute, "correct": 8, "deliveries": rows, "categories_seconds": totals, "limitations": "Scripted UI input, text comparison and displayed pictogram texture identity comparison as a stand-in for vision; assumed reading and visual inspection times. No OCR, image recognition, mistakes, hesitation or real human participant. Engine.time_scale is used only in accelerated runs."}
	var file := FileAccess.open("res://docs/previews/human_playthrough_props.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("PASS: viewport input and displayed pictogram comparison; 8/8 correct; wall %.1f s; modeled %.1f s; speed %.1fx" % [elapsed, elapsed * speed, speed])
	Engine.time_scale = 1.0
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func start_from_menu() -> void:
	## В GUI-запуске игра открывается в главном меню — игрок сначала жмёт «Начать игру».
	var mode: MenuMode = scene.get_node_or_null("MenuMode") as MenuMode
	if mode == null or not mode.blocks_interaction():
		return
	mode.start_game(false)
	await wait_until(func() -> bool: return mode.mode == MenuMode.Mode.PLAY and not scene.get_node("DeskCamera").is_transitioning(), "Выход из меню")
	assert(ui.visible, "HUD must be visible after starting from the menu")


func select_item(item: String) -> void:
	await dwell(0.8, "Управление")
	if not ui.current_item.is_empty():
		var cancel := InputEventKey.new()
		cancel.physical_keycode = KEY_ESCAPE
		cancel.pressed = true
		root.push_input(cancel)
		cancel = cancel.duplicate() as InputEventKey
		cancel.pressed = false
		root.push_input(cancel)
		assert(ui.current_item.is_empty(), "Esc should return to desk")
		await wait_until(func() -> bool: return not scene.get_node("DeskCamera").is_transitioning(), "Камера")
	await physics_frame
	var paths := {"Телефон": "Phone/InteractionArea", "Заявка": "RequestPaper/InteractionArea", "Монитор": "Monitor/InteractionArea", "Факс": "Fax/InteractionArea", "Пульт": "ElevatorPanel/InteractionArea"}
	var area: Area3D = scene.get_node(paths[item])
	var point := (scene.get_node("Camera3D") as Camera3D).unproject_position(area.global_position)
	var picked: String = scene.get_node("InteractionController")._pick(point)
	assert(picked == item or (item == "Пульт" and picked.begins_with("panel:")), "Cannot click prop: " + item + "; picked " + picked)
	click(point)
	await process_frame
	if item != "Факс":
		await wait_until(func() -> bool: return ui.current_item == item and not scene.get_node("DeskCamera").is_transitioning(), "Камера")

func press_ui(caption: String) -> void:
	var found: Button
	for button: Button in ui.content.find_children("*", "Button", true, false):
		if button.text == caption:
			found = button
			break
	assert(found != null and not found.disabled, "Unavailable UI button: " + caption)
	var scroll := ui.content.get_parent() as ScrollContainer
	scroll.ensure_control_visible(found)
	await process_frame
	await dwell(0.8, "Управление")
	await click_control(found)

func press_panel(action: String) -> void:
	await dwell(0.8, "Управление")
	var area: Area3D = scene.get_node("ElevatorPanel/Action" + action.capitalize())
	var point := (scene.get_node("Camera3D") as Camera3D).unproject_position(area.global_position)
	assert(scene.get_node("InteractionController")._pick(point) == "panel:" + action)
	click(point)
	await process_frame

func click_control(control: Control) -> void:
	assert(control.is_visible_in_tree() and not (control as Button).disabled)
	click(control.get_global_rect().get_center())
	await process_frame

func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	root.push_input(event)

func read_text(value: String, category: String) -> void:
	var words := RegEx.new()
	words.compile("\\S+")
	await dwell(maxf(2.0, words.search_all(value).size() * 60.0 / words_per_minute), category)

func dwell(seconds: float, category: String) -> void:
	var begin := Time.get_ticks_msec()
	await create_timer(seconds, false).timeout
	add_time(category, begin)

func wait_until(predicate: Callable, category: String) -> void:
	var begin := Time.get_ticks_msec()
	while not predicate.call():
		assert((Time.get_ticks_msec() - begin) / 1000.0 < 20.0 / speed + 5.0, "Timed out: " + category)
		await process_frame
	add_time(category, begin)

func add_time(category: String, begin: int) -> void:
	totals[category] = totals.get(category, 0.0) + (Time.get_ticks_msec() - begin) / 1000.0 * speed

func parse_paper(text: String) -> Dictionary:
	var re := RegEx.new()
	re.compile("Груз: ([^\\n]+)\\nМест: (\\d+)\\nМасса: ([\\d.]+)–([\\d.]+)")
	var parsed :=  re.search(text)
	assert(parsed != null, "Cannot read paper fields")
	return {"type": parsed.get_string(1), "count": parsed.get_string(2).to_int(), "min": parsed.get_string(3).to_float(), "max": parsed.get_string(4).to_float()}

func parse_crt() -> Dictionary:
	var re := RegEx.new()
	re.compile("№[^\\n]+\\nМЕСТ: (\\d+)")
	var parsed :=  re.search(crt.cargo_label.text)
	assert(parsed != null, "Cannot read CRT fields: " + crt.cargo_label.text)
	var marks: Array[String] = []
	assert(crt.cargo.visible)
	for place: Node3D in crt.cargo.get_children():
		var mark: MeshInstance3D = place.get_node("TopCargoMark")
		marks.append(mark.get_active_material(0).albedo_texture.resource_path)
	return {"marks": marks, "count": parsed.get_string(1).to_int(), "mass": crt.mass_value.text.to_float()}
