class_name ShiftMusic
extends Node

@export var shift: ShiftController
@export var ambient_loop: AudioStream
@export var end_shift_track: AudioStream
@export_range(1, 8) var start_request: int = 5
@export_range(-40.0, 0.0) var loop_volume_db: float = -24.0
@export_range(-40.0, 0.0) var volume_db: float = -18.0
@export_range(0.0, 10.0) var fade_seconds: float = 3.0
var player: AudioStreamPlayer
var loop_player: AudioStreamPlayer
var fade: Tween
var started: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	player = AudioStreamPlayer.new()
	player.name = "EndShiftPlayer"
	add_child(player)
	player.finished.connect(func() -> void:
		if started and player.stream != null:
			player.play()
	)
	loop_player = AudioStreamPlayer.new()
	loop_player.name = "AmbientLoopPlayer"
	add_child(loop_player)
	loop_player.finished.connect(func() -> void:
		if not started and loop_player.stream != null:
			loop_player.play()
	)
	shift.restarted.connect(reset)
	shift.changed.connect(_on_shift_changed)
	_start_loop()
	_on_shift_changed()

func _start_loop() -> void:
	if ambient_loop == null:
		return
	loop_player.stream = _looping_stream(ambient_loop)
	loop_player.volume_db = loop_volume_db
	loop_player.play()

func _looping_stream(source: AudioStream) -> AudioStream:
	var stream := source.duplicate() as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
		(stream as AudioStreamOggVorbis).loop_offset = 0.0
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
		(stream as AudioStreamMP3).loop_offset = 0.0
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(source.get_length() * wav.mix_rate)
	return stream

func _on_shift_changed() -> void:
	if started or end_shift_track == null or shift.requests.is_empty():
		return
	if shift.index + 1 < start_request:
		return
	started = true
	player.stream = _looping_stream(end_shift_track)
	player.volume_db = -60.0 if fade_seconds > 0.0 else volume_db
	player.play()
	if fade_seconds > 0.0:
		fade = create_tween().set_parallel(true)
		fade.tween_property(player, "volume_db", volume_db, fade_seconds)
		fade.tween_property(loop_player, "volume_db", -60.0, fade_seconds)
		fade.chain().tween_callback(_stop_loop)
	else:
		_stop_loop()

func _stop_loop() -> void:
	loop_player.stop()
	loop_player.stream = null

func reset() -> void:
	if fade != null:
		fade.kill()
		fade = null
	player.stop()
	player.stream = null
	_stop_loop()
	started = false
	_start_loop()

func _exit_tree() -> void:
	if fade != null:
		fade.kill()
	if is_instance_valid(player):
		player.stop()
		player.stream = null
	if is_instance_valid(loop_player):
		_stop_loop()
