class_name InteractionController
extends Node

signal selected(item: String)
signal hovered(item: String)

## Порог дребезга в базовых пикселях: меньше — тап, больше — перетаскивание.
const DRAG_THRESHOLD := 12.0
const BASE_HEIGHT := 800.0

@export var camera: Camera3D
var enabled: bool = true
var pointed_item: String = ""
var touch_index: int = -1
var touch_active: bool = false
var touch_moved: bool = false
var touch_start := Vector2.ZERO

func _input(event: InputEvent) -> void:
	# _input() вызывается раньше _unhandled_input(), поэтому состояние жеста
	# обновляем здесь, а решение «тап или драг» принимаем при отпускании.
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			touch_index = touch.index
			touch_start = touch.position
			touch_moved = false
			touch_active = true
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if touch_active and drag.index == touch_index:
			if drag.position.distance_to(touch_start) > drag_threshold():
				touch_moved = true


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		if event is InputEventScreenTouch and not event.pressed:
			_reset_touch()
		return
	if event is InputEventMouseMotion:
		pointed_item = _pick(event.position)
		hovered.emit(pointed_item)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if not touch.pressed:
			# Коснулись и отпустили без смещения — тап. Тот же путь работает, когда
			# событие отпускания пришло без предшествующего нажатия (тесты, эмуляция).
			var tapped: bool = (not touch_active) or touch.index == touch_index
			var moved: bool = touch_moved
			_reset_touch()
			if tapped and not moved:
				_activate(_pick(touch.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_activate(_pick(event.position))
	elif event.is_action_pressed("interact"):
		_activate(_pick(get_viewport().get_mouse_position()))

## Порог перетаскивания в координатах вьюпорта с поправкой на масштаб экрана.
func drag_threshold() -> float:
	var screen_scale := maxf(1.0, DisplayServer.screen_get_scale())
	var viewport_scale := maxf(1.0, get_viewport().get_visible_rect().size.y / BASE_HEIGHT)
	return DRAG_THRESHOLD * maxf(screen_scale, viewport_scale)


func _reset_touch() -> void:
	touch_index = -1
	touch_active = false
	touch_moved = false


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
