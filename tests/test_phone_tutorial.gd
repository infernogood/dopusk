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
