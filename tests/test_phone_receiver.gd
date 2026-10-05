extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var phone: PhoneReceiver = scene.get_node("Phone")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var tutorial: PhoneTutorial = scene.get_node("PhoneTutorial")
	var shift: ShiftController = scene.get_node("ShiftController")
	var home := phone.handset.transform
	assert(not phone.lifted and not phone.line_player.playing)
	assert((phone.idle_line_sound as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED)
	assert(phone.line_player.stream != phone.idle_line_sound)
	ui.open_item("Телефон")
	assert(phone.lifted and tutorial.answered and not phone.line_player.playing)
	assert(phone.pick_up_player.playing)
	await create_timer(0.65).timeout
	assert(phone.handset.position.is_equal_approx(home.origin + phone.lift_offset))
	var lifted_transform := phone.handset.transform
	var completed_motion := phone.motion
	ui.refresh()
	ui.refresh()
	assert(phone.motion == completed_motion and phone.handset.transform == lifted_transform)
	# Leaving a conversation returns the receiver and plays the impact after landing.
	ui.close()
	assert(not phone.lifted and not phone.hang_up_player.playing)
	assert(not phone.pick_up_player.playing)
	await create_timer(phone.animation_seconds + 0.05).timeout
	assert(phone.handset.transform.is_equal_approx(home) and phone.hang_up_player.playing)
	# A second pickup interrupts a descent smoothly; pause freezes the animation.
	ui.open_item("Телефон")
	await create_timer(0.12).timeout
	ui.close()
	await create_timer(0.10).timeout
	var partial := phone.handset.transform
	ui.open_item("Телефон")
	assert(phone.handset.transform == partial and not phone.hang_up_player.playing)
	scene._toggle_pause()
	await create_timer(0.15).timeout
	assert(phone.handset.transform == partial)
	scene._toggle_pause()
	await create_timer(0.65).timeout
	assert(phone.handset.transform.is_equal_approx(lifted_transform))
	# Tutorial guidance remains a conversation; an ordinary free line gets the tone.
	tutorial.intro_complete = true
	tutorial.changed.emit()
	assert(not phone.line_player.playing)
	tutorial.skip()
	ui.open_item("Телефон")
	assert(phone.line_player.playing)
	await create_timer(1.1).timeout
	assert(phone.line_player.playing)
	scene._toggle_pause()
	assert(phone.line_player.stream_paused)
	scene._toggle_pause()
	assert(not phone.line_player.stream_paused)
	await create_timer(0.65).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/previews/phone_receiver_lifted.png")
	ui.open_item("Монитор")
	assert(not phone.lifted and not phone.line_player.playing)
	await create_timer(phone.animation_seconds + 0.05).timeout
	assert(phone.handset.transform.is_equal_approx(home) and phone.hang_up_player.playing)
	# Final dispatcher call suppresses the tone and hangs up when finished.
	shift.phase = ShiftController.Phase.FINISHED
	shift.closing_call_pending = true
	shift.changed.emit()
	ui.open_item("Телефон")
	assert(phone.lifted and tutorial.closing_answered and not phone.line_player.playing)
	await create_timer(0.65).timeout
	tutorial.finish_call()
	assert(not phone.lifted and not phone.line_player.playing)
	await create_timer(phone.animation_seconds + 0.05).timeout
	assert(phone.handset.transform.is_equal_approx(home) and phone.hang_up_player.playing)
	scene._restart()
	ui.open_item("Телефон")
	await create_timer(0.12).timeout
	scene._restart()
	assert(not phone.lifted and phone.handset.transform == home)
	assert(not phone.line_player.playing and not phone.hang_up_player.playing)
	assert(not phone.pick_up_player.playing)
	assert(tutorial.ringing())
	if DisplayServer.get_name() != "headless":
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/previews/phone_receiver_resting.png")
	print("PASS: handset pickup/return, interrupted animation, idle tone, dispatcher calls, hang-up, pause, restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
