class_name RuleEvaluator
extends RefCounted

static func evaluate(request: CargoRequest, rules: CargoRules) -> PackedStringArray:
	var reasons: PackedStringArray = []
	if rules.check_type and request.expected_type != request.actual_type:
		reasons.append("Тип: заявлено «%s», прибыло «%s»." % [request.expected_type, request.actual_type])
	if rules.check_count and request.expected_count != request.actual_count:
		reasons.append("Количество: заявлено %d, прибыло %d." % [request.expected_count, request.actual_count])
	if rules.check_mass and (request.actual_mass < request.min_mass or request.actual_mass > request.max_mass):
		reasons.append("Масса: %.1f кг при допустимых %.1f–%.1f кг." % [request.actual_mass, request.min_mass, request.max_mass])
	if rules.check_floor and request.cabin_floor() != request.floor_number:
		reasons.append("Этаж: в заявке %d, на табло кабины %d." % [request.floor_number, request.cabin_floor()])
	if rules.reject_passengers and request.person_present:
		reasons.append("В грузовом лифте находится посторонний человек.")
	return reasons
