class_name ElevatorDoors
extends Node

signal opened
signal closed
signal movement_started(open: bool)
signal reset_performed

@export var left_door: Node3D
@export var right_door: Node3D
@export var left_travel: float = 1.140162
@export var right_travel: float = 1.153866
@export var animation_seconds: float = 0.85
var left_open: Vector3
var right_open: Vector3
var left_closed: Vector3
var right_closed: Vector3
var is_open: bool = false
var moving: bool = false
var target_open: bool = false
var animation: Tween

func _ready() -> void:
	# The GLB stores the leaves in their fully open positions.
	left_open = left_door.position
	right_open = right_door.position
	left_closed = left_open + Vector3(left_travel, 0, 0)
	right_closed = right_open - Vector3(right_travel, 0, 0)
	reset()

func open_doors() -> void:
	_move(true)

func close_doors() -> void:
	_move(false)

func _move(open: bool) -> void:
	if moving and target_open == open:
		return
	if not moving and is_open == open:
		return
	if animation:
		animation.kill()
	target_open = open
	moving = true
	movement_started.emit(open)
	var left_target := left_open if open else left_closed
	var right_target := right_open if open else right_closed
	if animation_seconds <= 0.0:
		left_door.position = left_target
		right_door.position = right_target
		_finish()
		return
	animation = create_tween().set_parallel(true)
	animation.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animation.tween_property(left_door, "position", left_target, animation_seconds)
	animation.tween_property(right_door, "position", right_target, animation_seconds)
	animation.chain().tween_callback(_finish)

func _finish() -> void:
	is_open = target_open
	moving = false
	if is_open:
		opened.emit()
	else:
		closed.emit()

func reset() -> void:
	if animation:
		animation.kill()
	moving = false
	is_open = false
	target_open = false
	left_door.position = left_closed
	right_door.position = right_closed
	reset_performed.emit()

func are_closed() -> bool:
	return not moving and not is_open
