class_name RuleEvaluator
extends RefCounted

static func evaluate(request: CargoRequest, rules: CargoRules) -> PackedStringArray:
	var reasons: PackedStringArray = []
	if rules.check_type and request.expected_type != request.actual_type:
		reasons.append(_t("Тип: заявлено «%s», прибыло «%s».") % [_t(request.expected_type), _t(request.actual_type)])
	if rules.check_count and request.expected_count != request.actual_count:
		reasons.append(_t("Количество: заявлено %d, прибыло %d.") % [request.expected_count, request.actual_count])
	if rules.check_mass and (request.actual_mass < request.min_mass or request.actual_mass > request.max_mass):
		reasons.append(_t("Масса: %.1f кг при допустимых %.1f–%.1f кг.") % [request.actual_mass, request.min_mass, request.max_mass])
	if rules.check_floor and request.cabin_floor() != request.floor_number:
		reasons.append(_t("Этаж: в заявке %d, на табло кабины %d.") % [request.floor_number, request.cabin_floor()])
	if rules.reject_passengers and request.person_present:
		reasons.append(_t("В грузовом лифте находится посторонний человек."))
	return reasons


## `evaluate()` статическая, поэтому translation-API берётся у синглтона.
## Именем `_t` переводятся и шаблоны, и идентификаторы грузов (только для показа).
static func _t(text: String) -> String:
	return TranslationServer.translate(text)
