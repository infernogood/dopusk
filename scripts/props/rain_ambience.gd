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
	finished.connect(play)
	play()

func _exit_tree() -> void:
	stop()
	stream = null
