extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await process_frame
	var shift: ShiftController = scene.get_node("ShiftController")
	var lift := shift.elevator
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	lift.doors.animation_seconds = 0.0
	lift.set_process(false)
	ui.open_item("Пульт")
	var inputs: Array[bool] = [true, false, false, true]
	var expected_scores: Array[int] = [1, 1, 2, 2]
	for i in inputs.size():
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		panel.activate("call")
		shift.decide(inputs[i])
		assert(lift.destination == ElevatorController.Destination.NONE)
		lift._process(4.0)
		panel.activate("allow" if inputs[i] else "reject")
		var target := ElevatorController.Destination.RECEIVER if inputs[i] else ElevatorController.Destination.SENDER
		assert(lift.destination == target)
		assert(shift.score == expected_scores[i])
		assert(crt.status_label.text.contains("ПОЛУЧАТЕЛЮ" if inputs[i] else "ОТПРАВИТЕЛЮ"))
		if i == 1:
			assert(shift.journal.back().outcome().contains("Ошибочный отказ"))
		if i == 3:
			assert(shift.journal.back().outcome().contains("Ошибочный допуск"))
		shift.decide(not inputs[i])
		assert(lift.destination == target and shift.decisions.size() == i + 1)
		assert(not panel.can_activate("next"))
		shift.next_request()
		assert(shift.index == i)
		lift._process(4.0)
		assert(crt.status_label.text.contains("ДОСТАВЛЕН" if inputs[i] else "ВОЗВРАЩЁН"))
		panel.activate("next")
		assert(crt.status_label.text.contains("ОЖИДАНИЕ"))
		ui.open_item("Пульт")
	scene._restart()
	assert(lift.destination == ElevatorController.Destination.NONE)
	assert(lift.delivery_status().is_empty())
	print("PASS: panel delivery cycles, both routes, both wrong decisions, duplicate input, completion gate, next request, restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
