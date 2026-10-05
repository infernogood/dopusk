extends Node

@export var shift: ShiftController
@export var elevator: ElevatorController
@export var button_sound: AudioStream
@export_range(-40.0, 0.0, 1.0) var button_volume_db: float = -18.0
var bell: AudioStreamPlayer
var completed: AudioStreamPlayer
var motor: AudioStreamPlayer
var click: AudioStreamPlayer
var blocked: AudioStreamPlayer

func _ready() -> void:
	bell = AudioStreamPlayer.new()
	bell.stream = _tone(660.0, 0.18, false)
	bell.volume_db = -20
	add_child(bell)
	motor = AudioStreamPlayer.new()
	motor.stream = _tone(65.0, 1.0, true)
	motor.volume_db = -30
	add_child(motor)
	click = AudioStreamPlayer.new()
	click.stream = button_sound if button_sound != null else _tone(880.0, 0.06, false)
	click.volume_db = button_volume_db
	add_child(click)
	blocked = AudioStreamPlayer.new()
	blocked.stream = _tone(160.0, 0.10, false)
	blocked.volume_db = -22
	add_child(blocked)
	completed = AudioStreamPlayer.new()
	completed.stream = _tone(520.0, 0.25, false)
	completed.volume_db = -20
	add_child(completed)
	shift.notification.connect(_notify)
	elevator.changed.connect(_update_motor)
	shift.restarted.connect(_stop_sounds)

func _update_motor() -> void:
	if elevator.state == ElevatorController.State.MOVING or elevator.state == ElevatorController.State.DELIVERING:
		motor.play()
	else:
		motor.stop()

func _tone(frequency: float, duration: float, looping: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := int(duration * stream.mix_rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var envelope := 1.0 if looping else sin(PI * float(i) / count)
		var sample := int(sin(TAU * frequency * i / stream.mix_rate) * envelope * 16000)
		bytes.encode_s16(i * 2, sample)
	stream.data = bytes
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream

func play_button(accepted: bool) -> void:
	if click == null:
		return
	click.play()
	if not accepted:
		blocked.play()

func _stop_sounds() -> void:
	for player: AudioStreamPlayer in [bell, motor, click, blocked, completed]:
		player.stop()

func _notify() -> void:
	if shift.phase == ShiftController.Phase.INSPECTION:
		bell.play()
	elif shift.phase == ShiftController.Phase.RESOLVED and elevator.state == ElevatorController.State.IDLE:
		completed.play()

func _exit_tree() -> void:
	for player: AudioStreamPlayer in [bell, motor, click, blocked, completed]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
