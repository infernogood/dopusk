extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	await process_frame
	var shift: ShiftController = scene.get_node("ShiftController")
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var lift := shift.elevator
	var doors := lift.doors
	doors.animation_seconds = 0.12
	lift.set_process(false)
	assert(doors.are_closed())
	assert(not crt.cargo.visible)
	assert(is_equal_approx(doors.left_door.position.x, -0.998189))
	assert(is_equal_approx(doors.right_door.position.x, -0.011521))
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift._process(4.0)
	assert(doors.moving)
	assert(shift.phase == ShiftController.Phase.WAITING_FOR_CARGO)
	assert(not crt.cargo.visible) # Opening doors must not reveal cargo early.
	shift.decide(true)
	assert(shift.decisions.is_empty())
	await create_timer(0.05).timeout
	scene._toggle_pause()
	var stopped := doors.left_door.position
	await create_timer(0.15, true).timeout
	assert(doors.left_door.position.is_equal_approx(stopped))
	assert(not crt.cargo.visible)
	scene._toggle_pause()
	await create_timer(0.2).timeout
	assert(doors.is_open and not doors.moving)
	assert(doors.left_door.position.is_equal_approx(doors.left_open))
	assert(doors.right_door.position.is_equal_approx(doors.right_open))
	assert(shift.phase == ShiftController.Phase.INSPECTION)
	assert(crt.cargo.visible)
	scene._toggle_pause()
	var glitch_remaining := crt.glitch_remaining
	await create_timer(0.15, true).timeout
	assert(crt.glitch_remaining == glitch_remaining)
	scene._toggle_pause()
	shift.decide(true)
	assert(doors.moving)
	assert(crt.cargo.visible) # Keep the inspected cargo while the doors close.
	var remaining := lift.remaining
	lift._process(4.0)
	assert(lift.remaining == remaining) # Travel waits for closed leaves.
	await create_timer(0.2).timeout
	assert(doors.are_closed())
	lift._process(4.0)
	assert(lift.state == ElevatorController.State.IDLE)
	assert(not crt.cargo.visible)
	shift.next_request()
	await preload("res://tests/fax_test_flow.gd").receive(scene)
	shift.call_elevator()
	lift._process(4.0)
	await create_timer(0.03).timeout
	assert(not crt.cargo.visible)
	scene._restart()
	await create_timer(0.2).timeout
	assert(doors.are_closed())
	assert(shift.phase == ShiftController.Phase.REQUEST)
	assert(lift.state == ElevatorController.State.IDLE and not lift.awaiting_open)
	assert(not crt.cargo.visible)
	# Reversing an in-flight animation must finish at the latest target.
	doors.open_doors()
	await create_timer(0.03).timeout
	doors.close_doors()
	await create_timer(0.2).timeout
	assert(doors.are_closed())
	print("PASS: closed seam, open positions, arrival gating, closing before travel, pause, restart, reversed animation")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
