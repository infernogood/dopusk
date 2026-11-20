class_name MenuMode
extends Node
## Переключатель режимов MENU / PLAY.
##
## MENU: камера на позе референса, ручное вращение и клики по 3D заблокированы,
## HUD игры скрыт, на CRT — помехи со звуком, поверх сцены главное меню.
## PLAY: рабочая поза камеры, эфир лифта, звук помех убран, HUD виден.
##
## В `--headless` меню не создаётся вовсе (`main.gd` не вызывает `enter()`),
## поэтому 30 существующих автотестов работают без правок своих сценариев.

enum Mode { MENU, PLAY }

signal mode_changed(mode: int)

const MENU_SCENE_PATH := "res://scenes/main_menu.tscn"

@export var menu_scene: PackedScene
@export_range(0.2, 1.2, 0.05) var fade_seconds: float = 0.45

var mode: int = Mode.PLAY
var menu: MainMenu
var crt: CRTDisplay
var desk_camera: DeskCamera
var interaction: InteractionController
var ui: OperatorUI
var shift: ShiftController
var panel: ElevatorPanelController
var save_service: Node

var _busy: bool = false

## Освещение сцены: в меню оно чуть выше, чем в игре, — иначе кадр читается
## как чёрное пятно, а рабочий полумрак смены остаётся нетронутым.
const MENU_AMBIENT := 0.36
var _environment: Environment
var _game_ambient: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main := get_parent()
	crt = main.get_node_or_null("CRTDisplay") as CRTDisplay
	desk_camera = main.get_node_or_null("DeskCamera") as DeskCamera
	interaction = main.get_node_or_null("InteractionController") as InteractionController
	ui = main.get_node_or_null("OperatorUI") as OperatorUI
	shift = main.get_node_or_null("ShiftController") as ShiftController
	panel = main.get_node_or_null("ElevatorPanel") as ElevatorPanelController
	save_service = get_node_or_null("/root/SaveService")
	var world := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null:
		_environment = world.environment
		if _environment != null:
			_game_ambient = _environment.ambient_light_energy


## Меню не создаётся, когда окна нет (автотесты, сборка ресурсов).
func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## true, пока меню владеет сценой: клики по 3D и пауза заблокированы.
func blocks_interaction() -> bool:
	return mode == Mode.MENU


## Вход в режим MENU (старт приложения, возврат из паузы).
func enter() -> void:
	if mode == Mode.MENU or _busy:
		return
	_ensure_menu()
	get_tree().paused = false
	mode = Mode.MENU
	if ui != null:
		ui.paused = false
		ui.close()
		ui.visible = false
	if interaction != null:
		interaction.enabled = false
	if desk_camera != null:
		desk_camera.enter_menu()
	if _environment != null:
		_environment.ambient_light_energy = maxf(_game_ambient, MENU_AMBIENT)
	if crt != null:
		crt.set_menu_mode(true)
	if menu != null:
		menu.show_menu()
	mode_changed.emit(mode)


## «Начать игру»: гасим меню, камера едет в рабочую позу, CRT — в эфир.
## `continue_saved` = true — восстанавливаем сохранённую смену.
func start_game(continue_saved: bool = false) -> void:
	if mode == Mode.PLAY or _busy:
		return
	_busy = true
	if interaction != null:
		interaction.enabled = false
	if desk_camera != null:
		desk_camera.begin_work(fade_seconds)
	if menu != null:
		await menu.fade_out(fade_seconds)
		menu.hide_menu()
	if _environment != null and _game_ambient >= 0.0:
		_environment.ambient_light_energy = _game_ambient
	if crt != null:
		crt.set_menu_mode(false)
	mode = Mode.PLAY
	if ui != null:
		ui.visible = true
	if desk_camera != null:
		desk_camera.set_input_locked(false)
	var restored := continue_saved and _restore_session()
	if not restored and ui != null:
		ui.shift_requested.emit(1)
	_busy = false
	mode_changed.emit(mode)


## Возврат в меню из паузы: сессия уже сохранена вызывающей стороной.
func return_to_menu() -> void:
	enter()


func _ensure_menu() -> void:
	if menu != null or is_headless():
		return
	var packed := menu_scene
	if packed == null and ResourceLoader.exists(MENU_SCENE_PATH):
		packed = load(MENU_SCENE_PATH) as PackedScene
	if packed == null:
		push_warning("MenuMode: res://scenes/main_menu.tscn не найден — меню без интерфейса")
		return
	var instance := packed.instantiate()
	if not (instance is MainMenu):
		push_warning("MenuMode: сцена меню должна быть MainMenu")
		instance.queue_free()
		return
	menu = instance as MainMenu
	add_child(menu)
	menu.start_requested.connect(start_game)
	menu.quit_requested.connect(func() -> void: get_tree().quit())


## Загрузка сохранённой смены из `user://session.json`.
## Возвращает true, если состояние применилось.
func _restore_session() -> bool:
	if save_service == null or shift == null:
		return false
	if not save_service.has_method("load_session") or not save_service.has_method("has_session"):
		return false
	if not save_service.has_session():
		return false
	var data: Dictionary = save_service.load_session()
	if data.is_empty():
		return false
	if not shift.restore_session(data):
		return false
	if save_service.has_method("clear_session"):
		save_service.clear_session()
	if ui != null:
		ui.current_item = ""
		ui.paused = false
		ui.refresh()
	if panel != null and panel.has_method("reset_animation"):
		panel.reset_animation()
	if desk_camera != null:
		# Камерой управляет твин `begin_work()`: снап в рабочую позу дал бы рывок.
		desk_camera.reset(false)
	get_tree().paused = false
	return true
