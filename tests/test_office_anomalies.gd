extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._start_shift(2)
	var office: OfficeAnomalies = scene.get_node("OfficeAnomalies")
	var fax: FaxPrinter = scene.get_node("Fax")
	var shift: ShiftController = scene.get_node("ShiftController")
	var paper: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	assert(office.step_player.get_parent() == scene.get_node("OfficeDoor2"))
	assert(office.door_player.max_distance > office.door_player.global_position.distance_to(scene.get_node("Camera3D").global_position))
	office.visitor_delay = 0.01
	office.step_interval = 0.2
	office.start_visitor()
	var heard: Array[AudioStream] = []
	var steps: Array[AudioStream] = []
	var paused_handle := false
	var deadline := Time.get_ticks_msec() + 15000
	while not office.stage.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
		if office.step_player.playing and not office.step_player.stream in steps:
			steps.append(office.step_player.stream)
		if office.door_player.playing and not office.door_player.stream in heard:
			heard.append(office.door_player.stream)
		if office.stage == "ручка" and not paused_handle and office.handle_pivots[0].rotation.z > 0.05:
			assert(office.handle_pivots[1].rotation.z > 0.05)
			paused_handle = true
			scene._toggle_pause()
			var angle := office.handle_pivots[0].rotation.z
			var playback := office.door_player.get_playback_position()
			await create_timer(0.15).timeout
			assert(is_equal_approx(angle, office.handle_pivots[0].rotation.z))
			assert(absf(playback - office.door_player.get_playback_position()) < 0.04)
			scene._toggle_pause()
	assert(office.stage.is_empty() and paused_handle)
	assert(steps.size() == 8 and heard.size() == 4, "Steps: %d, door clips: %d" % [steps.size(), heard.size()])
	assert(office.knock_sound in heard and office.handle_sound in heard)
	for stream: AudioStream in office.rattle_sounds:
		assert(stream in heard)
	for pivot: Node3D in office.handle_pivots:
		assert(is_zero_approx(pivot.rotation.z))
	# A strange fax must never replace the active cargo document, including cancellation.
	shift.index = 6
	shift.changed.emit()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await process_frame
	assert(paper.document_column.get_combined_minimum_size().y <= 1056, "All second-shift rules must fit on paper")
	shift.elevator.set_process(false)
	shift.elevator.doors.animation_seconds = 0.0
	shift.call_elevator()
	shift.elevator._process(4.0)
	assert(fax.print_strange_letter())
	var current_document: String = paper.surface.get_meta("request_id")
	assert(current_document == "207" and shift.document_ready)
	fax._process(0.3)
	assert(fax.strange_elapsed > 0.0 and fax.strange_page.visible)
	scene._restart()
	assert(not fax.strange_printing and not fax.strange_ready and not fax.strange_page.visible)
	assert(fax.strange_elapsed == 0.0 and not fax.printer_sound.playing)
	assert(not paper.has_document and paper.stacked_sheets.is_empty())
	await create_timer(0.3).timeout
	assert(fax.state == FaxPrinter.State.WAITING and office.stage.is_empty())
	print("PASS: spatial door audio, 8 footsteps, knock and both rattle variants, two handle animations, sound/tween pause, readable rules, cancellation during strange printing")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
