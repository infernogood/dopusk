class_name DeskCamera
extends Node

signal paper_returned
signal paper_picked_up

@export var camera: Camera3D
@export var paper: Node3D
@export var monitor: Node3D
@export var phone: Node3D
@export var fax: Node3D
@export var panel: Node3D
@export var yaw_limit: float = 28.0
@export var pitch_limit: float = 16.0
@export var sensitivity: float = 0.12
@export var transition_seconds: float = 0.55

## меню (низкий ракурс от правого переднего края стола по диагонали в левый дальний
## угол: абажур вверху по центру, CRT со помехами слева, пульт с цветными кнопками
## на переднем плане). Задаётся в `scenes/main.tscn`.
@export var pose_menu: Transform3D = Transform3D(
	Basis(
		Vector3(0.8756359, 0.0, -0.4829718),
		Vector3(-0.0670142, 0.9903269, -0.12149786),
		Vector3(0.47829995, 0.13875386, 0.8671658)
	),
	Vector3(3.0684028, 1.45, 2.2579088)
)
## «Дыхание» кадра в меню: 0.8 см по высоте, ≤0.6° поворота, без крена.
@export var menu_breathing: bool = true
@export var breathing_amplitude: float = 0.008
@export var breathing_sway_degrees: float = 0.6
var input_locked: bool = false
var breathing: bool = false
var breathing_time: float = 0.0
var focused_item: String = ""
var home: Transform3D
var paper_home: Transform3D
var look_offset := Vector2.ZERO
var transition: Tween
var dragging: bool = false
var touch_start := Vector2.ZERO
var touch_index: int = -1
var touch_dragged: bool = false
var paper_raised: bool = false

const DRAG_THRESHOLD := 12.0
const BASE_HEIGHT := 800.0

func _ready() -> void:
	camera.look_at(Vector3(2.0, 0.91, 1.35))
	home = camera.global_transform
	paper_home = paper.global_transform

## В режиме MENU ручное вращение и клики по 3D отключены.
func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		dragging = false
		touch_index = -1

## Мгновенно переносит камеру на позу референса и включает «дыхание».
func enter_menu() -> void:
	if transition != null and transition.is_running():
		transition.kill()
		finish_transition()
	focused_item = ""
	look_offset = Vector2.ZERO
	dragging = false
	touch_index = -1
	paper_raised = false
	paper.global_transform = paper_home
	set_input_locked(true)
	breathing_time = 0.0
	breathing = menu_breathing
	camera.global_transform = pose_menu

## Плавно возвращает камеру в рабочую позу и гасит «дыхание».
func begin_work(seconds: float = -1.0) -> void:
	breathing = false
	look_offset = Vector2.ZERO
	if transition != null and transition.is_running():
		transition.kill()
		finish_transition()
	var duration := transition_seconds if seconds < 0.0 else seconds
	if duration <= 0.0:
		camera.global_transform = home
		return
	transition = create_tween()
	transition.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	transition.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	transition.tween_property(camera, "global_transform", home, duration)

## Нижняя часть общего `_process`: покачивание кадра в меню.
func _process(delta: float) -> void:
	if not breathing:
		return
	breathing_time += delta
	var t := breathing_time
	var sway := deg_to_rad(breathing_sway_degrees)
	var offset := pose_menu.basis.y.normalized() * sin(t * 0.9) * breathing_amplitude
	var yaw := sin(t * TAU / 7.5) * sway
	var pitch := sin(t * TAU / 6.4 + 0.9) * sway * 0.7
	var target := pose_menu
	target.origin += offset
	target.basis = Basis(Vector3.UP, yaw) * pose_menu.basis * Basis(Vector3.RIGHT, pitch)
	camera.global_transform = target

## Завершает переход бумаги к столу, если он был прерван.
func finish_transition() -> void:
	if paper_raised:
		paper_raised = false
		paper.global_transform = paper_home


