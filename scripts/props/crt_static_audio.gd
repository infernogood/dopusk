class_name CRTStaticAudio
extends AudioStreamPlayer3D
## Звук телевизионных помех у монитора.
##
## `assets/sounds/crt_static.ogg.import` импортирован с `loop=false`, поэтому
## цикл включается в коде (`AudioStreamOggVorbis.loop = true`), иначе помехи
## замолкают через 4.56 с. Файла может не быть в чистой сборке — тогда узел
## молча выключается, а игра продолжает работать.

@export var stream_path := "res://assets/sounds/crt_static.ogg"
@export_range(-60.0, 0.0, 1.0) var menu_volume_db: float = -28.0
@export_range(-80.0, 0.0, 1.0) var silent_volume_db: float = -60.0
@export_range(0.0, 3.0, 0.05) var fade_seconds: float = 0.9

var menu_active: bool = false
var available: bool = false

var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	available = _prepare_stream()
	volume_db = silent_volume_db
	if not available:
		stop()


func _prepare_stream() -> bool:
	var resource: Variant = null
	if ResourceLoader.exists(stream_path):
		resource = load(stream_path)
	if not (resource is AudioStream):
		push_warning("CRTStaticAudio: %s не найден — помехи без звука" % stream_path)
		return false
	if resource is AudioStreamOggVorbis:
		var ogg := resource as AudioStreamOggVorbis
		ogg.loop = true
	elif resource is AudioStreamMP3:
		(resource as AudioStreamMP3).loop = true
	stream = resource as AudioStream
	unit_size = 24.0
	max_distance = 48.0
	return true


## Включает помехи (режим меню): плавный подъём громкости.
func fade_in() -> void:
	menu_active = true
	if not available:
		return
	_kill_tween()
	if not playing:
		volume_db = silent_volume_db
		play()
	if fade_seconds <= 0.0:
		volume_db = menu_volume_db
		return
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "volume_db", menu_volume_db, fade_seconds)


## Убирает помехи: плавное затухание и `stop()`.
func fade_out() -> void:
	menu_active = false
	if not available:
		return
	_kill_tween()
	if not playing:
		volume_db = silent_volume_db
		return
	if fade_seconds <= 0.0:
		volume_db = silent_volume_db
		stop()
		return
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "volume_db", silent_volume_db, fade_seconds)
	_tween.tween_callback(stop)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
