extends Node

@export var fax: FaxPrinter
@export var paper: Node3D
@export var desk_camera: DeskCamera
@export var shift: ShiftController
@export var paper_insert_sound: AudioStream
@export var clipboard_set_down_sound: AudioStream
@export var clipboard_pick_up_sound: AudioStream
@export var fax_press_sound: AudioStream
@export_range(-40.0, 0.0, 1.0) var paper_volume_db: float = -16.0
@export_range(-40.0, 0.0, 1.0) var clipboard_volume_db: float = -18.0
@export_range(-40.0, 0.0, 1.0) var clipboard_pick_up_volume_db: float = -16.0
@export_range(-40.0, 0.0, 1.0) var fax_volume_db: float = -20.0

var paper_player: AudioStreamPlayer3D
var clipboard_player: AudioStreamPlayer3D
var clipboard_pick_up_player: AudioStreamPlayer3D
var fax_player: AudioStreamPlayer3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	paper_player = _player(paper, paper_insert_sound, paper_volume_db)
	clipboard_player = _player(paper, clipboard_set_down_sound, clipboard_volume_db)
	clipboard_pick_up_player = _player(paper, clipboard_pick_up_sound, clipboard_pick_up_volume_db)
	fax_player = _player(fax, fax_press_sound, fax_volume_db)
	fax.sheet_placed.connect(_play.bind(paper_player))
	desk_camera.paper_picked_up.connect(_play.bind(clipboard_pick_up_player))
	desk_camera.paper_returned.connect(_play.bind(clipboard_player))
	shift.restarted.connect(reset)

func _player(parent: Node3D, sound: AudioStream, volume: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.stream = sound
	player.volume_db = volume
	player.unit_size = 2.0
	player.max_distance = 10.0
	parent.add_child(player)
	return player

func _play(player: AudioStreamPlayer3D) -> void:
	if not get_tree().paused and player.stream != null:
		player.play()

func play_fax_press() -> void:
	_play(fax_player)

func reset() -> void:
	for player: AudioStreamPlayer3D in [paper_player, clipboard_player, clipboard_pick_up_player, fax_player]:
		player.stop()

func _exit_tree() -> void:
	for player: AudioStreamPlayer3D in [paper_player, clipboard_player, clipboard_pick_up_player, fax_player]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
