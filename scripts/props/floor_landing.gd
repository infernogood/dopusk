@tool
class_name FloorLanding
extends Node3D

@export var profiles: Array[FloorLandingProfile] = []
@export var preview_floor: int = 0:
	set(value):
		preview_floor = value
		if is_node_ready():
			show_floor(value)
var shift: ShiftController
var selected_floor: int = 0
var selected_profile: FloorLandingProfile

func _ready() -> void:
	show_floor(preview_floor)

func bind_shift(controller: ShiftController) -> void:
	shift = controller
	shift.elevator.changed.connect(_on_elevator_changed)
	shift.restarted.connect(func() -> void: show_floor(preview_floor))

func _on_elevator_changed() -> void:
	var lift := shift.elevator
	# ARRIVED is emitted while the doors are still closed, before open_doors().
	if lift.state == ElevatorController.State.ARRIVED and lift.awaiting_open:
		var request := shift.current_request()
		if request != null:
			show_floor(request.cabin_floor())

func show_floor(floor_number: int) -> bool:
	if shift != null and shift.elevator.doors != null and not shift.elevator.doors.are_closed():
		return false
	var profile: FloorLandingProfile
	for entry: FloorLandingProfile in profiles:
		if entry.floor_number == floor_number:
			profile = entry
			break
	if profile == null:
		return false
	selected_floor = floor_number
	selected_profile = profile
	$Floor.material_override = profile.floor_material
	var wall_material := StandardMaterial3D.new()
	wall_material.albedo_color = profile.wall_color
	wall_material.roughness = 0.95
	for wall: MeshInstance3D in [$BackWall, $LeftWall, $RightWall, $Ceiling]:
		wall.material_override = wall_material
	$LandingLight.light_color = profile.light_color
	$LandingLight.light_energy = profile.light_energy
	var diffuser := StandardMaterial3D.new()
	diffuser.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	diffuser.albedo_color = profile.light_color
	$CeilingLamp.material_override = diffuser
	return true
