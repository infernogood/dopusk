extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var shift: ShiftController = scene.get_node("ShiftController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var anomaly: ElevatorAnomalies = scene.get_node("ElevatorAnomalies")
	anomaly.set_process(false)
	var motion := anomaly.head_motion
	assert(motion.skeleton != null and motion.bones.size() == 2)
	var skeleton := motion.skeleton
	var head := motion.bones[1]
	var hips := skeleton.find_bone("mixamorig_Hips")
	var hips_before := skeleton.get_bone_pose(hips)
	var person_before := anomaly.person.transform
	var neutral := head_forward(anomaly)
	for request_index in [3, 7]:
		scene._start_shift(2)
		shift.elevator.set_process(false)
		shift.elevator.doors.animation_seconds = 0.0
		shift.index = request_index
		shift.changed.emit()
		await preload("res://tests/fax_test_flow.gd").receive(scene)
		ui.close()
		shift.call_elevator()
		shift.elevator._process(4.0)
		ui.open_item("Монитор")
		anomaly._process(2.0)
		assert(motion.elapsed == 0.0, "Hidden passenger must remain neutral")
		ui.close()
		ui.open_item("Монитор")
		assert(anomaly.person.visible and motion.elapsed == 0.0)
		anomaly._process(0.4)
		assert(head_forward(anomaly).is_equal_approx(neutral), "Brief stillness before motion")
		anomaly._process(0.4)
		assert(head_forward(anomaly).y < neutral.y, "Chin dips before the rise")
		var paused_rotation := skeleton.get_bone_pose_rotation(head)
		var paused_time := motion.elapsed
		root.get_tree().paused = true
		anomaly._process(2.0)
		assert(motion.elapsed == paused_time)
		assert(skeleton.get_bone_pose_rotation(head).is_equal_approx(paused_rotation))
		root.get_tree().paused = false
		anomaly._process(1.2)
		var midway := head_forward(anomaly)
		anomaly._process(2.2)
		var raised := head_forward(anomaly)
		print("HEAD direction neutral=", neutral, " halfway=", midway, " raised=", raised)
		assert(raised.y > 0.5 and raised.y > midway.y, "Head must look upward in world space")
		var head_position := (skeleton.global_transform * skeleton.get_bone_global_pose(head)).origin
		var toward_camera := (motion.camera.global_position - head_position).normalized()
		assert(raised.dot(toward_camera) > 0.999, "Face must look at the actual camera, not merely upward")
		anomaly._process(0.3)
		assert(head_forward(anomaly).dot((motion.camera.global_position - (skeleton.global_transform * skeleton.get_bone_global_pose(head)).origin).normalized()) > 0.999, "Gaze stays on camera during breathing")
		assert(skeleton.get_bone_pose(hips).is_equal_approx(hips_before), "Feet and pelvis stay planted")
		assert(anomaly.person.transform.is_equal_approx(person_before))
		ui.close()
		ui.open_item("Монитор")
		assert(is_equal_approx(motion.elapsed, 4.5), "Reopening monitor must not replay motion")
		shift.decide(false)
		anomaly._process(1.0)
		assert(is_equal_approx(motion.elapsed, 4.5), "Motion stops after inspection")
		scene._restart()
		assert(motion.elapsed == 0.0 and head_forward(anomaly).is_equal_approx(neutral))
	scene._start_shift(1)
	assert(not anomaly.person.visible and motion.elapsed == 0.0)
	print("PASS: rigged upward head motion in both deliveries, anticipation, pause, planted body, no replay, restart and shift reset")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func head_forward(anomaly: ElevatorAnomalies) -> Vector3:
	var skeleton := anomaly.head_motion.skeleton
	var head := anomaly.head_motion.bones[1]
	return (skeleton.global_basis * skeleton.get_bone_global_pose(head).basis * Vector3.RIGHT).normalized()
