extends SceneTree

const LEFT_WALL_X: float = -1.0

# Preserve the source room, cut its window and map separate surface materials.
func _initialize() -> void:
	var room: Node3D = load("res://assets/models/room.glb").instantiate()
	var source: ArrayMesh = room.get_node("Cube").mesh
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var builders: Array[SurfaceTool] = []
	for i in 3:
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		builders.append(builder)
	for i in range(0, indices.size(), 3):
		if is_equal_approx(vertices[indices[i]].x, 4.0) and is_equal_approx(vertices[indices[i + 1]].x, 4.0) and is_equal_approx(vertices[indices[i + 2]].x, 4.0):
			continue
		for j in 3:
			var k := indices[i + j]
			var surface := 1 if normals[k].y > 0.9 else (2 if normals[k].y < -0.9 else 0)
			var vertex := vertices[k]
			if is_equal_approx(vertex.x, -4.0):
				vertex.x = LEFT_WALL_X
			add_vertex(builders[surface], vertex, normals[k], surface)
	# Opening: Y 1.15..2.75, Z -0.55..1.05; frame covers the border.
	wall_quad(builders[0], 0.0, 1.15, -5.0, 5.0)
	wall_quad(builders[0], 2.75, 5.6, -5.0, 5.0)
	wall_quad(builders[0], 1.15, 2.75, -5.0, -0.55)
	wall_quad(builders[0], 1.15, 2.75, 1.05, 5.0)
	var mesh := ArrayMesh.new()
	var material_paths := ["walls", "floor", "ceiling"]
	for i in builders.size():
		builders[i].index()
		builders[i].commit(mesh)
		mesh.surface_set_material(i, load("res://resources/room/%s.tres" % material_paths[i]))
	assert(ResourceSaver.save(mesh, "res://resources/room_window_mesh.tres") == OK)
	room.free()
	print("Saved textured room mesh with window opening")
	quit()

func add_vertex(builder: SurfaceTool, vertex: Vector3, normal: Vector3, surface: int) -> void:
	var uv: Vector2
	if surface == 0:
		var horizontal := vertex.z + 5.0 if absf(normal.x) > 0.9 else vertex.x - LEFT_WALL_X
		uv = Vector2(horizontal / 2.0, 1.0 - vertex.y / 5.6)
	else:
		var repeat_meters := 1.2 if surface == 1 else 2.0
		uv = Vector2((vertex.x - LEFT_WALL_X) / repeat_meters, (vertex.z + 5.0) / repeat_meters)
	builder.set_normal(normal)
	builder.set_uv(uv)
	builder.add_vertex(vertex)

func wall_quad(builder: SurfaceTool, y0: float, y1: float, z0: float, z1: float) -> void:
	var corners := [Vector3(4, y0, z0), Vector3(4, y1, z1), Vector3(4, y0, z1), Vector3(4, y1, z0)]
	for i in [0, 1, 2, 0, 3, 1]:
		var v: Vector3 = corners[i]
		add_vertex(builder, v, Vector3.LEFT, 0)
