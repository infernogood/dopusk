extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var shift: ShiftController = scene.get_node("ShiftController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var tutorial: PhoneTutorial = scene.get_node("PhoneTutorial")
	var fax: FaxPrinter = scene.get_node("Fax")
	var paper: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var anomalies: ElevatorAnomalies = scene.get_node("ElevatorAnomalies")
	var office: OfficeAnomalies = scene.get_node("OfficeAnomalies")
	var lift := shift.elevator
	lift.set_process(false)
	lift.doors.animation_seconds = 0.0
	assert(shift.shift_number == 1 and ui.status.text == "СМЕНА 1/2")
	assert(not shift.start_shift(99) and shift.shift_number == 1)
	# Complete the original shift, including its closing phone call.
	for i in 8:
		ui.close()
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		lift._process(4.0)
		shift.decide(RuleEvaluator.evaluate(shift.current_request(), shift.rules).is_empty())
		lift._process(4.0)
		shift.next_request()
	assert(shift.score == 8 and shift.closing_call_pending)
	ui.open_item("Телефон")
	tutorial.finish_call()
	assert(ui.overlay.visible and not shift.closing_call_pending)
	press(ui, "Перейти к смене 2")
	assert(shift.shift_number == 2 and ui.status.text == "СМЕНА 2/2")
	assert(shift.journal.is_empty())
	assert(fax.state == FaxPrinter.State.WAITING and tutorial.ringing())
	assert(not paper.has_document and paper.stacked_sheets.is_empty())
	var intro := " ".join(tutorial.intro_lines())
	assert(not intro.contains("охран") and not intro.contains("дверью"))
	ui.open_item("Телефон")
	for i in tutorial.intro_lines().size():
		tutorial.advance()
	assert(tutorial.intro_complete and not tutorial.active() and fax.state == FaxPrinter.State.PRINTING)
	assert(paper.service_heading.text.ends_with("02"))
	assert(paper.rules_text.text.contains("Людей") and paper.rules_text.text.contains("Этаж"))
	# Every second-shift decision uses the same rules that the player receives.
	for i in 8:
		ui.close()
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		assert(not anomalies.person.visible)
		lift._process(4.0)
		var request := shift.current_request()
		var reasons := RuleEvaluator.evaluate(request, shift.rules)
		assert(reasons.is_empty() == (i in [0, 2, 4, 6]))
		assert(crt.cabin.get_node("CabinPanel").indicator.text == str(request.cabin_floor()))
		assert(crt.cabin.get_node("FloorLanding").selected_floor == request.cabin_floor())
		assert(crt.status_label.text.begins_with("ЭТАЖ %d" % request.cabin_floor()))
		assert(paper.body.text.contains("Этаж: %d" % request.floor_number))
		assert(not anomalies.person.visible)
		ui.close()
		anomalies._process(0.01)
		office._process(0.01)
		assert(not anomalies.flicker_started, request.request_id)
		if not "205" in office.seen_requests:
			assert(office.stage.is_empty())
		ui.open_item("Монитор")
		anomalies._process(0.15)
		office._process(0.01)
		if request.person_present:
			assert(anomalies.inspection_count == 1 and not anomalies.person.visible)
			ui.open_item("Заявка")
			ui.open_item("Монитор")
			assert(anomalies.person.visible and shift.passenger_present)
			var cabin_inverse := crt.cabin.global_transform.affine_inverse()
			var person_bounds := (cabin_inverse * anomalies.person.global_transform) * crt._model_bounds(anomalies.person)
			var panel: Node3D = crt.cabin.get_node("CabinPanel")
			var panel_bounds := (cabin_inverse * panel.global_transform) * crt._model_bounds(panel)
			assert(not person_bounds.intersects(panel_bounds), "Passenger must not intersect the panel")
			for place: Node3D in crt.cargo.get_children():
				var box_bounds := (cabin_inverse * place.global_transform) * crt._model_bounds(place)
				assert(not person_bounds.intersects(box_bounds), "Passenger must not intersect cargo")
		if request.flickering_light:
			assert(anomalies.flicker_remaining > 0 and anomalies.light.light_energy != anomalies.normal_energy)
			scene._toggle_pause()
			var before := anomalies.flicker_remaining
			await create_timer(0.1).timeout
			assert(anomalies.flicker_remaining == before)
			scene._toggle_pause()
			anomalies._process(anomalies.flicker_seconds)
			assert(anomalies.light.light_energy == anomalies.normal_energy)
			anomalies._process(0.15)
			assert(anomalies.flicker_remaining == 0.0) # No repeated flickering for the same request.
		if request.office_event == CargoRequest.OfficeEvent.DOOR_VISITOR:
			assert(office.stage == "ожидание" and office.handle_pivots.size() == 2)
			assert(office.footsteps.size() == 22)
			scene._toggle_pause()
			await create_timer(0.1).timeout
			assert(office.stage == "ожидание")
			scene._toggle_pause()
		if request.office_event == CargoRequest.OfficeEvent.STRANGE_FAX:
			assert(fax.strange_printing and fax.state == FaxPrinter.State.COLLECTED)
			var document_material := paper.surface.material_override
			assert(shift.document_ready and paper.surface.get_meta("request_id") == "207")
			assert(not fax.print_strange_letter())
			scene._toggle_pause()
			var before := fax.strange_elapsed
			await create_timer(0.1).timeout
			assert(fax.strange_elapsed == before)
			scene._toggle_pause()
			fax._process(fax.print_seconds)
			assert(fax.strange_ready and fax.strange_page.visible)
			assert(paper.surface.material_override == document_material and shift.current_request() == request)
		shift.decide(reasons.is_empty())
		lift._process(4.0)
		assert(not anomalies.person.visible)
		shift.next_request()
		assert(not fax.strange_ready and not fax.strange_printing)
	assert(shift.phase == ShiftController.Phase.FINISHED and shift.score == 8)
	assert(shift.journal[1].explanation().contains("Этаж"))
	assert(shift.journal[3].explanation().contains("человек"))
	assert(office.stage.is_empty() and not office.door_player.playing)
	# Pause-menu switching also cancels a visitor, held handset and pending movement.
	scene._restart()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	office.start_visitor()
	office._rattle(1)
	ui.open_item("Телефон")
	scene._toggle_pause()
	press(ui, "Вернуться к смене 1")
	assert(not paused and not ui.paused and shift.shift_number == 1)
	assert(tutorial.ringing() and not tutorial.answered and fax.state == FaxPrinter.State.WAITING)
	assert(lift.state == ElevatorController.State.IDLE and lift.remaining == 0.0 and lift.doors.are_closed())
	assert(office.sequence == null and office.handle_motion == null and office.stage.is_empty())
	assert(not office.door_player.playing and not office.step_player.playing)
	for pivot: Node3D in office.handle_pivots:
		assert(pivot.rotation.z == 0.0)
	scene._toggle_pause()
	press(ui, "Перейти к смене 2")
	assert(shift.shift_number == 2 and ui.status.text == "СМЕНА 2/2" and not paused)
	await create_timer(0.2).timeout
	assert(office.stage.is_empty() and not anomalies.person.visible)
	print("PASS: both shifts, final/pause transitions, new instruction and rules, 8/8 second-shift decisions, actual floors, passengers, flicker, visitor, strange fax, pause and full reset")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func press(ui: OperatorUI, caption: String) -> void:
	for button: Button in ui.content.find_children("*", "Button", true, false):
		if button.text == caption:
			button.pressed.emit()
			return
	assert(false, "Missing button: " + caption)
