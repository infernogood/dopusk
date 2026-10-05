extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await physics_frame
	await physics_frame
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	var shift := panel.shift
	var lift := shift.elevator
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var interaction: InteractionController = scene.get_node("InteractionController")
	lift.doors.animation_seconds = 0.0
	lift.set_process(false)
	# Selecting a button from the desk first focuses the panel, without issuing a command.
	scene._select_item("panel:call")
	assert(ui.current_item == "Пульт" and shift.phase == ShiftController.Phase.REQUEST)
	await create_timer(0.65).timeout
	for action: String in panel.ACTIONS:
		var area: Area3D = panel.get_node("Action" + action.capitalize())
		var screen := interaction.camera.unproject_position(area.global_position)
		assert(interaction._pick(screen) == "panel:" + action)
	# The phone no longer contains elevator commands.
	ui.open_item("Телефон")
	for node: Node in ui.content.find_children("*", "Button", true, false):
		assert(node.text not in ["Вызвать лифт", "Допустить", "Отклонить", "Следующая заявка"])
	for i in 8:
		ui.open_item("Пульт")
		await create_timer(0.65).timeout
		assert(not panel.activate("allow"))
		assert(not panel.activate("next"))
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		press_3d(panel, interaction, "call", i % 2 == 0)
		assert(shift.phase == ShiftController.Phase.WAITING_FOR_CARGO)
		assert(not panel.activate("call"))
		lift._process(4.0)
		var allow := RuleEvaluator.evaluate(shift.current_request(), shift.rules).is_empty()
		press_3d(panel, interaction, "allow" if allow else "reject", i % 2 != 0)
		assert(shift.phase == ShiftController.Phase.RESOLVED)
		assert(not panel.activate("allow") and not panel.activate("reject"))
		assert(not panel.activate("next"))
		lift._process(4.0)
		press_3d(panel, interaction, "next", i % 2 == 0)
	assert(shift.phase == ShiftController.Phase.FINISHED and shift.score == 8)
	scene._restart()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	assert(panel.can_activate("call"))
	for button: MeshInstance3D in panel.buttons.values():
		assert(is_equal_approx(button.position.y, 0.024))
	scene._toggle_pause()
	assert(not panel.activate("call"))
	assert(shift.phase == ShiftController.Phase.REQUEST)
	scene._toggle_pause()
	print("PASS: 4 ray targets, focus before action, 8 cycles via mouse/touch, disabled actions, phone separation, finish, restart, pause")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func press_3d(panel: ElevatorPanelController, interaction: InteractionController, action: String, touch: bool) -> void:
	var area: Area3D = panel.get_node("Action" + action.capitalize())
	var screen := interaction.camera.unproject_position(area.global_position)
	assert(interaction._pick(screen) == "panel:" + action)
	if touch:
		var event := InputEventScreenTouch.new()
		event.position = screen
		event.pressed = false
		interaction._unhandled_input(event)
	else:
		var event := InputEventMouseButton.new()
		event.position = screen
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		interaction._unhandled_input(event)
