extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var shift: ShiftController = scene.get_node("ShiftController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var anomaly: ElevatorAnomalies = scene.get_node("ElevatorAnomalies")
	await prepare(scene, 3)
	ui.open_item("Монитор") # Open before arrival; only count once doors are fully open.
	anomaly._process(0.1)
	assert(anomaly.inspection_count == 0 and not anomaly.person.visible)
	shift.elevator._process(4.0)
	anomaly._process(0.1)
	assert(anomaly.inspection_count == 1 and not anomaly.person.visible and not shift.passenger_present)
	assert(RuleEvaluator.evaluate(shift.request_for_decision(), shift.rules).is_empty())
	for i in 5:
		ui.refresh()
		ui.open_item("Монитор")
	assert(anomaly.inspection_count == 1)
	scene._toggle_pause()
	await create_timer(0.1).timeout
	scene._toggle_pause()
	assert(anomaly.inspection_count == 1 and not anomaly.person.visible)
	ui.open_item("Заявка")
	ui.open_item("Монитор")
	assert(anomaly.inspection_count == 2 and anomaly.person.visible and shift.passenger_present)
	var camera: Camera3D = scene.get_node("CRTDisplay").cabin.get_node("Camera3D")
	var toward_camera := camera.global_position - anomaly.person.global_position
	toward_camera.y = 0.0
	# The source model faces local +X; the body must face surveillance.
	var facing := anomaly.person.global_basis * Vector3.RIGHT
	assert(facing.normalized().dot(toward_camera.normalized()) > 0.99)
	assert(RuleEvaluator.evaluate(shift.request_for_decision(), shift.rules).size() == 1)
	shift.decide(false)
	assert(shift.score == 1 and shift.journal[0].request.person_present)
	shift.elevator._process(4.0)
	assert(not anomaly.person.visible)
	shift.next_request()
	assert(anomaly.inspection_count == 0 and not shift.passenger_present)
	# A valid delivery before the figure appears must not be punished for a scheduled event.
	await prepare(scene, 3)
	ui.open_item("Монитор")
	shift.elevator._process(4.0)
	anomaly._process(0.1)
	shift.decide(true)
	assert(shift.score == 1 and not shift.journal[0].request.person_present)
	assert(shift.current_request().person_present) # Authored resource remains unchanged.
	# Third inspection is configurable, including after an aborted visit during travel.
	anomaly.reveal_inspection = 3
	await prepare(scene, 7)
	ui.open_item("Монитор")
	ui.close()
	assert(anomaly.inspection_count == 0)
	shift.elevator._process(4.0)
	for visit in 3:
		ui.open_item("Монитор")
		assert(anomaly.inspection_count == visit + 1)
		assert(anomaly.person.visible == (visit == 2))
		ui.close()
	assert(RuleEvaluator.evaluate(shift.request_for_decision(), shift.rules).size() == 2)
	scene._restart()
	assert(anomaly.inspection_count == 0 and not anomaly.person.visible and not shift.passenger_present)
	scene._start_shift(1)
	assert(anomaly.inspection_count == 0 and not shift.passenger_present)
	print("PASS: delayed 2nd/3rd passenger reveal, arrival gate, no fake visits from refresh/pause, camera-facing pose, honest decisions and journal, reset and immutable resources")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func prepare(scene: Node, request_index: int) -> void:
	scene._start_shift(2)
	var shift: ShiftController = scene.get_node("ShiftController")
	shift.elevator.set_process(false)
	shift.elevator.doors.animation_seconds = 0.0
	shift.index = request_index
	shift.changed.emit()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	scene.get_node("OperatorUI").close()
	shift.call_elevator()
