extends SceneTree
## E2: режимы MENU / PLAY.
##
## В `--headless` меню не создаётся: сцена стартует сразу в PLAY и старые
## тесты не видят новых узлов. `MenuMode.enter()` всё равно обязан блокировать
## 3D-взаимодействие и камеру, а «Начать игру» — возвращать управление.

func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	assert(DisplayServer.get_name() == "headless", "test must run with --headless")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var mode: MenuMode = scene.get_node("MenuMode")
	var camera: DeskCamera = scene.get_node("DeskCamera")
	var interaction: InteractionController = scene.get_node("InteractionController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var save: Node = root.get_node_or_null("SaveService")
	var shift: ShiftController = scene.get_node("ShiftController")
	assert(save != null)

	# 1. Headless: сразу PLAY, интерфейс меню не создаётся.
	assert(mode.mode == MenuMode.Mode.PLAY)
	assert(mode.menu == null)
	assert(not mode.blocks_interaction())
	assert(ui.visible)

	# 2. Меню блокирует управление и камеру.
	mode.enter()
	assert(mode.mode == MenuMode.Mode.MENU)
	assert(mode.blocks_interaction())
	assert(not interaction.enabled)
	assert(camera.input_locked)
	assert(camera.breathing)
	assert(not ui.visible)
	# «Дыхание»: амплитуда и поворот в заданных пределах.
	camera._process(0.1)
	var drift := camera.camera.global_transform.origin - camera.pose_menu.origin
	assert(drift.length() <= camera.breathing_amplitude * 2.0)
	assert(rad_to_deg(camera.pose_menu.basis.z.angle_to(camera.camera.global_transform.basis.z)) <= 0.7)

	# 3. «Начать игру» возвращает управление и запускает смену.
	mode.start_game(false)
	await process_frame
	await process_frame
	assert(mode.mode == MenuMode.Mode.PLAY)
	assert(not mode.blocks_interaction())
	assert(not camera.input_locked)
	assert(not camera.breathing)
	assert(ui.visible)
	assert(interaction.enabled)
	assert(shift.shift_number == 1)

	# 4. «Главное меню» из паузы сохраняет сессию и размораживает дерево.
	save.clear_session()
	ui.paused = true
	paused = true
	scene._return_to_menu()
	assert(not paused, "returning to the menu must clear get_tree().paused")
	assert(mode.mode == MenuMode.Mode.MENU)
	assert(save.has_session(), "session must be written before leaving to the menu")
	assert(FileAccess.file_exists("user://session.json"))
	save.clear_session()

	# 5. Возврат в игру заново не ломает режимы.
	mode.start_game(false)
	await process_frame
	assert(mode.mode == MenuMode.Mode.PLAY)

	# 6. «Продолжить смену»: камера едет твином и не снапится в рабочую позу.
	mode.enter()
	save.save_session(shift)
	var before := camera.camera.global_transform
	assert(before.origin.distance_to(camera.home.origin) > 0.1, "menu pose must differ from the working pose")
	mode.start_game(true)
	await process_frame
	assert(save.has_session() == false, "restored session is consumed")
	assert(camera.camera.global_transform.origin.distance_to(camera.home.origin) > 0.02,
		"restore must not snap the camera: the transition is still running")
	await create_timer(0.7).timeout
	assert(camera.camera.global_transform.origin.distance_to(camera.home.origin) < 0.01,
		"transition reaches the working pose")
	print("PASS: headless skips the menu, enter blocks interaction, start returns control, menu saves the session, restore keeps the camera tween")
	scene.queue_free()
	await create_timer(0.2).timeout
	quit()
