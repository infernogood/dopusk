extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var crt: CRTDisplay = scene.get_node("CRTDisplay")
	var anomaly: ElevatorAnomalies = scene.get_node("ElevatorAnomalies")
	var shift: ShiftController = scene.get_node("ShiftController")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	var bounds := cabin_bounds(crt, anomaly.person)
	assert(bounds.position.y >= 0.0 and bounds.position.y <= 0.003, "Soles must rest just above the actual floor at Y=0")
	assert(cabin_intersections(crt, bounds) == 0, "Figure intersects cabin geometry with doors closed")
	# This check must detect the former pose, which crossed the closed door surfaces.
	var current_pose := anomaly.person.transform
	anomaly.person.position = Vector3(-0.68, 0.015, 1.45)
	anomaly.person.rotation_degrees = Vector3(0, -90, 0)
	var former_bounds := cabin_bounds(crt, anomaly.person)
	anomaly.person.transform = current_pose
	assert(cabin_intersections(crt, former_bounds, true) > 0, "The test must detect the old placement inside the doors")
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
		assert(not anomaly.person.visible)
		ui.close()
		ui.open_item("Монитор")
		assert(anomaly.person.visible)
		assert(cabin_intersections(crt, bounds) == 0, "Figure intersects cabin geometry with doors open")
		assert(not bounds.intersects(cabin_bounds(crt, crt.cabin.get_node("CabinPanel"))))
		for cargo: Node3D in crt.cargo.get_children():
			assert(not bounds.intersects(cabin_bounds(crt, cargo)))
		shift.decide(false)
		assert(cabin_intersections(crt, bounds) == 0, "Figure intersects doors during departure")
	print("PASS: figure inside actual cabin triangles, floor contact, old door penetration detected, closed/open doors, panel and all cargo in both passenger requests")
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()

func cabin_bounds(crt: CRTDisplay, object: Node3D) -> AABB:
	return (crt.cabin.global_transform.affine_inverse() * object.global_transform) * crt._model_bounds(object)

func cabin_intersections(crt: CRTDisplay, bounds: AABB, doors_only: bool = false) -> int:
	var count := 0
	# The cabin and railings are merged meshes; their AABBs contain empty standing space.
	# Check their actual triangles instead of treating those entire bounds as solid boxes.
	for mesh: MeshInstance3D in crt.cabin.get_node("ElevatorCabin").find_children("*", "MeshInstance3D", true, false):
		if doors_only and not str(mesh.name).begins_with("door_"):
			continue
		var transform := crt.cabin.global_transform.affine_inverse() * mesh.global_transform
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if triangle_intersects_box(transform * faces[i], transform * faces[i + 1], transform * faces[i + 2], bounds):
				count += 1
	return count

func triangle_intersects_box(a: Vector3, b: Vector3, c: Vector3, box: AABB) -> bool:
	var center := box.get_center()
	var half := box.size * 0.5
	var vertices: Array[Vector3] = [a - center, b - center, c - center]
	var edges: Array[Vector3] = [b - a, c - b, a - c]
	var normal := edges[0].cross(edges[1])
	if normal.length_squared() < 0.000000001:
		return false
	# Separating axis theorem: three box axes, the triangle normal, and nine edge crosses.
	var box_axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var axes: Array[Vector3] = box_axes.duplicate()
	axes.append(normal)
	for edge: Vector3 in edges:
		for axis: Vector3 in box_axes:
			axes.append(edge.cross(axis))
	for axis: Vector3 in axes:
		if axis.length_squared() < 0.000000001:
			continue
		axis = axis.normalized()
		var radius := half.dot(axis.abs())
		var p0 := vertices[0].dot(axis)
		var p1 := vertices[1].dot(axis)
		var p2 := vertices[2].dot(axis)
		if minf(p0, minf(p1, p2)) >= radius - 0.0001 or maxf(p0, maxf(p1, p2)) <= -radius + 0.0001:
			return false
	return true
