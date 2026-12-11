class_name CargoRequest
extends Resource

enum OfficeEvent { NONE, DOOR_VISITOR, STRANGE_FAX }

## Данные заявки: sender/type — русские ключи, на экран идут через tr(...) (бланк, HUD, отчёт).
@export var request_id: String = "001"
@export var sender: String = "Склад"
@export var floor_number: int = 1
@export var expected_type: String = "Оборудование"
@export var expected_count: int = 2
@export var min_mass: float = 30.0
@export var max_mass: float = 40.0
@export var actual_type: String = "Оборудование"
@export var actual_count: int = 2
@export var actual_mass: float = 36.0
@export var displayed_floor: int = -99
@export var person_present: bool = false
@export var flickering_light: bool = false
@export var office_event: OfficeEvent = OfficeEvent.NONE

func cabin_floor() -> int:
	return floor_number if displayed_floor == -99 else displayed_floor
