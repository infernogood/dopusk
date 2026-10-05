class_name ElevatorAnomalies
extends Node

@export var shift: ShiftController
@export var display: CRTDisplay
@export var ui: OperatorUI
@export var person_scene: PackedScene
@export var person_position := Vector3(-0.10, 0.015, 0.55)
@export var person_rotation_degrees := Vector3(0, 90, 0)
@export_range(1.0, 2.0) var person_height: float = 1.7
@export_range(0.5, 6.0) var flicker_seconds: float = 3.0
var person: Node3D
var light: OmniLight3D
var environment: Environment
var normal_energy: float
var normal_ambient: float
var tracked_request: CargoRequest
var flicker_started: bool = false
var flicker_remaining: float = 0.0
var flicker_elapsed: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	light = display.cabin.get_node("CabinLight")
	var world := display.cabin.get_node("WorldEnvironment") as WorldEnvironment
	world.environment = world.environment.duplicate() as Environment
	environment = world.environment
	normal_energy = light.light_energy
	normal_ambient = environment.ambient_light_energy
	person = Node3D.new()
	person.name = "UnexpectedPassenger"
	display.cabin.add_child(person)
	person.position = person_position
	person.rotation_degrees = person_rotation_degrees
	var model := person_scene.instantiate() as Node3D
	person.add_child(model)
	var bounds := display._model_bounds(model)
	var factor := person_height / bounds.size.y
	model.scale *= factor
	model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.get_active_material(0).duplicate() as StandardMaterial3D
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mesh.material_override = material
	shift.changed.connect(refresh)
	shift.elevator.changed.connect(refresh)
	shift.restarted.connect(reset)
	reset()
	refresh()

func refresh() -> void:
	var request := shift.current_request()
	if request != tracked_request:
		tracked_request = request
		flicker_started = false
		_restore_light()
	person.visible = request != null and request.person_present and display.cargo.visible
	if shift.phase != ShiftController.Phase.INSPECTION:
		_restore_light()

func _process(delta: float) -> void:
	if tracked_request != null and tracked_request.flickering_light and not flicker_started and shift.phase == ShiftController.Phase.INSPECTION and ui.current_item == "Монитор":
		flicker_started = true
		flicker_remaining = flicker_seconds
		flicker_elapsed = 0.0
	if flicker_remaining <= 0.0:
		return
	flicker_remaining = maxf(0.0, flicker_remaining - delta)
	flicker_elapsed += delta
	if flicker_remaining == 0.0:
		_restore_light()
		return
	var levels := [0.08, 0.9, 0.2, 1.0, 0.03, 0.65, 1.0]
	var level: float = levels[int(flicker_elapsed / 0.13) % levels.size()]
	light.light_energy = normal_energy * level
	environment.ambient_light_energy = normal_ambient * maxf(0.12, level)
	display.feed_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _restore_light() -> void:
	flicker_remaining = 0.0
	flicker_elapsed = 0.0
	light.light_energy = normal_energy
	environment.ambient_light_energy = normal_ambient

func reset() -> void:
	tracked_request = null
	flicker_started = false
	person.visible = false
	_restore_light()
