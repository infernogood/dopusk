extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var sounds: Node = scene.get_node("DeskSounds")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var fax: FaxPrinter = scene.get_node("Fax")
	var desk: DeskCamera = scene.get_node("DeskCamera")
	var returns := {"count": 0}
	desk.paper_returned.connect(func() -> void: returns.count += 1)
	desk.transition_seconds = 0.45
	fax.transfer_seconds = 0.45
	assert(not sounds.paper_player.playing and not sounds.clipboard_player.playing and not sounds.fax_player.playing)
	# Pressing a fax without a ready page still gives feedback.
	scene._select_item("Факс")
	assert(sounds.fax_player.playing and ui.current_item == "Факс")
	await create_timer(sounds.fax_player.stream.get_length() + 0.4).timeout
	assert(not sounds.fax_player.playing)
	scene.get_node("PhoneTutorial").skip()
	fax.set_process(false)
	fax._process(fax.print_seconds)
	scene._select_item("Факс")
	assert(fax.state == FaxPrinter.State.TRANSFERRING and sounds.fax_player.playing)
	assert(not sounds.paper_player.playing)
	await create_timer(0.08).timeout
	scene._toggle_pause()
	await create_timer(0.12).timeout
	assert(fax.state == FaxPrinter.State.TRANSFERRING and not sounds.paper_player.playing)
	assert(not sounds.fax_player.can_process())
	scene._toggle_pause()
	await fax.transfer.finished
	assert(fax.state == FaxPrinter.State.COLLECTED and sounds.paper_player.playing)
	assert(not sounds.clipboard_player.playing and returns.count == 0)
	assert(ui.current_item == "Заявка")
	await desk.transition.finished
	ui.close()
	assert(not sounds.clipboard_player.playing and returns.count == 0)
	await desk.transition.finished
	assert(sounds.clipboard_player.playing and returns.count == 1)
	assert(desk.paper.global_transform.is_equal_approx(desk.paper_home))
	ui.refresh()
	await create_timer(0.65).timeout
	assert(not sounds.clipboard_player.playing and returns.count == 1)
	# Picking it back up cancels the landing sound; switching views mid-return preserves it.
	assert(not sounds.paper_player.playing)
	ui.open_item("Заявка")
	assert(sounds.clipboard_pick_up_player.playing and not sounds.paper_player.playing)
	await desk.transition.finished
	ui.close()
	desk.transition.custom_step(0.10)
	ui.open_item("Заявка")
	await desk.transition.finished
	assert(returns.count == 1 and not sounds.clipboard_player.playing)
	ui.close()
	desk.transition.custom_step(0.10)
	ui.open_item("Монитор")
	await desk.transition.finished
	assert(returns.count == 2 and sounds.clipboard_player.playing)
	scene._toggle_pause()
	assert(not sounds.clipboard_player.can_process())
	await create_timer(0.12).timeout
	var paused_position: float = sounds.clipboard_player.get_playback_position()
	await create_timer(0.12).timeout
	assert(is_equal_approx(paused_position, sounds.clipboard_player.get_playback_position()))
	scene._restart()
	assert(not sounds.paper_player.playing and not sounds.clipboard_player.playing and not sounds.fax_player.playing)
	assert(not sounds.clipboard_pick_up_player.playing)
	ui.open_item("Телефон")
	await create_timer(0.3).timeout
	assert(returns.count == 2 and not sounds.clipboard_player.playing)
	# The final phone call locks unrelated props and must not sound the fax.
	scene.get_node("ShiftController").closing_call_pending = true
	scene._select_item("Факс")
	assert(not sounds.fax_player.playing)
	print("PASS: fax press, sheet arrival, holder landing, interrupted return, pause, restart, final-call lock")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
