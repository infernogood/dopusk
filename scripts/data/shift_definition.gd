class_name ShiftDefinition
extends Resource

@export var number: int = 1
@export var requests: Array[CargoRequest] = []
@export var rules: CargoRules
@export var intro: Array[String] = []
@export_range(0, 23) var start_hour: int = 23
@export_range(0, 59) var start_minute: int = 0
