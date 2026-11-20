class_name DeliveryRecord
extends RefCounted

# Independent snapshot: later request edits cannot rewrite the shift journal.
var request: CargoRequest
var allowed: bool
var correct: bool
var reasons: PackedStringArray
var completed: bool = false

func _init(source: CargoRequest, allow: bool, violations: PackedStringArray) -> void:
	request = source.duplicate(true) as CargoRequest
	allowed = allow
	reasons = violations.duplicate()
	correct = allowed == reasons.is_empty()

func outcome() -> String:
	if correct:
		return tr("Верный допуск") if allowed else tr("Верный отказ")
	return tr("Ошибочный допуск") if allowed else tr("Ошибочный отказ")

func route() -> String:
	if completed:
		return tr("Доставлен получателю") if allowed else tr("Возвращён отправителю")
	return tr("Направлен получателю") if allowed else tr("Возвращается отправителю")

func explanation() -> String:
	if reasons.is_empty():
		return tr("Груз соответствует правилам.") if allowed else tr("Груз соответствует правилам: его следовало допустить.")
	return "\n".join(reasons) + (tr("\nГруз следовало отклонить.") if allowed else tr("\nОтказ обоснован."))
