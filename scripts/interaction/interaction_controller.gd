class_name InteractionController
extends Node

signal selected(item: String)
signal hovered(item: String)
@export var camera: Camera3D
var enabled: bool = true
var pointed_item: String = ""
var touch_origin := Vector2.ZERO
var touch_moved: bool = false

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		touch_origin = event.position
		touch_moved = false
	elif event is InputEventScreenDrag and event.position.distance_to(touch_origin) > 12.0:
		touch_moved = true


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion:
		pointed_item = _pick(event.position)
		hovered.emit(pointed_item)
	if event is InputEventScreenTouch and not event.pressed and not touch_moved:
		_activate(_pick(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_activate(_pick(event.position))
	elif event.is_action_pressed("interact"):
		_activate(_pick(get_viewport().get_mouse_position()))

func _activate(item: String) -> void:
	if not item.is_empty():
		selected.emit(item)
		get_viewport().set_input_as_handled()

func _pick(position: Vector2) -> String:
	var origin := camera.project_ray_origin(position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(position) * 10.0, 2)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	return str(hit.collider.get_meta("item", ""))