func _unhandled_input(event: InputEvent) -> void:
	if input_locked or not focused_item.is_empty() or is_transitioning():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		dragging = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rotate_view(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed:
			touch_index = event.index
			touch_start = event.position
			touch_dragged = false
		elif event.index == touch_index:
			touch_index = -1
	elif event is InputEventScreenDrag and event.index == touch_index:
		if event.position.distance_to(touch_start) > drag_threshold():
			touch_dragged = true
		if touch_dragged:
			rotate_view(event.relative)
			get_viewport().set_input_as_handled()

## Порог перетаскивания в координатах вьюпорта с поправкой на масштаб экрана.
func drag_threshold() -> float:
	var screen_scale := maxf(1.0, DisplayServer.screen_get_scale())
	var viewport_scale := maxf(1.0, get_viewport().get_visible_rect().size.y / BASE_HEIGHT)
	return DRAG_THRESHOLD * maxf(screen_scale, viewport_scale)

func rotate_view(relative: Vector2) -> void:
	look_offset.x = clampf(look_offset.x - relative.x * sensitivity, -yaw_limit, yaw_limit)
	look_offset.y = clampf(look_offset.y - relative.y * sensitivity, -pitch_limit, pitch_limit)
	camera.global_basis = Basis(Vector3.UP, deg_to_rad(look_offset.x)) * home.basis * Basis(Vector3.RIGHT, deg_to_rad(look_offset.y))

func is_transitioning() -> bool:
	return transition != null and transition.is_running()

func focus(item: String) -> void:
	if input_locked:
		return
	if item == focused_item:
		return
	focused_item = item
	dragging = false
	if transition:
		transition.kill()
	var target := home
	if item == "Монитор":
		var screen_center := monitor.to_global(Vector3(0, 0.3023, 0.267))
		target.origin = screen_center + monitor.global_basis.z.normalized() * 0.48
		target = target.looking_at(screen_center)
	elif item == "Пульт":
		target.origin = panel.to_global(Vector3(0, 0.50, 0.34))
		target = target.looking_at(panel.to_global(Vector3(0, 0, 0)))
	elif item == "Телефон":
		target.origin = phone.global_position + Vector3(0.0, 0.48, 0.7)
		target = target.looking_at(phone.global_position + Vector3(0.20, 0.04, 0.0))
	elif item == "Факс" and fax != null:
		target.origin = fax.to_global(Vector3(0, 0.50, 0.65))
		target = target.looking_at(fax.to_global(Vector3(0, 0.15, 0.12)))
	elif item == "Заявка":
		target.origin -= home.basis.z * 0.06
	else:
		target.basis = Basis(Vector3.UP, deg_to_rad(look_offset.x)) * home.basis * Basis(Vector3.RIGHT, deg_to_rad(look_offset.y))
	var paper_target := paper_home
	if item == "Заявка":
		paper_raised = true
		paper_target = Transform3D(target.basis * Basis(Vector3.RIGHT, PI / 2.0), target.origin - target.basis.z * 0.43)
		paper_target.basis = paper_target.basis.scaled(paper_home.basis.get_scale())
	transition = create_tween().set_parallel(true)
	transition.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	transition.tween_property(camera, "global_transform", target, transition_seconds)
	transition.tween_property(paper, "global_transform", paper_target, transition_seconds)
	if item == "Заявка":
		paper_picked_up.emit()
	elif paper_raised:
		transition.chain().tween_callback(_finish_paper_return)

func _finish_paper_return() -> void:
	paper_raised = false
	paper_returned.emit()

## Сбрасывает фокус и позу камеры в рабочую.
## `snap_camera = false` нужен, когда к этой позе уже едет твин (`begin_work`):
## жёсткий снап оборвал бы плавный переход из меню.
func reset(snap_camera: bool = true) -> void:
	breathing = false
	input_locked = false
	focused_item = ""
	paper_raised = false
	look_offset = Vector2.ZERO
	dragging = false
	if not snap_camera:
		paper.global_transform = paper_home
		return
	if transition:
		transition.kill()
	camera.global_transform = home
	paper.global_transform = paper_home
