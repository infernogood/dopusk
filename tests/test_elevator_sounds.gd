extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var sounds: Node = scene.get_node("ElevatorDoorSounds")
	var feedback: Node = scene.get_node("SoundFeedback")
	var doors: ElevatorDoors = scene.get_node("ElevatorController").doors
	assert(sounds.player.get_parent() == scene.get_node("Monitor"))
	assert(sounds.opening_sounds.size() == 2 and sounds.closing_sounds.size() == 2)
	assert(not sounds.player.playing and sounds.opening_index == 0 and sounds.closing_index == 0)
	doors.close_doors()
	assert(not sounds.player.playing and sounds.closing_index == 0)
	feedback.play_button(true)
	assert(feedback.click.playing and feedback.click.stream == feedback.button_sound)
	feedback.play_button(false)
	assert(feedback.click.playing and feedback.blocked.playing)
	# Full cycles must choose 1, 2, 1 independently for opening and closing.
	for cycle in 3:
		doors.open_doors()
		assert(sounds.player.playing and sounds.player.stream == sounds.opening_sounds[cycle % 2])
		assert(sounds.opening_index == cycle + 1)
		doors.open_doors()
		assert(sounds.opening_index == cycle + 1)
		if cycle == 1:
			await create_timer(0.12).timeout
			scene._toggle_pause()
			var position := doors.left_door.position
			await create_timer(0.15).timeout
			var audio_position: float = sounds.player.get_playback_position()
			await create_timer(0.15).timeout
			assert(doors.left_door.position == position and not sounds.player.can_process())
			assert(is_equal_approx(audio_position, sounds.player.get_playback_position()))
			scene._toggle_pause()
		await doors.animation.finished
		doors.open_doors()
		assert(sounds.opening_index == cycle + 1)
		doors.close_doors()
		assert(sounds.player.playing and sounds.player.stream == sounds.closing_sounds[cycle % 2])
		assert(sounds.closing_index == cycle + 1)
		await doors.animation.finished
	# A reversal replaces the active sound; reset stops it and restarts the sequence.
	doors.open_doors()
	doors.animation.custom_step(0.20)
	doors.close_doors()
	assert(sounds.player.stream == sounds.closing_sounds[1])
	scene._restart()
	assert(not sounds.player.playing and sounds.opening_index == 0 and sounds.closing_index == 0)
	assert(not feedback.click.playing and not feedback.blocked.playing)
	doors.open_doors()
	assert(sounds.player.stream == sounds.opening_sounds[0])
	doors.reset()
	assert(not sounds.player.playing and doors.are_closed())
	print("PASS: physical button sound, alternating door clips, duplicate commands, reversal, monitor source, pause, restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
