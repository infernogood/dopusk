extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	var lift := panel.shift.elevator
	lift.travel_seconds = 0.1
	lift.doors.animation_seconds = 0.1
	for i in 3:
		ui.open_item("Пульт")
		await create_timer(0.7).timeout
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		click(scene, "call")
		await create_timer(0.35).timeout
		assert(panel.shift.phase == ShiftController.Phase.INSPECTION)
		click(scene, "allow" if i < 2 else "reject")
		await create_timer(0.35).timeout
		assert(panel.shift.phase == ShiftController.Phase.RESOLVED)
		assert(lift.state == ElevatorController.State.IDLE)
		click(scene, "next")
		await process_frame
		assert(panel.shift.index == i + 1)
		assert(ui.current_item.is_empty())
	print("PASS: actual viewport input on 3D buttons with GUI hit testing, both delivery routes")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
func click(scene: Node, action: String) -> void:
	var area: Area3D = scene.get_node("ElevatorPanel/Action" + action.capitalize())
	var camera: Camera3D = scene.get_node("Camera3D")
	var position := camera.unproject_position(area.global_position)
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	root.push_input(event)
