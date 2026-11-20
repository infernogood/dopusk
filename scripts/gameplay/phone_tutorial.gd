class_name PhoneTutorial
extends Node

signal changed

@export var shift: ShiftController
@export var ui: OperatorUI
@export var phone: Node3D
@export var enabled: bool = true
@export var ring_sound: AudioStream
@export var ring_volume_db: float = -18.0
var fax: FaxPrinter
var closing_answered: bool = false
var answered: bool = false
var intro_complete: bool = false
var skipped: bool = false
var page: int = 0
var paper_seen: bool = false
var monitor_seen: bool = false
var ring: AudioStreamPlayer3D
var ring_timer: Timer

## Ключи перевода: INTRO хранится по-русски (const), tr() применяется в phone_text().
const INTRO: Array[String] = [
	"Оператор: Алло?.. Слышно меня? Привет. Я с предыдущей смены, попросили тебя немного ввести в курс дела. Тут всё довольно просто, если не торопиться. Как закончим разговор, факс напечатает первую заявку. В ней будет написано, что везут, сколько мест и какая масса разрешена.",
	"Оператор: Нажми на факс — переложишь лист на держатель. Прочитай его, потом на пульте нажми «Вызвать лифт». Когда он приедет, дождись открытия дверей и посмотри на телевизор. На ящиках сверху есть знаки груза. Сравни их со знаком в заявке: они должны совпадать на всех ящиках. Потом посчитай ящики и проверь весы. Телевизор старый, но знаки разглядеть можно.",
	"Оператор: Тут главное — не додумывать за отправителя. Груз, количество и масса должны совпадать с заявкой. Если написано от сорока до пятидесяти килограммов, то ровно сорок или пятьдесят тоже можно. Всё сходится — жми «Допустить». Хоть что-то не так — «Отклонить». Даже если разница кажется пустяковой.",
	"Оператор: После допуска лифт отвезёт груз получателю, после отказа — вернёт отправителю. Дождись, пока он закончит, и нажми «Следующая заявка». В конце смены выдадут разбор. Лучше проверяй сразу: я тоже поначалу думал, что всё запомню. Ладно, давай начнём. Первую доставку пройдём вместе, я пока останусь на линии."
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ui.tutorial = self
	changed.connect(ui.refresh)
	shift.changed.connect(_on_shift_changed)
	shift.restarted.connect(reset)
	ring = AudioStreamPlayer3D.new()
	ring.process_mode = Node.PROCESS_MODE_PAUSABLE
	phone.add_child(ring)
	ring.volume_db = ring_volume_db
	ring.unit_size = 2.0
	ring.max_distance = 10.0
	ring.stream = ring_sound if ring_sound != null else _ring_stream()
	ring_timer = Timer.new()
	ring_timer.wait_time = 3.0
	ring_timer.timeout.connect(_play_ring)
	add_child(ring_timer)
	reset()

func active() -> bool:
	return enabled and not skipped and shift.index == 0 and shift.phase != ShiftController.Phase.FINISHED and (shift.shift_number == 1 or not intro_complete)

func intro_lines() -> Array[String]:
	var definition := shift.current_definition()
	return definition.intro if definition != null and not definition.intro.is_empty() else INTRO

func ringing() -> bool:
	return (shift.closing_call_pending and not closing_answered) or (active() and not answered)

func reset() -> void:
	closing_answered = false
	answered = false
	intro_complete = false
	skipped = false
	page = 0
	paper_seen = false
	monitor_seen = false
	_update_ring()
	changed.emit()

func visit(item: String) -> void:
	if item == "Телефон" and shift.closing_call_pending:
		closing_answered = true
		_update_ring()
	if not active():
		return
	if item == "Телефон" and not answered:
		answered = true
		_update_ring()
	elif item == "Заявка":
		paper_seen = true
	elif item == "Монитор" and shift.phase == ShiftController.Phase.INSPECTION:
		monitor_seen = true

func advance() -> void:
	if not active() or not answered or intro_complete:
		return
	if page < intro_lines().size() - 1:
		page += 1
	else:
		intro_complete = true
	changed.emit()
	if intro_complete:
		ui.close()

func skip() -> void:
	skipped = true
	_update_ring()
	changed.emit()
	ui.close()

func phone_text() -> String:
	if shift.closing_call_pending:
		return tr("Диспетчер: На сегодня всё. Последняя доставка завершена, можете заканчивать смену. Разбор заявок уже подготовлен.")
	if not active():
		return tr("Линия свободна. Инструктаж завершён. Управление лифтом — на отдельном пульте.")
	if not intro_complete:
		return tr(intro_lines()[page])
	return tr("Диспетчер: ") + guidance()

func guidance() -> String:
	if shift.closing_call_pending:
		return tr("Диспетчер на линии • Завершите разговор, чтобы открыть итог смены.") if closing_answered else tr("ВХОДЯЩИЙ ЗВОНОК • Диспетчер завершает смену. Нажмите на телефон.")
	if not active():
		return ""
	if not answered:
		return tr("ВХОДЯЩИЙ ЗВОНОК • Нажмите на телефон: диспетчер объяснит работу.")
	if not intro_complete:
		return tr("Инструктаж диспетчера • Откройте телефон, чтобы продолжить разговор.")
	match shift.phase:
		ShiftController.Phase.REQUEST:
			if fax != null and not shift.document_ready:
				return fax.guidance()
			return tr("Откройте заявку на столе и прочитайте груз, количество и диапазон массы.") if not paper_seen else tr("На пульте нажмите «Вызвать лифт».")
		ShiftController.Phase.WAITING_FOR_CARGO:
			return tr("Лифт едет. Дождитесь прибытия и полного открытия дверей.")
		ShiftController.Phase.INSPECTION:
			if shift.elevator.awaiting_open:
				return tr("Двери открываются. Дождитесь полного открытия.")
			return tr("Откройте телевизор: сравните знаки на ящиках со знаком в заявке, посчитайте ящики и проверьте массу.") if not monitor_seen else tr("Сверьте все три условия. На пульте выберите «Допустить» или «Отклонить».")
		ShiftController.Phase.RESOLVED:
			return tr("Дождитесь завершения доставки или возврата.") if shift.elevator.state != ElevatorController.State.IDLE else tr("Первая проверка завершена. Нажмите «Следующая заявка»; дальше работайте самостоятельно.")
	return ""

func finish_call() -> void:
	if not shift.closing_call_pending or not closing_answered or get_tree().paused:
		return
	shift.closing_call_pending = false
	_update_ring()
	ui.current_item = ""
	shift.changed.emit()

func _on_shift_changed() -> void:
	_update_ring()
	changed.emit()

func _update_ring() -> void:
	if ringing():
		ring_timer.start()
		_play_ring()
	else:
		ring_timer.stop()
		ring.stop()

func _play_ring() -> void:
	if ringing():
		ring.play()

func _ring_stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := int(stream.mix_rate * 1.2)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / stream.mix_rate
		# Two short bursts with a quiet gap; fades avoid clicks at the edges.
		var local := fmod(t, 0.6)
		var envelope := sin(PI * local / 0.4) if local < 0.4 else 0.0
		var wave := (sin(TAU * 440.0 * t) + sin(TAU * 480.0 * t)) * 0.5
		bytes.encode_s16(i * 2, int(wave * envelope * 12000.0))
	stream.data = bytes
	return stream

func _exit_tree() -> void:
	if is_instance_valid(ring):
		ring.stop()
		ring.stream = null
