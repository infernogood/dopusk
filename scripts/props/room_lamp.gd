extends Node3D

@export var sway_enabled: bool = true
@export_range(0.0, 5.0, 0.1) var sway_degrees: float = 1.5
@export_range(2.0, 30.0, 0.5) var sway_period_seconds: float = 8.0

var resting_rotation: Vector3
var elapsed: float = 0.0

@onready var model: Node3D = $Model

func _ready() -> void:
	resting_rotation = model.rotation

func _process(delta: float) -> void:
	if not sway_enabled:
		model.rotation = resting_rotation
		return
	elapsed = fmod(elapsed + delta, maxf(sway_period_seconds, 0.1))
	# Keep DeskLight fixed so its shadow map does not move across the table.
	model.rotation = resting_rotation + Vector3(0, 0, deg_to_rad(sway_degrees) * sin(TAU * elapsed / maxf(sway_period_seconds, 0.1)))
