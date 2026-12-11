extends SceneTree
## E2: помехи на CRT в режиме меню — шейдер, слои, звук, переключение в рабочий эфир.

var errors: int = 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		push_error("FAIL: " + message)


func run() -> void:
	root.size = Vector2i(1280, 800)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var audio: CRTStaticAudio = scene.get_node("Monitor/CRTStatic") as CRTStaticAudio
	check(crt != null, "CRTDisplay node")
	check(audio != null, "CRTStatic audio node under the monitor")
	check(crt.static_layer != null, "static layer exists")
	check(crt.static_material != null and crt.static_material.shader != null, "static shader attached")

	# 1. Звук: OGG зациклен в коде, по умолчанию тишина (не слышен в игре).
	check(audio.stream != null, "static stream loaded")
	if audio.stream is AudioStreamOggVorbis:
		check((audio.stream as AudioStreamOggVorbis).loop, "ogg stream is looped")
	check(audio.volume_db <= -55.0, "static is silent before the menu, volume %s" % audio.volume_db)
	check(audio.menu_active == false, "audio starts inactive")

	# 2. Униформы шейдера, которые задаёт меню.
	var uniforms: Array[String] = []
	for entry: Dictionary in crt.static_material.shader.get_shader_uniform_list():
		uniforms.append(str(entry["name"]))
	for name: String in ["noise_strength", "time_scale", "scanline_strength", "vignette", "phosphor", "tear_strength"]:
		check(uniforms.has(name), "shader uniform %s" % name)

	# 3. Режим меню: помехи на экране, эфир лифта остановлен, звук включён.
	crt.set_menu_mode(true)
	await process_frame
	check(crt.static_layer.visible, "static layer visible in the menu")
	check(crt.menu_mode, "CRT knows it is in menu mode")
	check(crt.feed_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "elevator feed frozen in the menu")
	check(crt.screen_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "CRT screen keeps redrawing the static")
	check(is_equal_approx(float(crt.static_material.get_shader_parameter("time_scale")), 1.0), "static shader animated in the menu")
	check(audio.menu_active, "static audio switched on")
	for overlay: CanvasItem in [crt.heading, crt.status_label, crt.cargo_label, crt.mass_value]:
		check(overlay != null and not overlay.is_visible_in_tree(), "telemetry labels hidden behind the static")

	# 4. Возврат в игру: помехи скрыты, эфир снова считается, звук гаснет.
	crt.set_menu_mode(false)
	await process_frame
	check(not crt.static_layer.visible, "static layer hidden in play mode")
	check(not crt.menu_mode, "CRT left menu mode")
	check(crt.feed_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, "elevator feed resumes")
	check(not audio.menu_active, "static audio switched off")
	check(crt.heading.text.begins_with(tr("ЛИФТ 01")), "CRT heading restored: %s" % crt.heading.text)

	# 5. Затухание реально доводит громкость до тишины.
	await create_timer(1.4).timeout
	check(audio.volume_db <= -55.0, "fade-out reaches silence, volume %s" % audio.volume_db)

	if errors == 0:
		print("PASS: static shader layers, frozen feed, looped ogg, menu audio fade, telemetry restore")
	scene.queue_free()
	await process_frame
	quit()
