extends SceneTree
## E2b: смена языка перерисовывает уже нарисованные поверхности.
##
## Найдено живым запуском: HUD переключался на английский, а бланк заявки,
## надписи CRT и строка статуса пульта оставались на русском — они рендерятся
## один раз при появлении документа и не подписаны на `UiSettings.changed`.

func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(1280, 800)
	var settings := root.get_node_or_null("UiSettings")
	assert(settings != null, "UiSettings autoload must be available")
	settings.set_language("ru")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var shift: ShiftController = scene.get_node("ShiftController")
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var paper: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	assert(shift.start_shift(1), "shift 1 starts")
	shift.call("print_request") if shift.has_method("print_request") else null
	await process_frame
	paper.refresh(true)
	await process_frame
	# Ждём, пока документ появится у факса: без заявки подписи бланка пустые.
	for attempt in 120:
		if shift.current_request() != null:
			break
		await process_frame
	paper.refresh(true)
	await process_frame

	var ru_heading := crt.heading.text
	var ru_paper := paper.heading.text
	assert(ru_heading.begins_with("ЛИФТ"), "CRT starts in Russian: %s" % ru_heading)
	assert(ru_paper.contains("ЗАЯВКА") or ru_paper.is_empty(), "paper starts in Russian: %s" % ru_paper)

	settings.set_language("en")
	await process_frame
	await process_frame

	assert(crt.heading.text.begins_with("LIFT"), "CRT re-rendered in English, got %s" % crt.heading.text)
	assert(not crt.status_label.text.contains("СМЕНА") and not crt.status_label.text.contains("ОЖИДАНИЕ"),
		"CRT status re-rendered, got %s" % crt.status_label.text)
	if not ru_paper.is_empty():
		assert(paper.heading.text.begins_with("REQUEST"), "paper re-rendered in English, got %s" % paper.heading.text)
		assert(not paper.body.text.contains("Груз:"), "paper body re-rendered, got %s" % paper.body.text.substr(0, 40))
		# Дефект живого запуска: значение поля «От» оставалось русским.
		assert(not _has_cyrillic(paper.body.text), "no Russian left on the blank: %s" % paper.body.text)
		assert(paper.body.text.contains("Equipment warehouse") or paper.body.text.contains("warehouse"),
			"sender must be translated, got %s" % paper.body.text)
		assert(not _has_cyrillic(paper.rules_text.text), "no Russian in the rules: %s" % paper.rules_text.text)
		assert(not _has_cyrillic(paper.footer.text), "no Russian in the footer")
	assert(not panel.panel_status.text.contains("ЗАЯВК"), "panel status re-rendered, got %s" % panel.panel_status.text)

	# Шрифт бланка и CRT следует настройке (пиксельный режим — Terminus).
	settings.set_font("pixel")
	await process_frame
	assert(paper.body.get_theme_font("font").resource_path.contains("Terminus"),
		"blank must switch to Terminus in pixel mode")
	assert(crt.status_label.get_theme_font("font").resource_path.contains("Terminus"),
		"CRT must switch to Terminus in pixel mode")
	settings.set_font("default")

	settings.set_language("ru")
	await process_frame
	await process_frame
	assert(crt.heading.text.begins_with("ЛИФТ"), "CRT returns to Russian")
	if not ru_paper.is_empty():
		assert(paper.heading.text.begins_with("ЗАЯВКА"), "paper returns to Russian: %s" % paper.heading.text)

	print("PASS: language switch re-renders the request paper, CRT labels and panel status; fonts follow the setting")
	settings.clear_file_for_test() if settings.has_method("clear_file_for_test") else null
	scene.queue_free()
	await create_timer(0.2).timeout
	quit()


func _has_cyrillic(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x0400 and code <= 0x04FF:
			return true
	return false
