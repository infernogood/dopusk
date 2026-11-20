extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await start_from_menu(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var display: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	# Отпечатанный лист обязан совпасть с живым бланком: иначе снимок берётся
	# из предыдущего кадра и на бумаге остаётся прошлый язык/заявка.
	assert(display.printed_heading == display.heading.text,
		"printed sheet must match the live blank: %s vs %s" % [display.printed_heading, display.heading.text])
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


## GUI-запуск начинается в главном меню: игрок сначала жмёт «Начать игру».
## Без этого камера стоит в позе меню, `InteractionController` заблокирован и
## `unproject_position`/`push_input` по 3D-кнопкам пульта не попадают в цель.
func start_from_menu(scene: Node) -> void:
	var mode: MenuMode = scene.get_node_or_null("MenuMode") as MenuMode
	if mode == null or not mode.blocks_interaction():
		return
	mode.start_game(false)
	var frames := 0
	while (mode.mode != MenuMode.Mode.PLAY or scene.get_node("DeskCamera").is_transitioning()) and frames < 600:
		await process_frame
		frames += 1
