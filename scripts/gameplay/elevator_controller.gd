class_name ElevatorController
extends Node

signal arrived
signal delivery_completed
signal changed

enum State { IDLE, MOVING, ARRIVED, DELIVERING }
enum Destination { NONE, RECEIVER, SENDER }
@export var travel_seconds: float = 3.0
var state: State = State.IDLE
var remaining: float = 0.0
var destination: Destination = Destination.NONE
var doors: ElevatorDoors
var awaiting_open: bool = false

func bind_doors(controller: ElevatorDoors) -> void:
	if doors != null:
		doors.opened.disconnect(_on_doors_opened)
	doors = controller
	doors.opened.connect(_on_doors_opened)
	doors.reset()

func _on_doors_opened() -> void:
	if state == State.ARRIVED and awaiting_open:
		awaiting_open = false
		arrived.emit()


func _process(delta: float) -> void:
	if state != State.MOVING and state != State.DELIVERING:
		return
	if doors != null and not doors.are_closed():
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining > 0.0:
		return
	if state == State.MOVING:
		state = State.ARRIVED
		awaiting_open = doors != null
		changed.emit()
		if doors != null:
			doors.open_doors()
		else:
			arrived.emit()
	else:
		state = State.IDLE
		changed.emit()
		delivery_completed.emit()

func dispatch() -> bool:
	if state != State.IDLE:
		return false
	destination = Destination.NONE
	state = State.MOVING
	remaining = travel_seconds
	if doors != null:
		doors.close_doors()
	changed.emit()
	return true

func complete_delivery(allow: bool) -> bool:
	if state != State.ARRIVED or awaiting_open:
		return false
	destination = Destination.RECEIVER if allow else Destination.SENDER
	state = State.DELIVERING
	remaining = travel_seconds
	if doors != null:
		doors.close_doors()
	changed.emit()
	return true

func reset() -> void:
	destination = Destination.NONE
	awaiting_open = false
	if doors != null:
		doors.reset()
	state = State.IDLE
	remaining = 0.0
	changed.emit()

func delivery_status() -> String:
	if destination == Destination.NONE:
		return ""
	if state == State.IDLE:
		return tr("Груз доставлен получателю.") if destination == Destination.RECEIVER else tr("Груз возвращён отправителю.")
	return tr("Груз направлен получателю.") if destination == Destination.RECEIVER else tr("Груз возвращается отправителю.")
