class_name CargoMarkings
extends RefCounted

## Ключи справочника текстур: русские названия груза из CargoRequest.*_type, перевод — только в точке вывода.
const TEXTURES := {
	"Оборудование": preload("res://assets/textures/cargo/equipment.png"),
	"Запчасти": preload("res://assets/textures/cargo/spare_parts.png"),
	"Документы": preload("res://assets/textures/cargo/documents.png"),
	"Приборы": preload("res://assets/textures/cargo/instruments.png"),
	"Инструменты": preload("res://assets/textures/cargo/tools.png"),
}

static func texture_for(cargo_type: String) -> Texture2D:
	return TEXTURES.get(cargo_type)

static func apply_to(place: Node3D, model: Node3D, model_bounds: AABB, cargo_type: String) -> void:
	var texture := texture_for(cargo_type)
	if texture == null:
		return
	var bounds := model.transform * model_bounds
	var side := minf(bounds.size.x, bounds.size.z) * 0.84
	var center := Vector3(bounds.get_center().x, bounds.end.y + 0.001, bounds.get_center().z)
	# The toolbox handle rises above its lid; put the label beside the handle.
	var lid := model.find_child("ToolboxLid", true, false) as MeshInstance3D
	if lid != null:
		bounds = (place.global_transform.affine_inverse() * lid.global_transform) * lid.get_aabb()
		side = minf(bounds.size.x * 0.30, bounds.size.z * 0.84)
		center = Vector3(bounds.position.x + bounds.size.x * 0.18, bounds.end.y + 0.001, bounds.get_center().z)
	var mark := _surface(place, "TopCargoMark", texture, side)
	mark.position = center
	# Face up, with the pictogram upright from the surveillance camera.
	mark.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	if lid != null:
		var front := _surface(place, "FrontCargoMark", texture, minf(bounds.size.x, (model.transform * model_bounds).size.y) * 0.64)
		front.position = Vector3(0, (model.transform * model_bounds).size.y * 0.37, bounds.position.z - 0.001)
		front.rotation_degrees.y = 180.0

static func _surface(parent: Node3D, node_name: String, texture: Texture2D, side: float) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	surface.name = node_name
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * side
	surface.mesh = quad
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 1.0
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
	return surface
