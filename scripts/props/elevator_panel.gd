class_name ElevatorPanelController
extends Node3D

signal action_taken(action: String)
signal message(text: String)
signal button_pressed(accepted: bool)

@export var shift: ShiftController
const ACTIONS: Array[String] = ["call", "allow", "reject", "next"]
const COLORS: Array[Color] = [Color("547cba"), Color("429762"), Color("b25448"), Color("b29b56")]
var buttons: Dictionary = {}
var animations: Dictionary = {}
var panel_status: Label3D

func _ready() -> void:
	for i in ACTIONS.size():
		_build_button(i)
	panel_status = _label("", Vector3(0, 0.012, -0.20), 23, 0.00055)
	shift.changed.connect(refresh)
	refresh()

func _build_button(index: int) -> void:
	var action := ACTIONS[index]
	var center := Vector3(-0.085 if index % 2 == 0 else 0.085, 0.024, -0.10 if index < 2 else 0.10)
	var button := $Model.find_child("Button" + action.capitalize(), true, false) as MeshInstance3D
	assert(button != null, "ElevatorPanel.glb: missing button " + action)
	# Each button owns its material so highlighting does not tint the whole model.
	button.material_override = button.get_active_material(0).duplicate()
	var area := Area3D.new()
	area.name = "Action" + action.capitalize()
	area.position = center
	area.collision_layer = 2
	area.collision_mask = 0
	area.set_meta("item", "panel:" + action)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.14, 0.038, 0.125)
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	buttons[action] = button

func _label(text: String, position: Vector3, size: int, pixel_size: float, parent: Node = null) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = position
	label.rotation_degrees.x = -90
	label.font_size = size
	label.pixel_size = pixel_size
	label.no_depth_test = false
	label.outline_size = 0
	if parent == null:
		parent = self
	parent.add_child(label)
	return label

## Подписи кнопок пульта. `const` нельзя обернуть в `tr()`, поэтому — функция.
func titles() -> Array[String]:
	return [tr("ВЫЗОВ"), tr("ДОПУСК"), tr("ОТКАЗ"), tr("ДАЛЕЕ")]


func can_activate(action: String) -> bool:
	if get_tree().paused:
		return false
	match action:
		"call": return shift.document_ready and shift.phase == ShiftController.Phase.REQUEST and shift.elevator.state == ElevatorController.State.IDLE
		"allow", "reject": return shift.phase == ShiftController.Phase.INSPECTION and shift.elevator.state == ElevatorController.State.ARRIVED and not shift.elevator.awaiting_open
		"next": return shift.phase == ShiftController.Phase.RESOLVED and shift.elevator.state == ElevatorController.State.IDLE
	return false

func action_hint(action: String) -> String:
	var name: String = {"call": tr("Вызвать лифт"), "allow": tr("Допустить → получателю"), "reject": tr("Отклонить → отправителю"), "next": tr("Завершить смену") if shift.index == shift.requests.size() - 1 else tr("Следующая заявка")}.get(action, tr("Пульт"))
	if can_activate(action):
		return name + tr(" • нажмите")
	match action:
		"call": return name + (tr(" • заберите напечатанную заявку из факса") if not shift.document_ready else tr(" • вызов уже выполнен"))
		"allow", "reject": return name + tr(" • дождитесь груза и открытия дверей") if shift.phase < ShiftController.Phase.INSPECTION else name + tr(" • решение уже принято")
		"next": return name + tr(" • сначала примите решение") if shift.phase != ShiftController.Phase.RESOLVED else name + tr(" • дождитесь завершения доставки")
	return name

func activate(action: String) -> bool:
	if not can_activate(action):
		message.emit(action_hint(action))
		button_pressed.emit(false)
		return false
	_animate_press(action)
	match action:
		"call": shift.call_elevator()
		"allow": shift.decide(true)
		"reject": shift.decide(false)
		"next": shift.next_request()
	button_pressed.emit(true)
	action_taken.emit(action)
	return true

func _animate_press(action: String) -> void:
	if animations.has(action):
		(animations[action] as Tween).kill()
	var button: MeshInstance3D = buttons[action]
	button.position.y = 0.024
	var animation := create_tween()
	animation.tween_property(button, "position:y", 0.016, 0.07)
	animation.tween_property(button, "position:y", 0.024, 0.12)
	animations[action] = animation

func refresh() -> void:
	for i in ACTIONS.size():
		var button: MeshInstance3D = buttons[ACTIONS[i]]
		var material := button.material_override as StandardMaterial3D
		var active := can_activate(ACTIONS[i])
		material.albedo_color = Color.WHITE if active else Color(0.35, 0.35, 0.35)
		material.emission_enabled = active
		material.emission = COLORS[i] * 0.25
	panel_status.text = [tr("ВЫЗОВ ГОТОВ"), tr("ОЖИДАНИЕ ГРУЗА"), tr("ПРОВЕРЬТЕ ГРУЗ"), tr("ДОСТАВКА"), tr("СМЕНА ЗАКРЫТА")][shift.phase]
	if shift.phase == ShiftController.Phase.REQUEST and not shift.document_ready:
		panel_status.text = tr("ПОЛУЧИТЕ ЗАЯВКУ")
	if shift.phase == ShiftController.Phase.RESOLVED and shift.elevator.state == ElevatorController.State.IDLE:
		panel_status.text = tr("МОЖНО ПРОДОЛЖИТЬ")

func reset_animation() -> void:
	for action: String in animations:
		(animations[action] as Tween).kill()
		(buttons[action] as MeshInstance3D).position.y = 0.024
	animations.clear()
