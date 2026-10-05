extends Node

@export var elevator: ElevatorController
@export var monitor: Node3D
@export var opening_sounds: Array[AudioStream] = []
@export var closing_sounds: Array[AudioStream] = []
@export_range(-40.0, 0.0, 1.0) var volume_db: float = -20.0

var opening_index: int = 0
var closing_index: int = 0
var doors: ElevatorDoors
var player: AudioStreamPlayer3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# The feed has its own 3D world. Emit its sound at the office monitor.
	player = AudioStreamPlayer3D.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector3(0, 0.30, 0.267)
	player.unit_size = 2.0
	player.max_distance = 10.0
	player.volume_db = volume_db
	monitor.add_child(player)
	doors = elevator.doors
	doors.movement_started.connect(_on_movement_started)
	doors.reset_performed.connect(reset)

func _on_movement_started(open: bool) -> void:
	player.stop()
	if get_tree().paused or doors.animation_seconds <= 0.0:
		return
	var sounds := opening_sounds if open else closing_sounds
	if sounds.is_empty():
		return
	var index := opening_index if open else closing_index
	player.stream = sounds[index % sounds.size()]
	if open:
		opening_index += 1
	else:
		closing_index += 1
	if player.stream != null:
		player.play()

func reset() -> void:
	opening_index = 0
	closing_index = 0
	player.stop()

func _exit_tree() -> void:
	if is_instance_valid(player):
		player.stop()
		player.stream = null
