extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await process_frame
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var landing: FloorLanding = crt.cabin.get_node("FloorLanding")
	var lift := crt.shift.elevator
	lift.set_process(false)
	lift.doors.animation_seconds = 0.0
	assert(landing.profiles.size() == 8 and landing.selected_floor == 0)
	for profile: FloorLandingProfile in landing.profiles:
		assert(landing.show_floor(profile.floor_number))
		assert(landing.get_node("Floor").material_override == profile.floor_material)
		assert(landing.get_node("LandingLight").light_color == profile.light_color)
		assert(is_equal_approx(landing.get_node("LandingLight").light_energy, profile.light_energy))
	assert(not landing.show_floor(99))
	landing.show_floor(0)
	for i in 8:
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		var before := landing.selected_floor
		var number := crt.shift.current_request().floor_number
		crt.shift.call_elevator()
		assert(landing.selected_floor == before)
		lift._process(4.0)
		assert(landing.selected_floor == number and lift.doors.is_open)
		assert(not landing.show_floor(0))
		if DisplayServer.get_name() != "headless" and i in [0, 1, 2, 4, 5]:
			await create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			crt.feed_viewport.get_texture().get_image().save_png("res://docs/previews/landing_floor_%d.png" % number)
		crt.shift.decide(true)
		lift._process(4.0)
		crt.shift.next_request()
		assert(landing.selected_floor == number)
	scene._restart()
	assert(landing.selected_floor == 0 and lift.doors.are_closed())
	print("PASS: 8 floor profiles, materials/lights, arrival behind closed doors, no switching while open, reset, existing deliveries")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
