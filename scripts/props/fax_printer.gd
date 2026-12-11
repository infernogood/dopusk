class_name FaxPrinter
extends Node3D

signal changed
signal sheet_placed
@export var shift: ShiftController
@export var tutorial: PhoneTutorial
@export var paper_display: RequestPaperDisplay
@export var paper: Node3D
@export var ui: OperatorUI
@export_range(0.1, 10.0) var print_seconds: float = 2.0
@export_range(0.1, 3.0) var transfer_seconds: float = 0.65
@export var output_position := Vector3(0, 0.185, 0.08)
@export var volume_db: float = -23.0
@export var printing_sound: AudioStream
## Текст странного письма — ключ перевода; на экран выводится через tr(strange_letter_text).
@export_multiline var strange_letter_text: String = "ТЫ ВИДИШЬ\nВСЕ ЯЩИКИ.\n\nА МЕНЯ?"

enum State { WAITING, PRINTING, READY, TRANSFERRING, COLLECTED }
var state: State = State.WAITING
var elapsed: float = 0.0
var request_index: int = -1
var page: MeshInstance3D
var print_material: ShaderMaterial
var transfer: Tween
var indicator: MeshInstance3D
var status: Label3D
var printer_sound: AudioStreamPlayer3D
var ready_sound: AudioStreamPlayer3D
var paper_meshes: Array[GeometryInstance3D] = []
var destination: Transform3D
var strange_viewport: SubViewport
var strange_page: MeshInstance3D
var strange_material: ShaderMaterial
var strange_text: Label
var strange_printing: bool = false
var strange_ready: bool = false
var strange_elapsed: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_normalize_model()
	_build_output()
	_build_strange_output()
	for child: Node in paper.find_children("*", "GeometryInstance3D", true, false):
		if not paper.get_node("Holder").is_ancestor_of(child):
			paper_meshes.append(child)
	shift.document_ready = false
	ui.fax = self
	tutorial.fax = self
	changed.connect(ui.refresh)
	tutorial.changed.connect(_on_tutorial_changed)
	shift.changed.connect(_on_shift_changed)
	shift.restarted.connect(reset)
	reset()

func _normalize_model() -> void:
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = ($Model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var factor := 0.56 / bounds.size.z
	$Model.scale = Vector3.ONE * factor
	$Model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	# The controls on the imported model face its negative Z side.
	$Model.rotation.y = PI
	$Model.position.x *= -1
	$Model.position.z *= -1

func _build_output() -> void:
	page = MeshInstance3D.new()
	page.name = "OutgoingRequest"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.392, 0.592)
	page.mesh = quad
	page.rotation_degrees.x = -90
	page.scale = Vector3.ONE * 0.7
	page.position = output_position + Vector3(0, 0, quad.size.y * 0.35)
	print_material = ShaderMaterial.new()
	print_material.shader = load("res://shaders/fax_paper.gdshader")
	print_material.set_shader_parameter("page_texture", paper_display.viewport.get_texture())
	page.material_override = print_material
	add_child(page)
	indicator = MeshInstance3D.new()
	var lamp := SphereMesh.new()
	lamp.radius = 0.008
	lamp.height = 0.016
	indicator.mesh = lamp
	indicator.position = Vector3(0.125, 0.187, 0.07)
	indicator.material_override = StandardMaterial3D.new()
	add_child(indicator)
	status = Label3D.new()
	status.position = Vector3(0, 0.20, 0.02)
	status.rotation_degrees.x = -65
	status.font_size = 28
	status.pixel_size = 0.0006
	status.outline_size = 2
	add_child(status)
	printer_sound = AudioStreamPlayer3D.new()
	printer_sound.stream = printing_sound if printing_sound != null else _mechanism_stream()
	if printing_sound is AudioStreamWAV:
		var loop := printing_sound.duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(loop.get_length() * loop.mix_rate)
		printer_sound.stream = loop
	printer_sound.volume_db = volume_db
	printer_sound.unit_size = 2.0
	add_child(printer_sound)
	ready_sound = AudioStreamPlayer3D.new()
	ready_sound.stream = _ready_stream()
	ready_sound.volume_db = volume_db
	ready_sound.unit_size = 2.0
	add_child(ready_sound)

