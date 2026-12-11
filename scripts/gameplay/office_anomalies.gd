class_name OfficeAnomalies
extends Node

@export var shift: ShiftController
@export var ui: OperatorUI
@export var fax: FaxPrinter
@export var office_door: Node3D
@export var footsteps: Array[AudioStream] = []
@export var knock_sound: AudioStream
@export var handle_sound: AudioStream
@export var rattle_sounds: Array[AudioStream] = []
@export_range(-30.0, 0.0) var volume_db: float = -12.0
@export_range(0.2, 1.0) var step_interval: float = 0.52
@export_range(0.0, 5.0) var visitor_delay: float = 1.2
var step_player: AudioStreamPlayer3D
var door_player: AudioStreamPlayer3D
var handle_pivots: Array[Node3D] = []
var sequence: Tween
var handle_motion: Tween
var seen_requests: Array[String] = []
## Служебные состояния аномалии: сравниваются в тестах как идентификаторы, не переводятся.
var stage: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	step_player = _player()
	door_player = _player()
	# Rotate each lever around its spindle, without changing the source GLB.
	for lever_name: String in ["HandleLever1", "HandleLever-1"]:
		var lever := office_door.find_child(lever_name, true, false) as Node3D
		if lever == null:
			continue
		var pivot := Node3D.new()
		pivot.name = "RattlePivot" + lever_name
		lever.get_parent().add_child(pivot)
		pivot.position = lever.position + Vector3(0.052, 0, 0)
		lever.reparent(pivot, true)
		handle_pivots.append(pivot)
	shift.restarted.connect(reset)
	shift.changed.connect(_on_shift_changed)

func _player() -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.volume_db = volume_db
	player.unit_size = 4.0
	player.max_distance = 15.0
	office_door.add_child(player)
	player.position = Vector3(0, 1.0, -0.3)
	return player

func _process(_delta: float) -> void:
	if shift.shift_number != 2 or shift.phase != ShiftController.Phase.INSPECTION or ui.current_item != "Монитор":
		return
	var request := shift.current_request()
	if request == null or request.office_event == CargoRequest.OfficeEvent.NONE or request.request_id in seen_requests:
		return
	if request.office_event == CargoRequest.OfficeEvent.DOOR_VISITOR:
		seen_requests.append(request.request_id)
		start_visitor()
	elif fax.print_strange_letter():
		seen_requests.append(request.request_id)

func start_visitor() -> void:
	if sequence != null:
		sequence.kill()
	stage = "ожидание"
	sequence = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	sequence.tween_interval(visitor_delay)
	for i in 8:
		sequence.tween_callback(_step.bind(i))
		sequence.tween_interval(step_interval)
	sequence.tween_interval(0.8)
	sequence.tween_callback(_knock)
	sequence.tween_interval((knock_sound.get_length() if knock_sound != null else 1.0) + 0.8)
	for i in 5:
		sequence.tween_callback(_rattle.bind(i))
		sequence.tween_interval(0.85)
	sequence.tween_callback(_finish_visitor)

func _step(index: int) -> void:
	stage = "шаги"
	step_player.position = Vector3(lerpf(-2.8, 0.0, float(index) / 7.0), 0.1, -0.3)
	if not footsteps.is_empty():
		step_player.stream = footsteps[(index * 3) % footsteps.size()]
		step_player.play()

func _knock() -> void:
	stage = "стук"
	door_player.stream = knock_sound
	if door_player.stream != null:
		door_player.play()

func _rattle(index: int) -> void:
	stage = "ручка"
	door_player.stop()
	door_player.stream = handle_sound if index % 2 == 0 or rattle_sounds.is_empty() else rattle_sounds[(index / 2) % rattle_sounds.size()]
	if door_player.stream != null:
		door_player.play()
	if handle_motion != null:
		handle_motion.kill()
	handle_motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND).set_parallel(true)
	for pivot: Node3D in handle_pivots:
		pivot.rotation.z = 0.0
		handle_motion.tween_property(pivot, "rotation:z", deg_to_rad(32.0), 0.16)
	handle_motion.chain()
	for pivot: Node3D in handle_pivots:
		handle_motion.tween_property(pivot, "rotation:z", 0.0, 0.24)

func _finish_visitor() -> void:
	stage = ""
	door_player.stop()

func _on_shift_changed() -> void:
	if shift.phase == ShiftController.Phase.FINISHED:
		reset()

func reset() -> void:
	if sequence != null:
		sequence.kill()
		sequence = null
	if handle_motion != null:
		handle_motion.kill()
		handle_motion = null
	for pivot: Node3D in handle_pivots:
		pivot.rotation.z = 0.0
	step_player.stop()
	door_player.stop()
	seen_requests.clear()
	stage = ""

func _exit_tree() -> void:
	for player: AudioStreamPlayer3D in [step_player, door_player]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
