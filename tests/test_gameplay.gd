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
	shift.elevator.doors.animation_seconds = 0.0
	var lift := shift.elevator
	lift.set_process(false)
	var request := CargoRequest.new()
	for mass: float in [30.0, 40.0]:
		request.actual_mass = mass
		assert(RuleEvaluator.evaluate(request, shift.rules).is_empty())
	request.actual_type = "Другое"
	request.actual_count = 9
	request.actual_mass = 99.0
	assert(RuleEvaluator.evaluate(request, shift.rules).size() == 3)
	for i in 8:
		assert(shift.index == i)
		shift.decide(true)
		assert(shift.decisions.size() == i)
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		assert(lift.state == ElevatorController.State.MOVING)
		lift._process(4.0)
		assert(shift.phase == ShiftController.Phase.INSPECTION)
		shift.decide(RuleEvaluator.evaluate(shift.current_request(), shift.rules).is_empty())
		shift.decide(false)
		assert(shift.decisions.size() == i + 1)
		shift.next_request()
		assert(shift.index == i)
		lift._process(4.0)
		shift.next_request()
	assert(shift.phase == ShiftController.Phase.FINISHED)
	assert(shift.score == 8)
	shift.restart()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift._process(4.0)
	shift.decide(false)
	assert(shift.score == 0) # Erroneous rejection.
	lift._process(4.0)
	shift.next_request()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift._process(4.0)
	shift.decide(true)
	lift._process(4.0)
	shift.next_request()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift._process(4.0)
	shift.decide(true) # Erroneous admission.
	assert(shift.score == 1)
	shift.restart()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift.set_process(true)
	root.get_node("Main")._toggle_pause()
	var before := lift.remaining
	await create_timer(0.1, true).timeout
	assert(lift.remaining == before)
	scene._restart()
	assert(not paused and lift.state == ElevatorController.State.IDLE)
	assert(shift.score == 0 and shift.decisions.is_empty())
	await create_timer(0.1).timeout
	assert(shift.phase == ShiftController.Phase.REQUEST)
	print("PASS: 8 requests, rules, boundaries, invalid/duplicate input, both errors, pause, restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
