extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	# --headless создаёт viewport 64x64: unproject_position даёт координаты вне окна
	# и push_input до 3D-кнопок не доходит. Задаём рабочий размер до клика.
	root.size = Vector2i(1280, 800)
	await process_frame
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await start_from_menu(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	var ui: OperatorUI = scene.get_node("OperatorUI")
	# Факс сам открывает прочитанную заявку: полноэкранный слой чтения
	# перехватывает клики, поэтому игрок закрывает его и идёт к пульту.
	# Факс сам открывает прочитанную заявку — игрок возвращается к пульту.
	ui.open_item("Пульт")
	await settle(scene)
	var panel: ElevatorPanelController = scene.get_node("ElevatorPanel")
	var lift := panel.shift.elevator
	lift.travel_seconds = 0.1
	lift.doors.animation_seconds = 0.1
	for i in 3:
		ui.open_item("Пульт")
		await create_timer(0.7).timeout
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		ui.open_item("Пульт")
		await settle(scene)
		click(scene, "call")
		await create_timer(0.35).timeout
		assert(panel.shift.phase == ShiftController.Phase.INSPECTION)
		await settle(scene)
		click(scene, "allow" if i < 2 else "reject")
		await create_timer(0.35).timeout
		assert(panel.shift.phase == ShiftController.Phase.RESOLVED)
		assert(lift.state == ElevatorController.State.IDLE)
		await settle(scene)
		click(scene, "next")
		await process_frame
		assert(panel.shift.index == i + 1)
		assert(ui.current_item.is_empty())
	print("PASS: actual viewport input on 3D buttons with GUI hit testing, both delivery routes")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
func click(scene: Node, action: String) -> void:
	var area: Area3D = scene.get_node("ElevatorPanel/Action" + action.capitalize())
	var camera: Camera3D = scene.get_node("Camera3D")
	var position := camera.unproject_position(area.global_position)
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	root.push_input(event)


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

## Клик по 3D-кнопке возможен только когда камера закончила перелёт:
## во время перехода `InteractionController.enabled` выключен.
func settle(scene: Node) -> void:
	var desk: DeskCamera = scene.get_node("DeskCamera")
	var frames := 0
	while desk.is_transitioning() and frames < 900:
		await process_frame
		frames += 1
	await process_frame
