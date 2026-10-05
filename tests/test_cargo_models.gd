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
	var types := ["Оборудование", "Запчасти", "Документы", "Приборы", "Инструменты"]
	for i in types.size():
		var request := CargoRequest.new()
		request.actual_type = types[i]
		request.actual_count = 6
		crt._rebuild_cargo(request)
		assert(crt.cargo.get_child_count() == 6)
		for place: Node3D in crt.cargo.get_children():
			assert(place.get_meta("cargo_type") == types[i])
			var model := place.get_child(0) as Node3D
			assert(model.scene_file_path.ends_with("Box%d.glb" % (i + 1)))
			var bounds := model.transform * crt._model_bounds(model)
			assert(absf(bounds.position.y) < 0.001)
			assert(absf(bounds.get_center().x) < 0.001 and absf(bounds.get_center().z) < 0.001)
			assert(bounds.size.x <= 0.651 and bounds.size.z <= 0.501 and bounds.size.y <= 0.761)
	# Wrong-type deliveries must show the actual cargo, never the expected one.
	crt._rebuild_cargo(crt.shift.requests[2])
	assert(crt.cargo.get_child(0).get_child(0).scene_file_path.ends_with("Box2.glb"))
	crt.shift.elevator.set_process(false)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	crt.shift.call_elevator()
	assert(not crt.cargo.visible)
	crt.shift.elevator._process(4.0)
	assert(crt.shift.elevator.awaiting_open and crt.cargo.visible)
	assert(crt.cargo_label.text.contains("Ожидание"))
	print("PASS: 5 cargo models, 6 places each, normalized bounds and floor, actual type, cargo present before doors open")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
