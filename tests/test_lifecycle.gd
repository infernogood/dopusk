extends SceneTree

## Проверяет поведение при сворачивании/потере фокуса: пауза, тишина,
## автосохранение в user://session.json (в песочнице Авроры — ~/.local/share/<org>/<name>).
## Автозагрузка SaveService ищется по пути: в режиме --script её имя недоступно
## на этапе компиляции.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var service: Node = root.get_node("SaveService")
	assert(service != null, "SaveService autoload is missing")
	service.clear_session()
	assert(not service.has_session(), "session file must not exist before the test")

	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var ui: OperatorUI = scene.get_node("OperatorUI")
	var shift: ShiftController = scene.get_node("ShiftController")
	# Сбрасываем состояние на случай, если движок прислал FOCUS_OUT при старте.
	scene.get_tree().paused = false
	ui.paused = false
	scene._set_audio_muted(false)
	await process_frame

	# --- сворачивание -----------------------------------------------------
	# FOCUS_OUT до первого FOCUS_IN (окно создано фоновым) игнорируется.
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not scene.get_tree().paused, "suspend before the first focus must be ignored")

	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(scene.get_tree().paused, "tree must be paused when the app loses focus")
	assert(ui.paused, "UI must show the pause modal")
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "audio bus must be muted")
	assert(service.has_session(), "session file must be written on suspend")
	var session_path := str(service.session_path())
	assert(FileAccess.file_exists(session_path), "session file missing: %s" % session_path)
	var saved: Dictionary = service.load_session()
	assert(not saved.is_empty(), "session must be readable: %s" % str(service.last_error))
	assert(int(saved.get("version", 0)) == int(service.FORMAT_VERSION))
	assert(int(saved.get("shift_number", 0)) == shift.shift_number)
	assert(int(saved.get("request_index", -1)) == shift.index)
	assert(saved.get("journal") is Array, "journal snapshot must be an array")
	assert((saved.get("journal") as Array).size() == shift.journal.size())

	# Пауза при сворачивании не должна терять открытый предмет.
	ui.open_item("Пульт")
	await process_frame
	assert(ui.paused, "opening an item must not unpause the suspended game")

	# --- возврат в приложение --------------------------------------------
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "audio bus must be unmuted")
	assert(scene.get_tree().paused, "game must wait for an explicit resume")
	assert(ui.paused, "pause modal must stay until the player continues")

	# Явное продолжение игроком.
	scene._toggle_pause()
	await process_frame
	assert(not scene.get_tree().paused, "manual resume must unpause the tree")
	assert(not ui.paused, "manual resume must hide the pause modal")

	# --- повторное сворачивание перезаписывает файл ----------------------
	ui.close()
	await process_frame
	scene._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(service.has_session())
	scene._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	scene._toggle_pause()

	# --- новый старт смены очищает автосохранение ------------------------
	scene._restart()
	assert(not service.has_session(), "restart must clear the stale session")
	assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")))

	print("PASS: lifecycle pause, mute, autosave and resume (%s)" % session_path)
	service.clear_session()
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
