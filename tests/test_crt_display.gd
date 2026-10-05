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
	var shift: ShiftController = scene.get_node("ShiftController")
	shift.elevator.doors.animation_seconds = 0.0
	var ui: OperatorUI = scene.get_node("OperatorUI")
	assert(crt.feed_viewport.own_world_3d)
	assert(crt.feed_viewport.find_world_3d() != scene.get_world_3d())
	assert(not crt.cargo.visible)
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
		assert(crt.cargo.get_child_count() == shift.current_request().actual_count)
		assert(crt.cargo_label.text.contains(shift.current_request().actual_type))
		assert(crt.mass_value.text.contains("%.1f" % shift.current_request().actual_mass))
		var allow := RuleEvaluator.evaluate(shift.current_request(), shift.rules).is_empty()
		shift.decide(allow)
		assert(crt.status_label.text.contains("ПОЛУЧАТЕЛЮ" if allow else "ОТПРАВИТЕЛЮ"))
		shift.elevator._process(4.0)
		assert(not crt.cargo.visible)
		shift.next_request()
	assert(crt.status_label.text.contains("ЗАВЕРШЕНА"))
	assert(crt.cargo.get_child_count() == 0)
	scene._restart()
	assert(crt.cargo.get_child_count() == 2 and not crt.cargo.visible)
	assert(crt.mass_value.text == "— КГ")
	print("PASS: isolated feed world, CRT data across 8 requests, cargo counts, hidden pre-arrival data, return, finish, restart")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
