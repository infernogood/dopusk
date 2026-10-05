extends AudioStreamPlayer3D

func _ready() -> void:
	if stream == null:
		return
	# Loop a local copy so shared audio resources keep their import settings.
	stream = stream.duplicate() as AudioStream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	finished.connect(play)
	play()

func _exit_tree() -> void:
	stop()
	stream = null
