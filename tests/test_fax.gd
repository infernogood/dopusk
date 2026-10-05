extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var fax: FaxPrinter = scene.get_node("Fax")
	var shift: ShiftController = scene.get_node("ShiftController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var tutorial: PhoneTutorial = scene.get_node("PhoneTutorial")
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	var display: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	var lift := shift.elevator
	lift.set_process(false)
	lift.doors.animation_seconds = 0.0
	fax.set_process(false)
	fax.transfer_seconds = 0.03
	var model_bounds := bounds_of(fax.get_node("Model"))
	assert(not model_bounds.intersects(bounds_of(scene.get_node("Phone"))))
	assert(model_bounds.position.y >= 0.8911 and model_bounds.end.x < 3.3595)
	assert(fax.state == FaxPrinter.State.WAITING and not shift.document_ready)
	assert(not display.available and not display.surface.visible)
	assert(not fax.paper_meshes.is_empty())
	shift.call_elevator()
	assert(shift.phase == ShiftController.Phase.REQUEST and not panel.can_activate("call"))
	assert(not fax.collect())
	scene._toggle_pause()
	var ring_position := tutorial.ring.get_playback_position()
	await create_timer(0.1).timeout
	assert(absf(tutorial.ring.get_playback_position() - ring_position) < 0.02)
	scene._toggle_pause()
	ui.open_item("Заявка")
	assert(ui.current_item.is_empty() and not display.reading_requested)
	ui.open_item("Телефон")
	for i in 4:
		tutorial.advance()
	assert(fax.state == FaxPrinter.State.PRINTING)
	assert(fax.printer_sound.playing)
	fax._process(0.8)
	fax.set_process(true)
	var progress: float = fax.print_material.get_shader_parameter("printed_fraction")
	assert(progress > 0.0 and progress < 1.0)
	scene._toggle_pause()
	await create_timer(0.1).timeout
	assert(is_equal_approx(progress, fax.print_material.get_shader_parameter("printed_fraction")))
	scene._toggle_pause()
	fax.set_process(false)
	if DisplayServer.get_name() != "headless":
		ui.close()
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/previews/fax_room.png")
	var previous_print: Texture2D
	for i in 8:
		if i > 0:
			assert(display.has_document and display.surface.visible and not display.available)
			assert(display.surface.get_meta("request_id") == "%03d" % i)
			assert((display.surface.material_override as StandardMaterial3D).albedo_texture == previous_print)
			assert(display.stacked_sheets.size() == mini(i - 1, display.max_stack_sheets - 1))
			assert((display.surface.material_override as StandardMaterial3D).albedo_texture is ImageTexture)
		assert(shift.index == i and not shift.document_ready)
		assert(display.heading.text.contains(shift.current_request().request_id))
		fax._process(fax.print_seconds)
		if DisplayServer.get_name() != "headless":
			# Printing is fast-forwarded in this test; let its new text render before pickup.
			await RenderingServer.frame_post_draw
		assert(fax.state == FaxPrinter.State.READY)
		assert(not fax.printer_sound.playing)
		ui.open_item("Факс")
		if DisplayServer.get_name() != "headless" and i == 0:
			await create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://docs/previews/fax_ready.png")
		if DisplayServer.get_name() != "headless" and i in [0, 1]:
			await create_timer(0.7).timeout
			await physics_frame
			var camera: Camera3D = scene.get_node("Camera3D")
			var point := camera.unproject_position(fax.page.global_position)
			assert(scene.get_node("InteractionController")._pick(point) == "Факс")
			if i == 0:
				var event := InputEventMouseButton.new()
				event.position = point
				event.global_position = point
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = true
				root.push_input(event)
				event = event.duplicate() as InputEventMouseButton
				event.pressed = false
				root.push_input(event)
			else:
				var event := InputEventScreenTouch.new()
				event.position = point
				event.pressed = true
				root.push_input(event)
				event = event.duplicate() as InputEventScreenTouch
				event.pressed = false
				root.push_input(event)
			assert(fax.state == FaxPrinter.State.TRANSFERRING)
		else:
			assert(fax.collect())
		assert(not fax.collect())
		assert(not shift.document_ready)
		if i == 0:
			scene._toggle_pause()
			var frozen := fax.page.global_transform
			await create_timer(0.1).timeout
			assert(fax.page.global_transform.is_equal_approx(frozen) and not shift.document_ready)
			scene._toggle_pause()
		await create_timer(0.1).timeout
		assert(fax.state == FaxPrinter.State.COLLECTED and shift.document_ready)
		assert(display.available and display.surface.visible and ui.current_item == "Заявка")
		assert(display.stacked_sheets.size() + 1 == mini(i + 1, display.max_stack_sheets))
		assert(display.surface.get_meta("request_id") == shift.current_request().request_id)
		var current_print := (display.surface.material_override as StandardMaterial3D).albedo_texture
		if DisplayServer.get_name() != "headless" and previous_print != null:
			assert(hash(current_print.get_image().get_data()) != hash(previous_print.get_image().get_data()))
		previous_print = current_print
		if i >= display.max_stack_sheets:
			assert(display.stacked_sheets[0].get_meta("request_id") == "%03d" % (i + 2 - display.max_stack_sheets))
		if DisplayServer.get_name() != "headless" and i == 5:
			ui.close()
			await create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://docs/previews/paper_stack.png")
		assert(panel.can_activate("call"))
		shift.call_elevator()
		lift._process(4.0)
		assert(shift.phase == ShiftController.Phase.INSPECTION)
		shift.decide(i % 2 == 0)
		lift._process(4.0)
		assert(panel.can_activate("next") and panel.panel_status.text == "МОЖНО ПРОДОЛЖИТЬ")
		ui.open_item("Пульт")
		panel.activate("next")
		assert(ui.current_item.is_empty())
		if i < 7:
			assert(fax.state == FaxPrinter.State.PRINTING and not panel.can_activate("call"))
	assert(shift.phase == ShiftController.Phase.FINISHED and shift.closing_call_pending)
	assert(tutorial.ringing() and not ui.overlay.visible and ui.tutorial_hint.text.contains("ВХОДЯЩИЙ"))
	var labels := ui.content.find_children("*", "Label", true, false)
	for label: Label in labels:
		assert(not label.text.contains("Оценка:"))
	ui.open_item("Телефон")
	assert(tutorial.closing_answered and not tutorial.ringing())
	assert(ui.overlay.visible and tutorial.phone_text().contains("На сегодня всё"))
	if DisplayServer.get_name() != "headless":
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/previews/shift_closing_call.png")
	tutorial.finish_call()
	assert(not shift.closing_call_pending and ui.overlay.visible)
	var combined := ""
	for label: Label in ui.content.find_children("*", "Label", true, false):
		combined += label.text
	assert(combined.contains("Оценка:") and combined.contains("№ 008"))
	scene._restart()
	assert(fax.state == FaxPrinter.State.WAITING and tutorial.ringing() and not shift.closing_call_pending)
	assert(display.stacked_sheets.is_empty() and not display.has_document and not display.surface.visible)
	tutorial.skip()
	assert(fax.state == FaxPrinter.State.PRINTING)
	fax._process(fax.print_seconds)
	fax.collect()
	scene._restart() # Cancel a transfer; its stale callback must not deliver the old sheet.
	await create_timer(0.1).timeout
	assert(fax.state == FaxPrinter.State.WAITING and not shift.document_ready and not display.available)
	tutorial.skip()
	fax._process(0.5)
	scene._restart() # Cancel printing too.
	assert(fax.state == FaxPrinter.State.WAITING and not fax.page.visible)
	print("PASS: instruction gate, print, hidden desk paper, collect, duplicate commands, 8 fax deliveries, preserved prints, bounded stack, final phone call, pause, restart during print/transfer")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func bounds_of(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result
