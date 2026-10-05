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
	var panel: CabinPanelDisplay = crt.cabin.get_node("CabinPanel")
	var shift := crt.shift
	shift.elevator.doors.animation_seconds = 0.0
	shift.elevator.set_process(false)
	assert(panel.buttons.size() == 8 and panel.indicator.text == "—")
	for i in 8:
		var floor_number := shift.current_request().floor_number
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		shift.call_elevator()
		assert(panel.selected_floor == floor_number)
		assert(panel.indicator.text == ("↑" if floor_number >= 0 else "↓") + "\n" + str(floor_number))
		for floor_key: int in panel.buttons:
			var material := (panel.buttons[floor_key] as MeshInstance3D).material_override as StandardMaterial3D
			assert(material.emission_enabled == (floor_key == floor_number))
		shift.elevator._process(4.0)
		assert(panel.indicator.text == str(floor_number))
		var allow := i % 2 == 0
		shift.decide(allow)
		assert(panel.indicator.text.begins_with("↑" if allow else "↓"))
		scene._toggle_pause()
		assert(panel.indicator.text.begins_with("↑" if allow else "↓"))
		scene._toggle_pause()
		shift.elevator._process(4.0)
		assert(panel.indicator.text == str(floor_number))
		shift.next_request()
		assert(panel.indicator.text == "—")
	scene._restart()
	assert(panel.indicator.text == "—")
	for button: MeshInstance3D in panel.buttons.values():
		assert(not (button.material_override as StandardMaterial3D).emission_enabled)
	print("PASS: 8 button meshes, selected floors including basement, arrows, arrival, routes, pause, finish and reset")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
