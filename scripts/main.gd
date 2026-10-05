extends Node3D

@onready var ui: OperatorUI = $OperatorUI
@onready var interaction: InteractionController = $InteractionController
@onready var shift: ShiftController = $ShiftController

@onready var desk_camera: DeskCamera = $DeskCamera
@onready var panel: ElevatorPanelController = $ElevatorPanel

func _ready() -> void:
	interaction.selected.connect(_select_item)
	ui.view_changed.connect(_on_view_changed)
	ui.pause_requested.connect(_toggle_pause)
	ui.restart_requested.connect(_restart)
	ui.shift_requested.connect(_start_shift)
	interaction.hovered.connect(_show_hover)
	panel.message.connect(func(text: String) -> void: ui.hint.text = text)
	panel.action_taken.connect(func(action: String) -> void:
		if action == "next":
			ui.close()
	)
	panel.button_pressed.connect($SoundFeedback.play_button)
	ui.close()
	$Fax.changed.connect(panel.refresh)
	panel.refresh()

func _on_view_changed(item: String) -> void:
	desk_camera.focus(item)
	_update_interaction()

func _process(_delta: float) -> void:
	_update_interaction()

func _update_interaction() -> void:
	interaction.enabled = ui.current_item in ["", "Пульт", "Факс"] and not ui.paused and (shift.phase != ShiftController.Phase.FINISHED or shift.closing_call_pending) and not desk_camera.is_transitioning()

func _select_item(item: String) -> void:
	if shift.closing_call_pending and item != "Телефон":
		return
	if item == "Факс":
		$DeskSounds.play_fax_press()
	if item == "Факс" and $Fax.state == FaxPrinter.State.READY:
		$Fax.collect()
	elif item.begins_with("panel:"):
		if ui.current_item != "Пульт":
			ui.open_item("Пульт")
		elif not desk_camera.is_transitioning():
			panel.activate(item.trim_prefix("panel:"))
	else:
		ui.open_item(item)

func _show_hover(item: String) -> void:
	if item.begins_with("panel:"):
		ui.hint.text = panel.action_hint(item.trim_prefix("panel:")) if ui.current_item == "Пульт" else "Пульт • нажмите, чтобы приблизиться"
	elif item == "Факс":
		ui.hint.text = $Fax.guidance() if not shift.document_ready else "Факс • нажмите, чтобы осмотреть"
	elif not item.is_empty():
		ui.hint.text = item + " • нажмите, чтобы открыть"
	else:
		ui.hint.text = "Нажмите кнопку пульта • Esc — к столу" if ui.current_item == "Пульт" else ("" if ui.current_item.is_empty() else "Esc / Назад к столу — закончить осмотр")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel"):
		if ui.paused:
			_toggle_pause()
		elif not ui.current_item.is_empty():
			ui.close()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()

func _toggle_pause() -> void:
	ui.paused = not ui.paused
	get_tree().paused = ui.paused
	ui.refresh()

func _restart() -> void:
	get_tree().paused = false
	ui.paused = false
	desk_camera.reset()
	ui.current_item = ""
	shift.restart()
	ui.reset_clock()
	panel.reset_animation()

func _start_shift(number: int) -> void:
	if not shift.has_shift(number):
		return
	get_tree().paused = false
	ui.paused = false
	desk_camera.reset()
	ui.current_item = ""
	shift.start_shift(number)
	ui.reset_clock()
	panel.reset_animation()
