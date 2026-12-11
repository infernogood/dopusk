extends SceneTree

## Проверяет, что проект настроен на GLES3 (Compatibility), шейдеры загрузились,
## а дополнительные виды (CRT, бланк, «странное письмо») созданы с нужными размерами.
## В headless проверяются только ресурсы и настройки; с --rendering-driver opengl3 —
## ещё и реальная отрисовка SubViewport.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	assert(method == "gl_compatibility", "rendering_method=%s" % method)
	var mobile_method := str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile"))
	assert(mobile_method == "gl_compatibility", "rendering_method.mobile=%s" % mobile_method)
	var physics := str(ProjectSettings.get_setting("physics/3d/physics_engine"))
	assert(physics == "GodotPhysics3D", "physics_engine=%s" % physics)

	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var psx: Node = scene.get_node("PSXPostProcess")
	assert(psx.shader_material != null and psx.shader_material.shader != null, "PSX shader missing")
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	assert(crt.video_material != null and crt.video_material.shader != null, "CRT shader missing")
	var fax: FaxPrinter = scene.get_node("Fax")
	assert(fax.print_material != null and fax.print_material.shader != null, "Fax shader missing")

	for shader: Shader in [psx.shader_material.shader, crt.video_material.shader, fax.print_material.shader]:
		assert(not shader.get_code().is_empty(), "empty shader code: %s" % shader.resource_path)
		assert(shader.get_code().contains("shader_type"), "shader without shader_type: %s" % shader.resource_path)

	assert(crt.feed_viewport.size == Vector2i(640, 506), "feed viewport size %s" % crt.feed_viewport.size)
	assert(crt.screen_viewport.size == Vector2i(960, 760), "screen viewport size %s" % crt.screen_viewport.size)
	assert(crt.feed_viewport.get_texture() != null, "feed viewport has no texture")
	assert(crt.screen_viewport.get_texture() != null, "screen viewport has no texture")

	var paper: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	assert(paper.viewport != null and paper.reading_viewport != null, "paper viewports missing")
	assert(paper.viewport.size == Vector2i(768, 1152), "paper viewport size %s" % paper.viewport.size)

	var adapter := RenderingServer.get_video_adapter_name()
	if DisplayServer.get_name() == "headless":
		print("PASS: GL compatibility settings, shaders and subviewports (headless)")
	else:
		assert(not adapter.is_empty(), "video adapter name is empty")
		crt.feed_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		paper.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await process_frame
		var feed_image: Image = crt.feed_viewport.get_texture().get_image()
		assert(feed_image != null and feed_image.get_width() == 640, "feed frame is empty")
		print("PASS: GL compatibility renderer drew subviewports on ", adapter)

	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
