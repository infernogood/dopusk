extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var tutorial: PhoneTutorial = scene.get_node("PhoneTutorial")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var shift: ShiftController = scene.get_node("ShiftController")
	var lift := shift.elevator
	lift.set_process(false)
	lift.doors.animation_seconds = 0.0
	assert(tutorial.ringing() and tutorial.ring_timer.time_left > 0)
	assert(ui.tutorial_hint.text.contains("ВХОДЯЩИЙ"))
	ui.open_item("Телефон")
	assert(tutorial.answered and not tutorial.ringing() and tutorial.ring_timer.is_stopped())
	await assert_phone_panel_fit(ui)
	if DisplayServer.get_name() == "headless":
		tutorial.advance()
	else:
		await process_frame
		await process_frame
		press_button(ui, "Продолжить", false)
		assert(tutorial.page == 1)
	ui.close()
	ui.open_item("Телефон")
	assert(tutorial.page == 1 and tutorial.phone_text() == PhoneTutorial.INTRO[1])
	scene._toggle_pause()
	var page := tutorial.page
	await create_timer(0.1).timeout
	assert(tutorial.page == page)
	scene._toggle_pause()
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		press_button(ui, "Продолжить", true)
		assert(tutorial.page == 2)
	for i in (3 if DisplayServer.get_name() == "headless" else 2):
		tutorial.advance()
	assert(tutorial.intro_complete and ui.current_item.is_empty())
	assert(tutorial.guidance().contains("Факс печатает"))
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	ui.open_item("Заявка")
	assert(tutorial.guidance().contains("Вызвать лифт"))
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	assert(tutorial.guidance().contains("Дождитесь"))
	lift._process(4.0)
	assert(shift.phase == ShiftController.Phase.INSPECTION)
	assert(tutorial.guidance().contains("Откройте телевизор") and tutorial.guidance().contains("знаки"))
	ui.open_item("Монитор")
	assert(tutorial.guidance().contains("три условия"))
	shift.decide(false) # Deliberately wrong: tutorial must not reveal correctness.
	assert(not tutorial.guidance().contains("ошиб") and not tutorial.phone_text().contains("следовало"))
	lift._process(4.0)
	assert(tutorial.guidance().contains("самостоятельно"))
	shift.next_request()
	assert(not tutorial.active() and tutorial.guidance().is_empty() and ui.tutorial_hint.text.contains("Факс печатает"))
	scene._restart()
	assert(tutorial.ringing() and tutorial.page == 0 and not tutorial.paper_seen)
	ui.open_item("Телефон")
	tutorial.skip()
	assert(not tutorial.active() and tutorial.ring_timer.is_stopped())
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift._process(4.0)
	assert(shift.phase == ShiftController.Phase.INSPECTION)
	scene._restart()
	scene._toggle_pause()
	var before := tutorial.ring_timer.time_left
	await create_timer(0.2).timeout
	assert(is_equal_approx(before, tutorial.ring_timer.time_left))
	scene._toggle_pause()
	if DisplayServer.get_name() != "headless":
		ui.open_item("Телефон")
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/previews/phone_tutorial.png")
	print("PASS: phone instruction, resume, contextual first delivery, hidden result, skip, restart, pause")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func assert_phone_panel_fit(ui: OperatorUI) -> void:
	var settings := root.get_node_or_null("UiSettings")
	if settings == null:
		assert_phone_close_gap(ui)
		return
	var previous_language := str(settings.get("language"))
	var previous_font := str(settings.get("font"))
	for locale: String in ["ru", "en"]:
		for font_mode: String in ["default", "pixel"]:
			settings.call("set_language", locale)
			settings.call("set_font", font_mode)
			for _frame in range(5):
				await process_frame
			assert_phone_close_gap(ui)
	settings.call("set_language", previous_language)
	settings.call("set_font", previous_font)
	for _frame in range(5):
		await process_frame

func assert_phone_close_gap(ui: OperatorUI) -> void:
	var close_button: Button
	for node: Node in ui.content.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == tr("Закрыть"):
			close_button = button
			break
	assert(close_button != null, "Phone tutorial must have a close button")
	var lower_gap := ui.modal.get_global_rect().end.y - close_button.get_global_rect().end.y
	var expected_padding := ui._px(24.0)
	assert(lower_gap >= expected_padding - 1.0 and lower_gap <= ui._px(32.0),
		"Phone tutorial lower padding should stay near 24 dp, got %.1f px" % lower_gap)
	assert(not ui.modal_scroll.get_v_scroll_bar().visible,
		"Phone tutorial must fit without a vertical scrollbar")

func press_button(ui: OperatorUI, caption: String, touch: bool) -> void:
	for button: Button in ui.content.find_children("*", "Button", true, false):
		if button.text != caption:
			continue
		var position := button.get_global_rect().get_center()
		if touch:
			var event := InputEventScreenTouch.new()
			event.position = position
			event.pressed = true
			root.push_input(event)
			event = event.duplicate() as InputEventScreenTouch
			event.pressed = false
			root.push_input(event)
		else:
			var event := InputEventMouseButton.new()
			event.position = position
			event.global_position = position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			root.push_input(event)
			event = event.duplicate() as InputEventMouseButton
			event.pressed = false
			root.push_input(event)
		return
	assert(false, "Missing dialogue button")
