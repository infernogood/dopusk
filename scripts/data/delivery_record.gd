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
		return "Верный допуск" if allowed else "Верный отказ"
	return "Ошибочный допуск" if allowed else "Ошибочный отказ"

func route() -> String:
	if completed:
		return "Доставлен получателю" if allowed else "Возвращён отправителю"
	return "Направлен получателю" if allowed else "Возвращается отправителю"

func explanation() -> String:
	if reasons.is_empty():
		return "Груз соответствует правилам." if allowed else "Груз соответствует правилам: его следовало допустить."
	return "\n".join(reasons) + ("\nГруз следовало отклонить." if allowed else "\nОтказ обоснован.")
