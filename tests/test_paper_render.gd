extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var display: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	await create_timer(0.3).timeout
	for attempt in 2:
		ui.open_item("Заявка")
		assert(display.reading_requested and not display.reading_layer.visible)
		assert(display.reading_surface.global_transform.is_equal_approx(display.surface.global_transform))
		assert(display.reading_camera.global_transform.is_equal_approx(display.camera.global_transform))
		for frame in 3:
			await RenderingServer.frame_post_draw
			assert(display.reading_layer.visible)
		await create_timer(0.7).timeout
		ui.close()
		assert(not display.reading_layer.visible)
		await create_timer(0.7).timeout
	# Closing before rendering must cancel presentation of the old texture.
	ui.open_item("Заявка")
	ui.close()
	await RenderingServer.frame_post_draw
	assert(not display.reading_layer.visible)
	print("PASS: first open, reopen, transforms before rendering, cancelled presentation")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
