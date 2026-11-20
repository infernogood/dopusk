class_name RequestPaperDisplay
extends Node

@export var paper: Node3D
@export var shift: ShiftController
@export var camera: Camera3D
@export var operator_ui: OperatorUI
@export_range(1, 12) var max_stack_sheets: int = 5
@export_range(0.0005, 0.005) var sheet_spacing: float = 0.0015
var stacked_sheets: Array[MeshInstance3D] = []
var has_document: bool = false
var base_surface_transform: Transform3D
var reading_viewport: SubViewport
var reading_camera: Camera3D
var reading_surface: MeshInstance3D
var surface: MeshInstance3D
var reading_requested: bool = false
var reading_frame_pending: bool = false
var reading_layer: CanvasLayer
var viewport: SubViewport
var heading: Label
var service_heading: Label
var cargo_icon: TextureRect
var body: Label
var rules_text: Label
var document_column: VBoxContainer
var footer: Label
var available: bool = true
var last_request: CargoRequest
var font_mode: String = "default"
## Заголовок, попавший на отпечатанный лист: тесты сверяют его с живым бланком.
var printed_heading: String = ""

func _ready() -> void:
	# Keep the textured holder visible when its face turns away from the room light.
	for node: Node in paper.get_node("Holder").find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var holder_material := mesh.get_active_material(0).duplicate() as StandardMaterial3D
		holder_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		holder_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mesh.material_override = holder_material
	viewport = SubViewport.new()
	viewport.name = "PaperViewport"
	viewport.size = Vector2i(768, 1152)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var page := ColorRect.new()
	page.size = Vector2(768, 1152)
	page.color = Color("eee9d9")
	viewport.add_child(page)
	var margin := MarginContainer.new()
	margin.position = Vector2(55, 48)
	margin.size = Vector2(658, 1056)
	page.add_child(margin)
	var column := VBoxContainer.new()
	document_column = column
	column.add_theme_constant_override("separation", 26)
	margin.add_child(column)
	service_heading = _label(column, "", 25)
	var heading_row := HBoxContainer.new()
	heading_row.add_theme_constant_override("separation", 18)
	column.add_child(heading_row)
	heading = _label(heading_row, "", 52)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cargo_icon = TextureRect.new()
	cargo_icon.name = "ExpectedCargoMark"
	cargo_icon.custom_minimum_size = Vector2(112, 112)
	cargo_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cargo_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heading_row.add_child(cargo_icon)
	var line := ColorRect.new()
	line.color = Color("303b38")
	line.custom_minimum_size.y = 3
	column.add_child(line)
	body = _label(column, "", 38)
	_label(column, tr("ПРАВИЛА ДОПУСКА"), 33)
	rules_text = _label(column, "", 31)
	footer = _label(column, tr("Сравните знаки на ящиках в телевизоре со знаком в заявке.\nРешение передайте на пульте."), 28)
	surface = MeshInstance3D.new()
	surface.name = "PrintedText"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.392, 0.592)
	surface.mesh = quad
	surface.rotation_degrees.x = -90.0
	surface.position.y = 0.0035
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	surface.material_override = material
	paper.add_child(surface)
	base_surface_transform = surface.transform
	_build_reading_layer()
	shift.changed.connect(refresh)
	apply_fonts(_settings_font())
	var settings := get_node_or_null("/root/UiSettings")
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(_on_settings_changed)
	refresh()


func _settings_font() -> String:
	var settings := get_node_or_null("/root/UiSettings")
	return str(settings.font) if settings != null and "font" in settings else "default"

func _label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color("202c2a"))
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


## Шрифт бланка из `res://assets/fonts/` по настройке (default|pixel).
## Печатный бланк — машинописный документ, поэтому везде моноширинный:
## в `default` это Liberation Mono (как было), в `pixel` — Terminus TTF.
func apply_fonts(mode: String) -> void:
	font_mode = mode if mode in ["default", "pixel"] else "default"
	var body_font := UiTheme.fonts(font_mode).get("mono") as Font
	if body_font == null:
		return
	for node: Node in document_column.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null:
			label.add_theme_font_override("font", body_font)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Настройка сменилась: и шрифт бланка, и подписи (язык).
func _on_settings_changed() -> void:
	var settings := get_node_or_null("/root/UiSettings")
	apply_fonts(str(settings.font) if settings != null else "default")
	refresh(true)


