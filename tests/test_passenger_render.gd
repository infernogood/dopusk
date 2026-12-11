extends SceneTree

# Run with a display and the project's Mobile renderer, not --headless.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await start_from_menu(scene)
	await process_frame
	scene._start_shift(2)
	var shift: ShiftController = scene.get_node("ShiftController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var anomaly: ElevatorAnomalies = scene.get_node("ElevatorAnomalies")
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	shift.index = 3
	shift.changed.emit()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	ui.close()
	shift.elevator.travel_seconds = 0.1
	shift.elevator.doors.animation_seconds = 0.1
	shift.call_elevator()
	ui.open_item("Монитор")
	await create_timer(0.6).timeout
	assert(shift.phase == ShiftController.Phase.INSPECTION)
	assert(anomaly.inspection_count == 1 and not anomaly.person.visible)
	var first := await capture(crt)
	ui.close()
	ui.open_item("Монитор")
	await create_timer(0.2).timeout
	assert(anomaly.inspection_count == 2 and anomaly.person.visible)
	var revealed := await capture(crt)
	assert(changed_pixels(first, revealed) > 1500, "Visible flag alone is insufficient: passenger must change the camera image")
	await create_timer(4.2).timeout
	var raised := await capture(crt)
	assert(changed_pixels(revealed, raised) > 100, "Rig motion must be visible in the camera image")
	first.save_png("res://docs/previews/shift2_rig_first.png")
	revealed.save_png("res://docs/previews/shift2_rig_revealed.png")
	raised.save_png("res://docs/previews/shift2_rig_head_raised.png")
	print("PASS: live arrival and door opening, real frame updates, first/second monitor visits, rendered passenger and head motion on Mobile Vulkan")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func capture(crt: CRTDisplay) -> Image:
	crt.feed_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return crt.feed_viewport.get_texture().get_image()

func changed_pixels(before: Image, after: Image) -> int:
	var count := 0
	for y in before.get_height():
		for x in before.get_width():
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.08:
				count += 1
	return count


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