func reset() -> void:
	if transfer != null:
		transfer.kill()
	printer_sound.stop()
	ready_sound.stop()
	_clear_strange_letter()
	request_index = -1
	paper_display.clear_stack()
	_begin_request()

func _on_tutorial_changed() -> void:
	if state == State.WAITING and shift.phase == ShiftController.Phase.REQUEST:
		_try_start()

func _on_shift_changed() -> void:
	if shift.phase == ShiftController.Phase.REQUEST and request_index != shift.index:
		_begin_request()

func _begin_request() -> void:
	_clear_strange_letter()
	request_index = shift.index
	state = State.WAITING
	elapsed = 0
	shift.document_ready = false
	_set_document_visible(paper_display.has_document)
	paper_display.set_available(false)
	page.visible = false
	page.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * 0.7), output_position + Vector3(0, 0, 0.2072))
	print_material.set_shader_parameter("printed_fraction", 0.0)
	page.material_override = print_material
	_update_status()
	_try_start()
	changed.emit()

func _try_start() -> void:
	if shift.index == 0 and tutorial.active() and not tutorial.intro_complete:
		return
	if state != State.WAITING:
		return
	state = State.PRINTING
	paper_display.refresh()
	page.visible = true
	printer_sound.play()
	_update_status()
	changed.emit()

func _process(delta: float) -> void:
	if strange_printing:
		strange_elapsed = minf(strange_elapsed + delta, print_seconds)
		strange_material.set_shader_parameter("printed_fraction", strange_elapsed / print_seconds)
		if strange_elapsed >= print_seconds:
			strange_printing = false
			strange_ready = true
			printer_sound.stop()
			ready_sound.play()
			_update_status()
			changed.emit()
		return
	if state != State.PRINTING:
		return
	elapsed = minf(elapsed + delta, print_seconds)
	print_material.set_shader_parameter("printed_fraction", elapsed / print_seconds)
	var material := indicator.material_override as StandardMaterial3D
	material.emission_energy_multiplier = 0.8 if fmod(elapsed, 0.4) < 0.2 else 0.1
	if elapsed >= print_seconds:
		state = State.READY
		printer_sound.stop()
		ready_sound.play()
		_update_status()
		changed.emit()

func collect() -> bool:
	if state != State.READY or get_tree().paused:
		return false
	state = State.TRANSFERRING
	_update_status()
	ui.close()
	# Main returns the holder to its desk position; place the sheet after that motion.
	destination = paper.global_transform * paper_display.incoming_transform()
	if ui.get_parent().has_node("DeskCamera"):
		var desk: DeskCamera = ui.get_parent().get_node("DeskCamera")
		destination = desk.paper_home * paper_display.incoming_transform()
	var moving_material := paper_display.surface.material_override.duplicate() as StandardMaterial3D
	moving_material.albedo_texture = paper_display.viewport.get_texture()
	page.material_override = moving_material
	transfer = create_tween()
	transfer.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	transfer.tween_property(page, "global_transform", destination, transfer_seconds)
	transfer.tween_callback(_finish_transfer)
	changed.emit()
	return true

func _finish_transfer() -> void:
	state = State.COLLECTED
	page.visible = false
	paper_display.receive_document()
	sheet_placed.emit()
	_set_document_visible(true)
	paper_display.set_available(true)
	shift.document_ready = true
	_update_status()
	shift.changed.emit()
	changed.emit()
	ui.open_item("Заявка")

func _set_document_visible(value: bool) -> void:
	for mesh: GeometryInstance3D in paper_meshes:
		mesh.visible = value

