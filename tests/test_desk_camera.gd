extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await process_frame
	var camera: DeskCamera = scene.get_node("DeskCamera")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var display: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	var shift: ShiftController = scene.get_node("ShiftController")
	shift.elevator.doors.animation_seconds = 0.0
	camera.rotate_view(Vector2(100000, -100000))
	assert(camera.look_offset == Vector2(-camera.yaw_limit, camera.pitch_limit))
	var viewing_basis := camera.camera.global_basis
	ui.open_item("Заявка")
	assert(not ui.overlay.visible)
	assert(display.reading_requested)
	assert(not display.reading_layer.visible)
	assert(display.reading_layer.layer > scene.get_node("PSXPostProcess").layer)
	assert(ui.layer > display.reading_layer.layer)
	await create_timer(0.65).timeout
	assert(camera.paper.global_position.distance_to(camera.camera.global_position) < 0.5)
	assert(camera.paper.global_basis.y.normalized().dot(camera.camera.global_basis.z) > 0.99)
	assert(camera.paper.global_basis.get_scale().is_equal_approx(camera.paper_home.basis.get_scale()))
	assert(display.heading.text == "ЗАЯВКА № 001")
	ui.close()
	assert(not display.reading_layer.visible)
	await create_timer(0.65).timeout
	assert(camera.paper.global_transform.is_equal_approx(camera.paper_home))
	assert(camera.camera.global_basis.is_equal_approx(viewing_basis))
	for item: String in ["Пульт", "Факс"]:
		ui.open_item(item)
		await create_timer(0.65).timeout
		assert(not ui.overlay.visible)
		var center := camera.panel.global_position if item == "Пульт" else camera.fax.to_global(Vector3(0, 0.15, 0.12))
		var screen := camera.camera.unproject_position(center)
		assert(screen.distance_to(root.get_visible_rect().get_center()) < 1.0, "Focus should center " + item)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://docs/previews/focus_panel_centered.png" if item == "Пульт" else "res://docs/previews/focus_fax_centered.png")
	ui.open_item("Монитор")
	await create_timer(0.65).timeout
	assert(camera.camera.global_position.distance_to(camera.home.origin) > 0.1)
	ui.open_item("Заявка")
	await create_timer(0.1).timeout
	scene._toggle_pause()
	var stopped := camera.paper.global_transform
	await create_timer(0.2, true).timeout
	assert(camera.paper.global_transform.is_equal_approx(stopped))
	scene._toggle_pause()
	ui.open_item("Телефон")
	await create_timer(0.65).timeout
	assert(camera.paper.global_transform.is_equal_approx(camera.paper_home))
	ui.open_item("Заявка")
	await create_timer(0.1).timeout
	scene._restart()
	assert(camera.focused_item.is_empty())
	assert(camera.paper.global_transform.is_equal_approx(camera.paper_home))
	assert(camera.camera.global_transform.is_equal_approx(camera.home))
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	shift.elevator._process(4.0)
	shift.decide(true)
	shift.elevator._process(4.0)
	shift.next_request()
	assert(display.heading.text == "ЗАЯВКА № 002")
	assert(display.body.text.contains("Архив"))
	# A swipe must not activate a prop on release.
	var interaction: InteractionController = scene.get_node("InteractionController")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(10, 10)
	interaction._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.position = Vector2(100, 100)
	interaction._input(drag)
	touch.pressed = false
	touch.position = interaction.camera.unproject_position(scene.get_node("Phone/InteractionArea").global_position)
	interaction._unhandled_input(touch)
	assert(ui.current_item.is_empty())
	print("PASS: look limits, focus, paper facing/scale/return, pause, interrupted tween, restart, request text, swipe guard")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
