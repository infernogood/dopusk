class_name DeskCamera
extends Node

signal paper_returned
signal paper_picked_up

@export var camera: Camera3D
@export var paper: Node3D
@export var monitor: Node3D
@export var phone: Node3D
@export var fax: Node3D
@export var panel: Node3D
@export var yaw_limit: float = 28.0
@export var pitch_limit: float = 16.0
@export var sensitivity: float = 0.12
@export var transition_seconds: float = 0.55
var focused_item: String = ""
var home: Transform3D
var paper_home: Transform3D
var look_offset := Vector2.ZERO
var transition: Tween
var dragging: bool = false
var touch_start := Vector2.ZERO
var touch_dragged: bool = false
var paper_raised: bool = false

func _ready() -> void:
	camera.look_at(Vector3(2.0, 0.91, 1.35))
	home = camera.global_transform
	paper_home = paper.global_transform

func _unhandled_input(event: InputEvent) -> void:
	if not focused_item.is_empty() or is_transitioning():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		dragging = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rotate_view(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
			touch_dragged = false
	elif event is InputEventScreenDrag:
		if event.position.distance_to(touch_start) > 12.0:
			touch_dragged = true
		if touch_dragged:
			rotate_view(event.relative)
			get_viewport().set_input_as_handled()

func rotate_view(relative: Vector2) -> void:
	look_offset.x = clampf(look_offset.x - relative.x * sensitivity, -yaw_limit, yaw_limit)
	look_offset.y = clampf(look_offset.y - relative.y * sensitivity, -pitch_limit, pitch_limit)
	camera.global_basis = Basis(Vector3.UP, deg_to_rad(look_offset.x)) * home.basis * Basis(Vector3.RIGHT, deg_to_rad(look_offset.y))

func is_transitioning() -> bool:
	return transition != null and transition.is_running()

func focus(item: String) -> void:
	if item == focused_item:
		return
	focused_item = item
	dragging = false
	if transition:
		transition.kill()
	var target := home
	if item == "Монитор":
		var screen_center := monitor.to_global(Vector3(0, 0.3023, 0.267))
		target.origin = screen_center + monitor.global_basis.z.normalized() * 0.48
		target = target.looking_at(screen_center)
	elif item == "Пульт":
		target.origin = panel.to_global(Vector3(0, 0.50, 0.34))
		target = target.looking_at(panel.to_global(Vector3(0, 0, 0)))
	elif item == "Телефон":
		target.origin = phone.global_position + Vector3(0.0, 0.48, 0.7)
		target = target.looking_at(phone.global_position + Vector3(0.20, 0.04, 0.0))
	elif item == "Факс" and fax != null:
		target.origin = fax.to_global(Vector3(0, 0.50, 0.65))
		target = target.looking_at(fax.to_global(Vector3(0, 0.15, 0.12)))
	elif item == "Заявка":
		target.origin -= home.basis.z * 0.06
	else:
		target.basis = Basis(Vector3.UP, deg_to_rad(look_offset.x)) * home.basis * Basis(Vector3.RIGHT, deg_to_rad(look_offset.y))
	var paper_target := paper_home
	if item == "Заявка":
		paper_raised = true
		paper_target = Transform3D(target.basis * Basis(Vector3.RIGHT, PI / 2.0), target.origin - target.basis.z * 0.43)
		paper_target.basis = paper_target.basis.scaled(paper_home.basis.get_scale())
	transition = create_tween().set_parallel(true)
	transition.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	transition.tween_property(camera, "global_transform", target, transition_seconds)
	transition.tween_property(paper, "global_transform", paper_target, transition_seconds)
	if item == "Заявка":
		paper_picked_up.emit()
	elif paper_raised:
		transition.chain().tween_callback(_finish_paper_return)

func _finish_paper_return() -> void:
	paper_raised = false
	paper_returned.emit()

func reset() -> void:
	if transition:
		transition.kill()
	focused_item = ""
	paper_raised = false
	look_offset = Vector2.ZERO
	dragging = false
	camera.global_transform = home
	paper.global_transform = paper_home
