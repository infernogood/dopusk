class_name CargoRules
extends Resource

@export var check_type: bool = true
@export var check_count: bool = true
@export var check_mass: bool = true
@export var check_floor: bool = false
@export var reject_passengers: bool = false

func description() -> String:
	var lines: PackedStringArray = []
	if check_type:
		lines.append("• Тип груза должен совпадать с заявкой.")
	if check_count:
		lines.append("• Количество мест должно совпадать.")
	if check_mass:
		lines.append("• Масса должна попадать в диапазон, включая границы.")
	if check_floor:
		lines.append("• Этаж в кабине должен совпадать с заявкой.")
	if reject_passengers:
		lines.append("• Людей в грузовом лифте быть не должно.")
	return "\n".join(lines)
