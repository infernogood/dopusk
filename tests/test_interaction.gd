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
	var ui: OperatorUI = scene.get_node("OperatorUI")
	ui.shift.elevator.doors.animation_seconds = 0.0
	var interaction: InteractionController = scene.get_node("InteractionController")
	ui.close()
	await process_frame
	for pair: Array in [["Monitor", "Монитор"], ["Phone", "Телефон"], ["RequestPaper", "Заявка"]]:
		var area: Area3D = scene.get_node(pair[0] + "/InteractionArea")
		var screen := interaction.camera.unproject_position(area.global_position)
		assert(interaction._pick(screen) == pair[1], pair[0])
		var event := InputEventScreenTouch.new()
		event.position = screen
		event.pressed = false
		interaction._unhandled_input(event)
		assert(ui.current_item == pair[1])
		ui.close()
		await create_timer(0.65).timeout
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	ui.open_item("Пульт")
	assert(not ui.overlay.visible and ui.content.get_child_count() == 0)
	panel.activate("call")
	assert(ui.shift.phase == ShiftController.Phase.WAITING_FOR_CARGO)
	ui.shift.elevator._process(4.0)
	ui.open_item("Монитор")
	assert(ui.current_item == "Монитор" and not ui.overlay.visible)
	ui.open_item("Пульт")
	panel.activate("allow")
	assert(ui.shift.score == 1)
	ui.shift.elevator._process(4.0)
	panel.activate("next")
	assert(ui.shift.index == 1 and ui.current_item.is_empty())
	ui.open_item("Факс")
	assert(not ui.overlay.visible and ui.content.get_child_count() == 0)
	ui.close()
	scene._show_hover("Монитор")
	assert(ui.hint.text.contains("Монитор"))
	scene._show_hover("")
	assert(ui.hint.text.is_empty())
	scene._toggle_pause()
	assert(ui.overlay.visible)
	scene._toggle_pause()
	assert(not ui.overlay.visible)
	print("PASS: prop/touch selection, no duplicate controls, panel cycle, hover clearing, pause")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