func guidance() -> String:
	if strange_printing:
		return tr("Факс печатает…")
	if strange_ready:
		return tr("В факсе новый лист • Нажмите на факс, чтобы осмотреть.")
	match state:
		State.WAITING: return tr("Факс ожидает окончания инструктажа.")
		State.PRINTING: return tr("Факс печатает новую заявку…")
		State.READY: return tr("Заявка напечатана • Нажмите на лист или факс, чтобы забрать.")
		State.TRANSFERRING: return tr("Переносим заявку на держатель…")
	return ""

func _update_status() -> void:
	status.text = [tr("ОЖИДАНИЕ"), tr("ПЕЧАТЬ…"), tr("ЗАБЕРИТЕ ЛИСТ"), tr("ВЫДАЧА"), tr("ГОТОВ")][state]
	if strange_printing or strange_ready:
		status.text = tr("ПЕЧАТЬ…") if strange_printing else tr("ЗАБЕРИТЕ ЛИСТ")
	var material := indicator.material_override as StandardMaterial3D
	material.albedo_color = Color("e6ad4d") if state == State.PRINTING or strange_printing else Color("65ad77")
	material.emission_enabled = state in [State.PRINTING, State.READY] or strange_printing or strange_ready
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 0.6

func _build_strange_output() -> void:
	strange_viewport = SubViewport.new()
	strange_viewport.name = "StrangeLetterViewport"
	strange_viewport.size = Vector2i(768, 1152)
	strange_viewport.disable_3d = true
	strange_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(strange_viewport)
	var background := ColorRect.new()
	background.size = Vector2(768, 1152)
	background.color = Color("d8d0b9")
	strange_viewport.add_child(background)
	strange_text = Label.new()
	strange_text.name = "LetterText"
	strange_text.position = Vector2(45, 200)
	strange_text.size = Vector2(678, 750)
	strange_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strange_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strange_text.add_theme_font_size_override("font_size", 88)
	strange_text.add_theme_color_override("font_color", Color("20231f"))
	background.add_child(strange_text)
	strange_page = MeshInstance3D.new()
	strange_page.name = "StrangeFaxPaper"
	strange_page.mesh = page.mesh
	strange_page.transform = page.transform
	strange_page.position.y += 0.002
	strange_material = ShaderMaterial.new()
	strange_material.shader = print_material.shader
	strange_material.set_shader_parameter("page_texture", strange_viewport.get_texture())
	strange_page.material_override = strange_material
	strange_page.visible = false
	add_child(strange_page)

func print_strange_letter() -> bool:
	if get_tree().paused or state != State.COLLECTED or shift.phase != ShiftController.Phase.INSPECTION or strange_printing or strange_ready:
		return false
	strange_text.text = tr(strange_letter_text)
	strange_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	strange_printing = true
	strange_elapsed = 0.0
	strange_material.set_shader_parameter("printed_fraction", 0.0)
	strange_page.visible = true
	printer_sound.play()
	_update_status()
	changed.emit()
	return true

func _clear_strange_letter() -> void:
	if strange_printing:
		printer_sound.stop()
	strange_printing = false
	strange_ready = false
	strange_elapsed = 0.0
	strange_page.visible = false
	strange_material.set_shader_parameter("printed_fraction", 0.0)

func _mechanism_stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := stream.mix_rate
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / stream.mix_rate
		var pulse := 0.3 + 0.7 * pow(maxf(sin(TAU * 12.0 * t), 0.0), 4.0)
		bytes.encode_s16(i * 2, int((sin(TAU * 125.0 * t) + 0.25 * sin(TAU * 1200.0 * t)) * pulse * 6500.0))
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream

func _ready_stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := int(stream.mix_rate * 0.15)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(sin(TAU * 930.0 * i / stream.mix_rate) * sin(PI * i / count) * 8000.0))
	stream.data = bytes
	return stream

func _exit_tree() -> void:
	for player: AudioStreamPlayer3D in [printer_sound, ready_sound]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
