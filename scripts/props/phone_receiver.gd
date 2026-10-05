class_name PhoneReceiver
extends Node3D

@export var ui: OperatorUI
@export var tutorial: PhoneTutorial
@export var idle_line_sound: AudioStream
@export var hang_up_sound: AudioStream
@export var pick_up_sound: AudioStream
@export_range(-40.0, 0.0, 1.0) var idle_volume_db: float = -18.0
@export_range(-40.0, 0.0, 1.0) var hang_up_volume_db: float = -12.0
@export_range(-40.0, 0.0, 1.0) var pick_up_volume_db: float = -12.0
@export_range(0.1, 1.5, 0.05) var animation_seconds: float = 0.45
@export var lift_offset := Vector3(-0.0564, 0.2469, 0.4671)
@export var lift_rotation_degrees := Vector3(44.5, 6.4, -34.4)

var lifted: bool = false
var resting_transform: Transform3D
var motion: Tween
var line_player: AudioStreamPlayer3D
var hang_up_player: AudioStreamPlayer3D
var pick_up_player: AudioStreamPlayer3D
@onready var handset: Node3D = $Model/Handset

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	resting_transform = handset.transform
	line_player = _sound_player(idle_line_sound, idle_volume_db)
	# WAV loops are local copies so replacing the sound does not alter a shared resource.
	if idle_line_sound is AudioStreamWAV:
		var loop := idle_line_sound.duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(loop.get_length() * loop.mix_rate)
		line_player.stream = loop
	line_player.finished.connect(_update_line)
	hang_up_player = _sound_player(hang_up_sound, hang_up_volume_db)
	pick_up_player = _sound_player(pick_up_sound, pick_up_volume_db)
	if ui != null:
		ui.view_changed.connect(_on_view_changed)
	if tutorial != null:
		tutorial.changed.connect(_update_line)
		tutorial.shift.restarted.connect(reset)

func _sound_player(sound: AudioStream, volume: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.stream = sound
	player.volume_db = volume
	player.unit_size = 2.0
	player.max_distance = 10.0
	add_child(player)
	return player

func _on_view_changed(item: String) -> void:
	var selected := item == "Телефон"
	if selected == lifted:
		_update_line()
		return
	lifted = selected
	if motion != null:
		motion.kill()
	hang_up_player.stop()
	pick_up_player.stop()
	var target := resting_transform
	if lifted:
		if pick_up_player.stream != null:
			pick_up_player.play()
		target.origin += lift_offset
		target.basis = Basis.from_euler(lift_rotation_degrees * PI / 180.0) * resting_transform.basis
	motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	motion.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(handset, "transform", target, animation_seconds)
	if not lifted:
		# The impact belongs to the moment the receiver lands, not the start of its descent.
		motion.tween_callback(_play_hang_up)
	_update_line()

func _update_line() -> void:
	var dispatcher_on_line := tutorial != null and (tutorial.active() or tutorial.shift.closing_call_pending)
	if lifted and not dispatcher_on_line and line_player.stream != null:
		if not line_player.playing:
			line_player.play()
	else:
		line_player.stop()

func _play_hang_up() -> void:
	if not lifted and hang_up_player.stream != null:
		hang_up_player.play()

func reset() -> void:
	if motion != null:
		motion.kill()
	lifted = false
	handset.transform = resting_transform
	line_player.stop()
	hang_up_player.stop()
	pick_up_player.stop()

func _exit_tree() -> void:
	for player: AudioStreamPlayer3D in [line_player, hang_up_player, pick_up_player]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
