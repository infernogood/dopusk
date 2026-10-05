extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await process_frame
	var music: ShiftMusic = scene.get_node("ShiftMusic")
	var shift := music.shift
	shift.elevator.set_process(false)
	shift.elevator.doors.animation_seconds = 0.0
	music.fade_seconds = 0.1
	assert(music.end_shift_track.resource_path == "res://assets/music/five.mp3")
	assert(not music.started and not music.player.playing)
	assert(music.loop_player.playing and music.loop_player.stream is AudioStreamOggVorbis)
	scene._toggle_pause()
	var loop_position := music.loop_player.get_playback_position()
	await create_timer(0.1, true).timeout
	assert(absf(music.loop_player.get_playback_position() - loop_position) < 0.02)
	scene._toggle_pause()
	for i in 8:
		assert(music.started == (i >= 4))
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		shift.elevator._process(4.0)
		shift.decide(RuleEvaluator.evaluate(shift.current_request(), shift.rules).is_empty())
		shift.elevator._process(4.0)
		shift.next_request()
	assert(music.started and music.player.playing)
	assert(music.player.stream is AudioStreamMP3 and (music.player.stream as AudioStreamMP3).loop)
	assert(music.player.stream != music.end_shift_track) # Playback settings do not mutate the source resource.
	assert(shift.phase == ShiftController.Phase.FINISHED)
	var stream := music.player.stream
	shift.changed.emit()
	assert(music.player.stream == stream)
	if music.fade.is_running():
		await music.fade.finished
	assert(is_equal_approx(music.player.volume_db, music.volume_db))
	assert(not music.loop_player.playing and music.loop_player.stream == null)
	# Start near the real MP3's end and verify that playback wraps without a new fade.
	music.player.seek(music.player.stream.get_length() - 0.08)
	await create_timer(0.35).timeout
	assert(music.player.playing and music.player.get_playback_position() < 1.0)
	assert(is_equal_approx(music.player.volume_db, music.volume_db))
	scene._toggle_pause()
	var position := music.player.get_playback_position()
	await create_timer(0.1, true).timeout
	assert(absf(music.player.get_playback_position() - position) < 0.02)
	scene._restart()
	assert(not music.started and not music.player.playing and music.fade == null)
	assert(music.loop_player.playing)
	# Replacing the exported resource takes effect next time music starts.
	var replacement := AudioStreamWAV.new()
	replacement.data = PackedByteArray([0, 0, 0, 0])
	music.end_shift_track = replacement
	music.start_request = 7
	shift.index = 5
	shift.changed.emit()
	assert(not music.started)
	shift.index = 6
	shift.changed.emit()
	assert(music.started and music.player.stream is AudioStreamWAV and music.player.stream != replacement)
	assert((music.player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
	assert(replacement.loop_mode == AudioStreamWAV.LOOP_DISABLED)
	shift.restart()
	music.end_shift_track = null
	shift.index = 7
	shift.changed.emit()
	assert(not music.started)
	print("PASS: looping ambience, crossfade at 5/8, end MP3 wraps at EOF, final screen, pause, reset, replaceable looping streams, timing, no end track")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
