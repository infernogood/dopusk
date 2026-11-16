class_name CabinPanelDisplay
extends Node3D

const FLOORS: Array[int] = [5, 6, 3, 4, 1, 2, -1, 0]
var shift: ShiftController
var buttons: Dictionary = {}
var indicator: Label3D
var selected_floor: int = 0

func _ready() -> void:
	for i in FLOORS.size():
		var floor_number := FLOORS[i]
		var button := $Model.find_child("FloorButton" + str(floor_number), true, false) as MeshInstance3D
		assert(button != null)
		var material := button.get_active_material(0).duplicate() as StandardMaterial3D
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		button.material_override = material
		buttons[floor_number] = button
		_label(str(floor_number), Vector3(-0.064 if i % 2 == 0 else 0.064, 0.125 - (i / 2) * 0.12, 0.042), 25, 0.001)
	indicator = _label("—", Vector3(0, 0.345, 0.035), 50, 0.0018)
	indicator.modulate = Color("ff573e")
	refresh()

func _label(text: String, position: Vector3, size: int, pixel_size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = position
	label.font_size = size
	label.pixel_size = pixel_size
	label.outline_size = 0
	label.modulate = Color("ece4ca")
	add_child(label)
	return label

func bind_shift(controller: ShiftController) -> void:
	shift = controller
	shift.changed.connect(refresh)
	shift.elevator.changed.connect(refresh)
	refresh()

func refresh() -> void:
	var active := shift != null and shift.current_request() != null and shift.phase != ShiftController.Phase.REQUEST
	selected_floor = shift.current_request().cabin_floor() if active else 0
	for floor_number: int in buttons:
		var material := (buttons[floor_number] as MeshInstance3D).material_override as StandardMaterial3D
		var lit := active and selected_floor == floor_number
		material.albedo_color = Color("ffbf65") if lit else Color("727b74")
		material.emission_enabled = lit
		material.emission = Color("ff8b35") if lit else Color.BLACK
	if not active:
		indicator.text = "—"
		return
	var movement := ""
	if shift.elevator.state == ElevatorController.State.MOVING:
		movement = "↑" if selected_floor >= 0 else "↓"
	elif shift.elevator.state == ElevatorController.State.DELIVERING:
		movement = "↑" if shift.elevator.destination == ElevatorController.Destination.RECEIVER else "↓"
	indicator.text = (movement + "\n" if not movement.is_empty() else "") + str(selected_floor)
