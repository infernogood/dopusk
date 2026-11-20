extends Node3D

@onready var ui: OperatorUI = $OperatorUI
@onready var interaction: InteractionController = $InteractionController
@onready var shift: ShiftController = $ShiftController

@onready var desk_camera: DeskCamera = $DeskCamera
@onready var panel: ElevatorPanelController = $ElevatorPanel
@onready var menu_mode: MenuMode = $MenuMode
## Автозагрузка SaveService ищется по пути: идентификатор автозагрузки недоступен
## на этапе компиляции в режиме `--script`, поэтому ссылка разрешается в рантайме.
var save_service: Node
## Начальное состояние «фокуса нет»: FOCUS_OUT до первого FOCUS_IN (окно создано
## фоновым) не должен ставить игру на паузу.
var has_focus: bool = false

func _ready() -> void:
	save_service = get_node_or_null("/root/SaveService")
	interaction.selected.connect(_select_item)
	ui.view_changed.connect(_on_view_changed)
	ui.pause_requested.connect(_toggle_pause)
	ui.restart_requested.connect(_restart)
	ui.menu_requested.connect(_return_to_menu)
	ui.shift_requested.connect(_start_shift)
	interaction.hovered.connect(_show_hover)
	panel.message.connect(func(text: String) -> void: ui.hint.text = text)
	panel.action_taken.connect(func(action: String) -> void:
		if action == "next":
			ui.close()
	)
	panel.button_pressed.connect($SoundFeedback.play_button)
	ui.close()
	# В --headless меню не создаётся: тесты сразу работают в режиме PLAY.
	if DisplayServer.get_name() != "headless":
		menu_mode.enter()
	$Fax.changed.connect(panel.refresh)
	panel.refresh()
	# Смена языка/шрифта обязана догнать 3D-поверхности: бланк заявки и эфир CRT
	# рисуют текст в текстуру один раз и сами о локали не узнают.
	var settings := get_node_or_null("/root/UiSettings")
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(_relocalize)


## Перерисовывает всё, что кэширует текст: заявку на столе, эфир CRT, статус пульта.
func _relocalize() -> void:
	var paper := get_node_or_null("RequestPaperDisplay") as RequestPaperDisplay
	if paper != null:
		# force: заявка та же, но подписи бланка должны перерисоваться на новом языке.
		paper.refresh(true)
	var crt := get_node_or_null("CRTDisplay") as CRTDisplay
	if crt != null:
		crt.refresh()
	if panel != null:
		panel.refresh()

func _notification(what: int) -> void:
	# Сворачивание приложения и потеря фокуса: пауза, тишина и автосохранение.
	# На Linux/Wayland приходит FOCUS_OUT, на мобильных ОС — APPLICATION_PAUSED.
	if not is_node_ready() or ui == null or shift == null:
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not has_focus:
				return
			has_focus = false
			_suspend()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			has_focus = true
			_resume()

func _suspend() -> void:
	_set_audio_muted(true)
	_save_session()
	if ui.paused:
		return
	ui.paused = true
	get_tree().paused = true
	ui.refresh()

func _resume() -> void:
	_set_audio_muted(false)
	# Игру не размораживаем: игрок сам нажмёт «Продолжить» в окне паузы.
	ui.refresh()

func _set_audio_muted(muted: bool) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, muted)

func _save_session() -> void:
	if save_service != null and save_service.has_method("save_session"):
		save_service.save_session(shift)

func _clear_session() -> void:
	if save_service != null and save_service.has_method("clear_session"):
		save_service.clear_session()

func _on_view_changed(item: String) -> void:
	desk_camera.focus(item)
	_update_interaction()

func _process(_delta: float) -> void:
	_update_interaction()

func _update_interaction() -> void:
	interaction.enabled = not menu_mode.blocks_interaction() and ui.current_item in ["", "Пульт", "Факс"] and not ui.paused and (shift.phase != ShiftController.Phase.FINISHED or shift.closing_call_pending) and not desk_camera.is_transitioning()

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
		ui.hint.text = panel.action_hint(item.trim_prefix("panel:")) if ui.current_item == "Пульт" else tr("Пульт • нажмите, чтобы приблизиться")
	elif item == "Факс":
		ui.hint.text = $Fax.guidance() if not shift.document_ready else tr("Факс • нажмите, чтобы осмотреть")
	elif not item.is_empty():
		ui.hint.text = tr(item) + tr(" • нажмите, чтобы открыть")
	else:
		var touch_ui := DisplayServer.is_touchscreen_available()
		if ui.current_item == "Пульт":
			ui.hint.text = tr("Нажмите кнопку пульта • Назад к столу") if touch_ui else tr("Нажмите кнопку пульта • Esc — к столу")
		elif ui.current_item.is_empty():
			ui.hint.text = ""
		else:
			ui.hint.text = tr("Назад к столу — закончить осмотр") if touch_ui else tr("Esc / Назад к столу — закончить осмотр")

func _input(event: InputEvent) -> void:
	if menu_mode.blocks_interaction():
		return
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
	if menu_mode.blocks_interaction():
		return
	ui.paused = not ui.paused
	get_tree().paused = ui.paused
	if ui.paused:
		_save_session()
	ui.refresh()

func _restart() -> void:
	get_tree().paused = false
	ui.paused = false
	desk_camera.reset()
	ui.current_item = ""
	shift.restart()
	panel.reset_animation()
	_clear_session()


## Возврат из паузы в главное меню: сессия сохраняется, игра размораживается.
func _return_to_menu() -> void:
	_save_session()
	get_tree().paused = false
	ui.paused = false
	ui.close()
	menu_mode.enter()

func _start_shift(number: int) -> void:
	if not shift.has_shift(number):
		return
	get_tree().paused = false
	ui.paused = false
	desk_camera.reset()
	ui.current_item = ""
	shift.start_shift(number)
	panel.reset_animation()
	_clear_session()
