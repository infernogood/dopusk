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
	var paper: RequestPaperDisplay = scene.get_node("RequestPaperDisplay")
	assert(paper.cargo_icon.texture == CargoMarkings.texture_for(crt.shift.current_request().expected_type))
	var types := ["Оборудование", "Запчасти", "Документы", "Приборы", "Инструменты"]
	var seen_textures: Array[Texture2D] = []
	for i in types.size():
		var request := CargoRequest.new()
		request.actual_type = types[i]
		request.actual_count = 6
		crt._rebuild_cargo(request)
		assert(crt.cargo.get_child_count() == 6)
		var texture := CargoMarkings.texture_for(types[i])
		assert(texture != null and texture not in seen_textures)
		seen_textures.append(texture)
		for place: Node3D in crt.cargo.get_children():
			assert(place.get_meta("cargo_type") == types[i])
			var model := place.get_child(0) as Node3D
			assert(model.scene_file_path.ends_with("Box%d.glb" % (i + 1)))
			var bounds := model.transform * crt._model_bounds(model)
			assert(absf(bounds.position.y) < 0.001)
			assert(absf(bounds.get_center().x) < 0.001 and absf(bounds.get_center().z) < 0.001)
			assert(bounds.size.x <= 0.651 and bounds.size.z <= 0.501 and bounds.size.y <= 0.761)
			var mark := place.get_node("TopCargoMark") as MeshInstance3D
			assert(mark.get_active_material(0).albedo_texture == texture)
			assert(mark.basis.z.dot(Vector3.UP) > 0.99)
			assert(mark.position.y <= bounds.end.y + 0.002)
			assert(mark.position.y > bounds.position.y)
			assert((mark.mesh as QuadMesh).size.x < minf(bounds.size.x, bounds.size.z))
	# Wrong-type deliveries must show the actual cargo, never the expected one.
	crt._rebuild_cargo(crt.shift.requests[2])
	assert(crt.cargo.get_child(0).get_child(0).scene_file_path.ends_with("Box2.glb"))
	assert(crt.cargo.get_child(0).get_node("TopCargoMark").get_active_material(0).albedo_texture == CargoMarkings.texture_for("Запчасти"))
	crt.shift.elevator.set_process(false)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	crt.shift.call_elevator()
	assert(not crt.cargo.visible)
	crt.shift.elevator._process(4.0)
	assert(crt.shift.elevator.awaiting_open and not crt.cargo.visible)
	assert(crt.cargo_label.text.contains("Ожидание"))
	await crt.shift.elevator.doors.opened
	assert(crt.cargo.visible)
	print("PASS: 5 distinct cargo marks, paper reference, 6 places each, normalized bounds, actual type, arrival gating")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