## `force` нужен при смене языка: заявка та же, но подписи бланка другие.
func refresh(force: bool = false) -> void:
	var request := shift.current_request()
	if request == null or (request == last_request and not force):
		return
	last_request = request
	var extended_rules := shift.rules.check_floor or shift.rules.reject_passengers
	document_column.add_theme_constant_override("separation", 16 if extended_rules else 26)
	rules_text.add_theme_font_size_override("font_size", 28 if extended_rules else 31)
	footer.text = tr("Сравните знаки на ящиках с заявкой.\nРешение — на пульте.") if extended_rules else tr("Сравните знак на заявке со знаками на ящиках в телевизоре.\nРешение передайте на пульте.")
	service_heading.text = tr("ГРУЗОВАЯ СЛУЖБА / СМЕНА %02d") % shift.shift_number
	heading.text = tr("ЗАЯВКА № ") + request.request_id
	cargo_icon.texture = CargoMarkings.texture_for(request.expected_type)
	body.text = tr("От: %s\nЭтаж: %d\n\nГруз: %s\nМест: %d\nМасса: %.1f–%.1f кг") % [tr(request.sender), request.floor_number, tr(request.expected_type), request.expected_count, request.min_mass, request.max_mass]
	rules_text.text = shift.rules.description()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _build_reading_layer() -> void:
	# Render the same document in an isolated transparent view, above PSX.
	reading_viewport = SubViewport.new()
	reading_viewport.name = "PaperReadingViewport"
	reading_viewport.own_world_3d = true
	reading_viewport.transparent_bg = true
	reading_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(reading_viewport)
	reading_camera = Camera3D.new()
	reading_camera.current = true
	reading_viewport.add_child(reading_camera)
	reading_surface = MeshInstance3D.new()
	reading_surface.mesh = surface.mesh
	reading_surface.material_override = surface.material_override
	reading_viewport.add_child(reading_surface)
	reading_layer = CanvasLayer.new()
	reading_layer.name = "PaperReadingUI"
	reading_layer.layer = 1
	reading_layer.visible = false
	add_child(reading_layer)
	var image := TextureRect.new()
	image.texture = reading_viewport.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reading_layer.add_child(image)
	operator_ui.view_changed.connect(_on_view_changed)
	RenderingServer.frame_pre_draw.connect(_sync_reading_view)
	RenderingServer.frame_post_draw.connect(_on_reading_frame_drawn)
	get_viewport().size_changed.connect(_resize_reading_view)
	_resize_reading_view()
	_on_view_changed(operator_ui.current_item)

func _resize_reading_view() -> void:
	reading_viewport.size = Vector2i(get_viewport().get_visible_rect().size)
	if reading_requested:
		reading_layer.visible = false
		reading_frame_pending = true

func _on_view_changed(item: String) -> void:
	var reading := available and item == "Заявка" and not operator_ui.paused
	if reading == reading_requested:
		return
	reading_requested = reading
	reading_layer.visible = false
	reading_frame_pending = reading
	if reading:
		_sync_reading_view()
	reading_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if reading else SubViewport.UPDATE_DISABLED

func _on_reading_frame_drawn() -> void:
	if reading_requested and reading_frame_pending:
		reading_frame_pending = false
		reading_layer.visible = true

func _sync_reading_view() -> void:
	if not reading_requested:
		return
	# frame_pre_draw runs after tweens, avoiding a one-frame animation offset.
	reading_camera.global_transform = camera.global_transform
	reading_camera.fov = camera.fov
	reading_camera.keep_aspect = camera.keep_aspect
	reading_camera.near = camera.near
	reading_camera.far = camera.far
	reading_surface.global_transform = surface.global_transform

func set_available(value: bool) -> void:
	available = value
	surface.visible = value or has_document
	_on_view_changed(operator_ui.current_item)

func incoming_transform() -> Transform3D:
	var target := base_surface_transform
	var below := mini(stacked_sheets.size() + (1 if has_document else 0), max_stack_sheets - 1)
	target.origin.y += below * sheet_spacing
	return target

func receive_document() -> void:
	var target := incoming_transform()
	if has_document:
		var previous := MeshInstance3D.new()
		previous.name = "PreviousRequest"
		previous.mesh = surface.mesh
		previous.material_override = surface.material_override
		previous.set_meta("request_id", surface.get_meta("request_id", ""))
		paper.add_child(previous)
		stacked_sheets.append(previous)
	while stacked_sheets.size() >= max_stack_sheets:
		var oldest := stacked_sheets.pop_front() as MeshInstance3D
		oldest.visible = false
		oldest.queue_free()
	for i in stacked_sheets.size():
		var below := base_surface_transform
		below.origin += Vector3(0.002 if i % 2 == 0 else -0.002, sheet_spacing * i, 0.002 * (i % 3 + 1))
		stacked_sheets[i].transform = below
	surface.transform = target
	# The printer keeps the live viewport; sheets on the holder retain their own print.
	var image: Image
	if DisplayServer.get_name() == "headless":
		image = Image.create(1, 1, false, Image.FORMAT_RGB8)
		image.fill(Color("eee9d9"))
	else:
		# Снимок обязан совпасть с тем, что написано сейчас: без принудительной
		# отрисовки на лист попадал предыдущий кадр (бланк на старом языке).
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		RenderingServer.force_draw(false)
		printed_heading = heading.text
		image = viewport.get_texture().get_image()
	var material := surface.material_override.duplicate() as StandardMaterial3D
	material.albedo_texture = ImageTexture.create_from_image(image)
	surface.material_override = material
	reading_surface.material_override = material
	surface.set_meta("request_id", last_request.request_id)
	has_document = true

func clear_stack() -> void:
	for sheet: MeshInstance3D in stacked_sheets:
		sheet.visible = false
		sheet.queue_free()
	stacked_sheets.clear()
	has_document = false
	surface.transform = base_surface_transform
	var material := surface.material_override.duplicate() as StandardMaterial3D
	material.albedo_texture = viewport.get_texture()
	surface.material_override = material
	reading_surface.material_override = material
	surface.remove_meta("request_id")
	set_available(false)
