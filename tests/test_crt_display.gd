extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await process_frame
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	crt.set_process(false) # Advance the short effect explicitly for deterministic checks.
	var shift: ShiftController = scene.get_node("ShiftController")
	shift.elevator.doors.animation_seconds = 0.0
	var ui: OperatorUI = scene.get_node("OperatorUI")
	assert(crt.feed_viewport.own_world_3d)
	assert(crt.feed_viewport.find_world_3d() != scene.get_world_3d())
	assert(not crt.cargo.visible)
	assert(crt.glitch_remaining == 0.0)
	assert(crt.cargo_label.text.contains("Ожидание"))
	ui.open_item("Монитор")
	assert(not ui.overlay.visible)
	for i in 8:
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		assert(not crt.cargo.visible)
		assert(crt.status_label.text.contains("ДВИЖЕНИИ"))
		shift.elevator._process(4.0)
		assert(crt.cargo.visible)
		assert(crt.glitch_remaining == crt.cargo_glitch_seconds)
		assert(crt.video_material.get_shader_parameter("glitch_strength") == 1.0)
		assert(crt.screen_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
		crt._process(crt.cargo_glitch_seconds * 0.5)
		var remaining := crt.glitch_remaining
		crt.refresh()
		assert(crt.glitch_remaining == remaining) # Ordinary refresh must not restart the glitch.
		assert(crt.video_material.get_shader_parameter("glitch_strength") > 0.0)
		assert(crt.video_material.get_shader_parameter("glitch_strength") < 1.0)
		crt._process(crt.cargo_glitch_seconds)
		assert(crt.glitch_remaining == 0.0)
		assert(crt.video_material.get_shader_parameter("glitch_strength") == 0.0)
		assert(crt.screen_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE)
		assert(crt.cargo.get_child_count() == shift.current_request().actual_count)
		assert(not crt.cargo_label.text.contains(shift.current_request().actual_type))
		assert(crt.cargo_label.text.contains("МЕСТ: %d" % shift.current_request().actual_count))
		assert(crt.mass_value.text.contains("%.1f" % shift.current_request().actual_mass))
		var allow := RuleEvaluator.evaluate(shift.current_request(), shift.rules).is_empty()
		shift.decide(allow)
		assert(crt.glitch_remaining == 0.0) # Closing doors keep the same cargo.
		assert(crt.status_label.text.contains("ПОЛУЧАТЕЛЮ" if allow else "ОТПРАВИТЕЛЮ"))
		shift.elevator._process(4.0)
		assert(not crt.cargo.visible)
		assert(crt.glitch_remaining == crt.cargo_glitch_seconds)
		crt._process(crt.cargo_glitch_seconds)
		shift.next_request()
	assert(crt.status_label.text.contains("ЗАВЕРШЕНА"))
	assert(crt.cargo.get_child_count() == 0)
	crt._start_glitch()
	scene._restart()
	assert(crt.glitch_remaining == 0.0)
	assert(crt.video_material.get_shader_parameter("glitch_strength") == 0.0)
	assert(crt.cargo.get_child_count() == 2 and not crt.cargo.visible)
	assert(crt.mass_value.text == "— КГ")
	print("PASS: isolated feed world, 8 requests, cargo counts, arrival/departure glitch, decay, refresh, finish, restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
