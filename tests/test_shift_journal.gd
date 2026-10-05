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
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var lift := shift.elevator
	lift.set_process(false)
	lift.doors.animation_seconds = 0.0
	ui.open_item("Журнал")
	assert(ui.current_item != "Журнал" and not ui.overlay.visible)
	for i in 8:
		shift.decide(true)
		assert(shift.journal.size() == i)
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		lift._process(4.0)
		var request := shift.current_request()
		var violations := RuleEvaluator.evaluate(request, shift.rules)
		var allow := violations.is_empty()
		if i in [0, 2]:
			allow = not allow # Both wrong decisions.
		ui.open_item("Пульт")
		shift.decide(allow)
		shift.decide(not allow)
		assert(not shift.feedback.contains("Ошибочный") and not shift.feedback.contains("Верный"))
		var visible_text := ""
		for label: Label in ui.content.find_children("*", "Label", true, false):
			visible_text += label.text
		assert(not visible_text.contains("Ошибочный") and not visible_text.contains("Верный") and not visible_text.contains("следовало"))
		assert(shift.journal.size() == i + 1)
		var record: DeliveryRecord = shift.journal[i]
		assert(record.request != request and record.request.request_id == request.request_id)
		assert(record.allowed == allow and record.correct == (allow == violations.is_empty()))
		assert(record.reasons == violations and not record.completed)
		assert(record.route().contains("получателю" if allow else "отправителю"))
		if i == 0:
			assert(record.outcome() == "Ошибочный отказ")
			assert(record.explanation().contains("следовало допустить"))
		if i == 2:
			assert(record.outcome() == "Ошибочный допуск")
			assert(record.explanation().contains(request.expected_type) and record.explanation().contains(request.actual_type))
		lift._process(4.0)
		assert(record.completed)
		assert(shift.feedback.contains(record.route()))
		shift.next_request()
	assert(shift.phase == ShiftController.Phase.FINISHED)
	assert(shift.journal.size() == 8 and shift.score == 6)
	assert(shift.error_count(true) == 1 and shift.error_count(false) == 1)
	assert(shift.assessment() == "Есть нарушения допуска")
	# The summary contains detailed cards for all requests, including both errors.
	var labels := ui.content.find_children("*", "Label", true, false)
	var combined := ""
	for label: Label in labels:
		combined += label.text + "\n"
	assert(combined.contains("Ошибочный допуск") and combined.contains("Ошибочный отказ"))
	assert(combined.contains("№ 008") and combined.contains("Прибыло:"))
	var final_record := shift.journal.back() as DeliveryRecord
	scene._restart()
	assert(shift.journal.is_empty() and shift.decisions.is_empty() and shift.feedback.is_empty())
	assert(lift.state == ElevatorController.State.IDLE and lift.remaining == 0.0 and lift.doors.are_closed())
	assert(scene.get_node("DeskCamera").focused_item == "" and ui.clock_label.text == "23:00")
	assert(not scene.get_node("CRTDisplay").cargo.visible)
	assert(final_record.request.request_id == "008" and final_record.completed)
	await create_timer(0.1).timeout
	assert(shift.journal.is_empty() and shift.phase == ShiftController.Phase.REQUEST)
	# Verify snapshot isolation without changing authored content.
	var source := CargoRequest.new()
	var snapshot := DeliveryRecord.new(source, true, PackedStringArray())
	source.actual_count = 99
	assert(snapshot.request.actual_count == 2)
	print("PASS: 8 journal entries, both errors, reason details, route completion, summary cards, snapshot isolation, full reset")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
