class_name CargoRules
extends Resource

@export var check_type: bool = true
@export var check_count: bool = true
@export var check_mass: bool = true

func description() -> String:
	var lines: PackedStringArray = []
	if check_type:
		lines.append("• Тип груза должен совпадать с заявкой.")
	if check_count:
		lines.append("• Количество мест должно совпадать.")
	if check_mass:
		lines.append("• Масса должна попадать в диапазон, включая границы.")
	return "\n".join(lines)
