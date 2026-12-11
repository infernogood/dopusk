extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(0.2).timeout
	var rain: AudioStreamPlayer3D = scene.get_node("RainAmbience")
	var camera: Camera3D = scene.get_node("Camera3D")
	# Шаблоны Авроры экономят место: эмбиент — OGG, но луп включается в рантайме.
	assert(rain.stream is AudioStreamOggVorbis or rain.stream is AudioStreamWAV)
	if rain.stream is AudioStreamOggVorbis:
		var ogg := rain.stream as AudioStreamOggVorbis
		assert(ogg.loop and ogg.loop_offset == 0.0)
	else:
		var wav := rain.stream as AudioStreamWAV
		assert(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin == 0)
		assert(wav.loop_end == roundi(wav.get_length() * wav.mix_rate))
	assert(rain.playing and rain.process_mode == Node.PROCESS_MODE_PAUSABLE)
	assert(rain.global_position.x > 4.0)
	assert(camera.global_basis.x.dot(rain.global_position - camera.global_position) > 0.0)
	scene._toggle_pause()
	var position := rain.get_playback_position()
	await create_timer(0.1, true).timeout
	assert(absf(rain.get_playback_position() - position) < 0.02)
	scene._toggle_pause()
	assert(rain.playing)
	scene._restart()
	assert(rain.playing)
	print("PASS: looping spatial rain, behind right wall, pause/resume, continuous after restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
