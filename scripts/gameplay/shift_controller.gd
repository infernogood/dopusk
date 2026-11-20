class_name ShiftController
extends Node

signal changed
signal notification
signal restarted

enum Phase { REQUEST, WAITING_FOR_CARGO, INSPECTION, RESOLVED, FINISHED }
@export var requests: Array[CargoRequest] = []
@export var shifts: Array[ShiftDefinition] = []
@export var rules: CargoRules
@export var elevator: ElevatorController
@export var request_from_fax: bool = false
@export var finish_with_phone: bool = false
var document_ready: bool = true
var closing_call_pending: bool = false
var passenger_present: bool = false
var phase: Phase = Phase.REQUEST
var index: int = 0
var score: int = 0
var feedback: String = ""
var decisions: Array[bool] = []
var journal: Array[DeliveryRecord] = []
var current_shift_index: int = 0
var shift_number: int:
	get: return current_definition().number if current_definition() != null else 1
var shift_count: int:
	get: return maxi(1, shifts.size())

func _ready() -> void:
	_apply_shift(0)
	document_ready = not request_from_fax
	elevator.arrived.connect(_on_arrived)
	elevator.delivery_completed.connect(_on_delivery_completed)

func current_definition() -> ShiftDefinition:
	return shifts[current_shift_index] if not shifts.is_empty() else null

func has_shift(number: int) -> bool:
	for definition: ShiftDefinition in shifts:
		if definition.number == number:
			return true
	return false

func start_shift(number: int) -> bool:
	for i in shifts.size():
		if shifts[i].number == number:
			_apply_shift(i)
			restart()
			return true
	return false

func _apply_shift(shift_index: int) -> void:
	if shifts.is_empty():
		return
	current_shift_index = shift_index
	requests = shifts[shift_index].requests.duplicate()
	rules = shifts[shift_index].rules


## Восстанавливает смену из снимка `SaveService` (`user://session.json`).
## Журнал пересобирается из записанных решений: правила детерминированы,
## поэтому вердикты восстанавливаются без хранения полных карточек заявок.
func restore_session(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	if not start_shift(int(data.get("shift_number", 1))):
		return false
	var saved_index := clampi(int(data.get("request_index", 0)), 0, requests.size())
	var saved_decisions: Array = data.get("decisions", [])
	journal.clear()
	decisions.clear()
	for i in mini(saved_index, saved_decisions.size()):
		if i >= requests.size():
			break
		var request := requests[i]
		var allow := bool(saved_decisions[i])
		var record := DeliveryRecord.new(request, allow, RuleEvaluator.evaluate(request, rules))
		record.completed = true
		journal.append(record)
		decisions.append(record.correct)
	index = saved_index
	score = int(data.get("score", 0))
	document_ready = bool(data.get("document_ready", document_ready))
	passenger_present = bool(data.get("passenger_present", false))
	closing_call_pending = bool(data.get("closing_call_pending", false))
	# Лифт после перезапуска пуст: незавершённые состояния возвращаем к вызову.
	match int(data.get("phase", int(Phase.REQUEST))):
		int(Phase.RESOLVED):
			phase = Phase.RESOLVED
		int(Phase.FINISHED):
			phase = Phase.FINISHED
		_:
			phase = Phase.REQUEST
			closing_call_pending = false
	feedback = ""
	changed.emit()
	return true

func current_request() -> CargoRequest:
	if index >= requests.size():
		return null
	return requests[index]

func request_for_decision() -> CargoRequest:
	var request := current_request()
	if request == null:
		return null
	var actual := request.duplicate(true) as CargoRequest
	actual.person_present = passenger_present
	return actual

func call_elevator() -> void:
	if phase != Phase.REQUEST or not document_ready or get_tree().paused:
		return
	phase = Phase.WAITING_FOR_CARGO
	if not elevator.dispatch():
		phase = Phase.REQUEST
	changed.emit()

func decide(allow: bool) -> void:
	if phase != Phase.INSPECTION or elevator.state != ElevatorController.State.ARRIVED or elevator.awaiting_open:
		return
	if not elevator.complete_delivery(allow):
		return
	phase = Phase.RESOLVED
	var actual := request_for_decision()
	var record := DeliveryRecord.new(actual, allow, RuleEvaluator.evaluate(actual, rules))
	journal.append(record)
	decisions.append(record.correct)
	if record.correct:
		score += 1
	feedback = (tr("Допуск принят.") if allow else tr("Отказ принят.")) + "\n" + record.route() + "."
	changed.emit()
	notification.emit()

func next_request() -> void:
	if phase != Phase.RESOLVED or elevator.state != ElevatorController.State.IDLE:
		return
	index += 1
	passenger_present = false
	document_ready = not request_from_fax or index >= requests.size()
	feedback = ""
	phase = Phase.FINISHED if index == requests.size() else Phase.REQUEST
	closing_call_pending = phase == Phase.FINISHED and finish_with_phone
	changed.emit()
	notification.emit()

func restart() -> void:
	elevator.reset()
	index = 0
	score = 0
	feedback = ""
	decisions.clear()
	journal.clear()
	phase = Phase.REQUEST
	closing_call_pending = false
	passenger_present = false
	document_ready = not request_from_fax
	restarted.emit()
	changed.emit()

func _on_arrived() -> void:
	if phase != Phase.WAITING_FOR_CARGO:
		return
	phase = Phase.INSPECTION
	changed.emit()
	notification.emit()

func _on_delivery_completed() -> void:
	if not journal.is_empty() and phase == Phase.RESOLVED:
		var record := journal.back() as DeliveryRecord
		record.completed = true
		feedback = (tr("Допуск принят.") if record.allowed else tr("Отказ принят.")) + "\n" + record.route() + "."
	changed.emit()
	notification.emit()

func error_count(allowed: bool) -> int:
	var count := 0
	for record: DeliveryRecord in journal:
		if not record.correct and record.allowed == allowed:
			count += 1
	return count

func assessment() -> String:
	if journal.is_empty():
		return tr("Нет завершённых проверок")
	var errors := error_count(true) + error_count(false)
	return tr("Без ошибок") if errors == 0 else tr("Есть нарушения допуска")
