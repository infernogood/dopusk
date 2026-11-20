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
		lines.append(tr("• Тип груза должен совпадать с заявкой."))
	if check_count:
		lines.append(tr("• Количество мест должно совпадать."))
	if check_mass:
		lines.append(tr("• Масса должна попадать в диапазон, включая границы."))
	if check_floor:
		lines.append(tr("• Этаж в кабине должен совпадать с заявкой."))
	if reject_passengers:
		lines.append(tr("• Людей в грузовом лифте быть не должно."))
	return "\n".join(lines)
