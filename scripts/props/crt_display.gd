class_name CRTDisplay
extends Node

@export var monitor: Node3D
@export var shift: ShiftController
@export var elevator_scene: PackedScene
@export var box_scene: PackedScene
@export var spare_parts_scene: PackedScene
@export var documents_scene: PackedScene
@export var instruments_scene: PackedScene
@export var tools_scene: PackedScene
@export var screen_size := Vector2(0.468, 0.37)
@export var screen_position := Vector3(0.0, 0.3023, 0.267)
@export var feed_target := Vector3(0.0, 0.55, 0.55)
@export_range(1, 30) var feed_fps: int = 12
@export_range(0.0, 1.0, 0.05) var cargo_glitch_seconds: float = 0.4
var video_material: ShaderMaterial
var glitch_remaining: float = 0.0
var glitch_elapsed: float = 0.0
var screen_viewport: SubViewport
var feed_viewport: SubViewport
var cabin: Node3D
var cargo: Node3D
var heading: Label
var status_label: Label
var cargo_label: Label
var mass_value: Label
var elapsed: float = 0.0
var displayed_request: CargoRequest
var mono_font: Font
## Режим меню: вместо эфира лифта — помехи, HUD-надписи скрыты.
var menu_mode: bool = false
var static_layer: ColorRect
var static_material: ShaderMaterial
## Слой звука помех у монитора (CRTStaticAudio), назначается в `main.tscn`.
var static_audio: CRTStaticAudio
## Элементы рабочего эфира: скрываются в меню.
var overlay_nodes: Array[CanvasItem] = []
## Корневой Control экрана: нужен, чтобы перешрифтовать уже созданные метки.
var background: ColorRect

const STATIC_SHADER_PATH := "res://shaders/crt_static.gdshader"

func _ready() -> void:
	_build_feed()
	_build_screen()
	shift.changed.connect(refresh)
	shift.elevator.changed.connect(refresh)
	shift.restarted.connect(_clear_glitch)
	var settings := get_node_or_null("/root/UiSettings")
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(apply_fonts)
	refresh()

func _build_feed() -> void:
	feed_viewport = SubViewport.new()
	feed_viewport.name = "ElevatorFeed"
	feed_viewport.size = Vector2i(640, 506)
	feed_viewport.own_world_3d = true
	feed_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(feed_viewport)
	cabin = elevator_scene.instantiate() as Node3D
	feed_viewport.add_child(cabin)
	shift.elevator.bind_doors(cabin.get_node("ElevatorDoors") as ElevatorDoors)
	(cabin.get_node("CabinPanel") as CabinPanelDisplay).bind_shift(shift)
	(cabin.get_node("FloorLanding") as FloorLanding).bind_shift(shift)
	var camera := cabin.get_node("Camera3D") as Camera3D
	camera.current = true
	camera.look_at(feed_target)
	cargo = Node3D.new()
	cargo.name = "Cargo"
	cargo.visible = false
	cabin.add_child(cargo)

func _build_screen() -> void:
	screen_viewport = SubViewport.new()
	screen_viewport.name = "CRTViewport"
	screen_viewport.size = Vector2i(960, 760)
	screen_viewport.disable_3d = true
	screen_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(screen_viewport)
	background = ColorRect.new()
	background.size = Vector2(960, 760)
	background.color = Color("071915")
	screen_viewport.add_child(background)
	var image := TextureRect.new()
	image.name = "CameraImage"
	image.size = Vector2(960, 760)
	image.texture = feed_viewport.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	background.add_child(image)
	overlay_nodes.append(image)
	video_material = ShaderMaterial.new()
	video_material.shader = preload("res://shaders/crt_feed.gdshader")
	image.material = video_material
	# Small local backing leaves the cargo image unobstructed.
	overlay_nodes.append(_backing(background, Rect2(20, 18, 380, 128)))
	heading = _label(background, Vector2(32, 20), Vector2(360, 120), 42)
	status_label = _label(background, Vector2(32, 152), Vector2(890, 104), 36)
	cargo_label = _label(background, Vector2(445, 22), Vector2(490, 160), 38)
	cargo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var mass_card := _backing(background, Rect2(24, 640, 610, 96))
	var accent := ColorRect.new()
	accent.size = Vector2(3, 96)
	accent.color = Color("b5bd76")
	mass_card.add_child(accent)
	_label(mass_card, Vector2(15, 16), Vector2(220, 70), 48).text = tr("МАССА:")
	mass_value = _label(mass_card, Vector2(243, 12), Vector2(350, 76), 54)
	mass_value.add_theme_color_override("font_color", Color("ff7157"))
	overlay_nodes.append(heading)
	overlay_nodes.append(status_label)
	overlay_nodes.append(cargo_label)
	overlay_nodes.append(mass_card)
	# Слой помех лежит поверх эфира и надписей: включается только в меню.
	static_layer = ColorRect.new()
	static_layer.name = "StaticLayer"
	static_layer.size = Vector2(960, 760)
	static_layer.color = Color("141a16")
	static_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	static_material = ShaderMaterial.new()
	if ResourceLoader.exists(STATIC_SHADER_PATH):
		static_material.shader = load(STATIC_SHADER_PATH) as Shader
	static_layer.material = static_material
	static_layer.visible = false
	background.add_child(static_layer)
	var surface := MeshInstance3D.new()
	surface.name = "CRTScreen"
	var quad := QuadMesh.new()
	quad.size = screen_size
	surface.mesh = quad
	surface.position = screen_position
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = screen_viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	surface.material_override = material
	monitor.add_child(surface)

func _backing(parent: Node, rect: Rect2) -> ColorRect:
	var backing := ColorRect.new()
	backing.position = rect.position
	backing.size = rect.size
	backing.color = Color(0.015, 0.025, 0.035, 0.64)
	parent.add_child(backing)
	return backing

func _label(parent: Node, position: Vector2, size: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = position
	label.size = size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", _mono_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("cce5e7"))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label

## Шрифт CRT берём из res://: в шаблонах Авроры fontconfig отключён, поэтому
## системные шрифты (`SystemFont`) не используются вовсе. Семейство следует
## настройке шрифта: в пиксельном режиме эфир тоже становится пиксельным.
func _mono_font() -> Font:
	if mono_font == null:
		var settings := get_node_or_null("/root/UiSettings")
		var mode := str(settings.font) if settings != null and "font" in settings else "default"
		mono_font = UiTheme.fonts(mode).get("mono") as Font
		if mono_font == null:
			mono_font = UiTheme.fallback_font()
	return mono_font


## Шрифт экрана сменился: обновляем уже созданные метки и перерисовываем эфир.
func apply_fonts() -> void:
	mono_font = null
	var font := _mono_font()
	if font == null or background == null:
		return
	for node: Node in background.find_children("*", "Label", true, false):
		(node as Label).add_theme_font_override("font", font)
	refresh()

func _process(delta: float) -> void:
	if menu_mode:
		# В меню экран рисует только шум: эфир не обновляется.
		return
	if glitch_remaining > 0.0:
		glitch_elapsed += delta
		glitch_remaining = maxf(0.0, glitch_remaining - delta)
		if glitch_remaining == 0.0:
			_clear_glitch()
		else:
			# Hold the noise briefly to cover the first refreshed cargo frame.
			var strength := clampf(glitch_remaining / (cargo_glitch_seconds * 0.75), 0.0, 1.0)
			video_material.set_shader_parameter("glitch_strength", strength)
			video_material.set_shader_parameter("glitch_clock", glitch_elapsed)
	elapsed += delta
	if elapsed < 1.0 / feed_fps:
		return
	elapsed = 0.0
	feed_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if glitch_remaining == 0.0:
		screen_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _start_glitch() -> void:
	if cargo_glitch_seconds <= 0.0:
		_clear_glitch()
		return
	glitch_remaining = cargo_glitch_seconds
	glitch_elapsed = 0.0
	video_material.set_shader_parameter("glitch_strength", 1.0)
	video_material.set_shader_parameter("glitch_clock", 0.0)
	screen_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _clear_glitch() -> void:
	glitch_remaining = 0.0
	glitch_elapsed = 0.0
	video_material.set_shader_parameter("glitch_strength", 0.0)
	video_material.set_shader_parameter("glitch_clock", 0.0)
	screen_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Режим меню: на экране помехи, эфир лифта не обновляется.
## `refresh()` и глитч доставки продолжают работать как раньше.
func set_menu_mode(active: bool) -> void:
	menu_mode = active
	if static_layer != null:
		static_layer.visible = active
		if active and static_material != null:
			static_material.set_shader_parameter("time_scale", 1.0)
	for node: CanvasItem in overlay_nodes:
		if node != null and is_instance_valid(node):
			node.visible = not active
	if feed_viewport != null:
		feed_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if active else SubViewport.UPDATE_ONCE
	if screen_viewport != null:
		screen_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_ONCE
	if static_audio != null:
		if active:
			static_audio.fade_in()
		else:
			static_audio.fade_out()
	if not active:
		_clear_glitch()
		refresh()

func refresh() -> void:
	var request := shift.current_request()
	if request != displayed_request:
		displayed_request = request
		_rebuild_cargo(request)
	var has_data := request != null and shift.phase in [ShiftController.Phase.INSPECTION, ShiftController.Phase.RESOLVED]
	# Reveal the arriving cargo after the doors have finished opening.
	var cargo_arrived := shift.elevator.state == ElevatorController.State.ARRIVED and not shift.elevator.awaiting_open
	var show_cargo := request != null and (cargo_arrived or shift.elevator.state == ElevatorController.State.DELIVERING)
	if cargo.visible != show_cargo:
		_start_glitch()
		cargo.visible = show_cargo
	heading.text = tr("ЛИФТ 01\nКАМЕРА 1")
	if request == null:
		status_label.text = tr("СМЕНА ЗАВЕРШЕНА / ЛИФТ СВОБОДЕН")
		cargo_label.text = ""
		mass_value.text = tr("— КГ")
	else:
		var states := [tr("ОЖИДАНИЕ ВЫЗОВА"), tr("ЛИФТ В ДВИЖЕНИИ"), tr("ГРУЗ ПРИБЫЛ"), tr("ДОСТАВКА ГРУЗА")]
		if shift.elevator.state == ElevatorController.State.ARRIVED and shift.phase == ShiftController.Phase.WAITING_FOR_CARGO:
			states[ElevatorController.State.ARRIVED] = tr("ДВЕРИ ОТКРЫВАЮТСЯ")
		if shift.phase == ShiftController.Phase.RESOLVED:
			var allowed := shift.elevator.destination == ElevatorController.Destination.RECEIVER
			if shift.elevator.state == ElevatorController.State.IDLE:
				states[ElevatorController.State.IDLE] = tr("ДОСТАВЛЕН ПОЛУЧАТЕЛЮ") if allowed else tr("ВОЗВРАЩЁН ОТПРАВИТЕЛЮ")
			else:
				states[ElevatorController.State.DELIVERING] = tr("ДОСТАВКА ПОЛУЧАТЕЛЮ") if allowed else tr("ВОЗВРАТ ОТПРАВИТЕЛЮ")
		var prefix := "№ " + request.request_id if shift.phase == ShiftController.Phase.RESOLVED else tr("ЭТАЖ %d") % request.cabin_floor()
		status_label.text = "%s / %s" % [prefix, states[shift.elevator.state]]
		if has_data:
			cargo_label.text = tr("№ %s\nМЕСТ: %d") % [request.request_id, request.actual_count]
			mass_value.text = tr("%.1f КГ") % request.actual_mass
		else:
			cargo_label.text = tr("№ %s\nОжидание груза…") % request.request_id
			mass_value.text = tr("— КГ")
	feed_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if glitch_remaining == 0.0:
		screen_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _rebuild_cargo(request: CargoRequest) -> void:
	for child in cargo.get_children():
		cargo.remove_child(child)
		child.queue_free()
	if request == null:
		return
## Ключи справочников: request.actual_type как есть; подписи на экране переводятся отдельно через tr().
	var model: PackedScene = {
		"Оборудование": box_scene,
		"Запчасти": spare_parts_scene,
		"Документы": documents_scene,
		"Приборы": instruments_scene,
		"Инструменты": tools_scene,
	}.get(request.actual_type, box_scene)
	var limits: Vector3 = {
		"Оборудование": Vector3(0.55, 0.76, 0.50),
		"Запчасти": Vector3(0.60, 0.45, 0.50),
		"Документы": Vector3(0.56, 0.30, 0.40),
		"Приборы": Vector3(0.50, 0.65, 0.50),
		"Инструменты": Vector3(0.58, 0.38, 0.40),
	}.get(request.actual_type, Vector3(0.55, 0.76, 0.50))
	for i in request.actual_count:
		var place := Node3D.new()
		place.name = "Cargo%d" % (i + 1)
		place.set_meta("cargo_type", request.actual_type)
		cargo.add_child(place)
		var item := model.instantiate() as Node3D
		place.add_child(item)
		var bounds := _model_bounds(item)
		var factor := minf(limits.x / bounds.size.x, minf(limits.y / bounds.size.y, limits.z / bounds.size.z))
		item.scale *= factor
		item.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
		place.position = Vector3(-0.48 + (i % 2) * 0.96, 0.015 + (i / 6) * 0.77, -0.20 + ((i % 6) / 2) * 0.65)
		# Leave the panel corner free for the passenger; keep all three case markings visible.
		if request.person_present and request.actual_count == 3 and i == 2:
			place.position.z += 0.6
			place.position.x = 0.48
		CargoMarkings.apply_to(place, item, bounds, request.actual_type)

func _model_bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var local_bounds: AABB = (model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		if mesh.skin != null and not mesh.skeleton.is_empty():
			var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
			if skeleton != null:
				local_bounds = _skinned_model_bounds(model, mesh, skeleton)
		bounds = local_bounds if first else bounds.merge(local_bounds)
		first = false
	assert(not first and bounds.size.x > 0 and bounds.size.y > 0 and bounds.size.z > 0, "Cargo model must contain a non-empty mesh")
	return bounds

func _skinned_model_bounds(model: Node3D, mesh: MeshInstance3D, skeleton: Skeleton3D) -> AABB:
	# The raw mesh AABB is in bind space, which can have different axes from
	# the imported armature. Measure the same weighted vertices as the renderer.
	var to_model := model.global_transform.affine_inverse() * skeleton.global_transform
	var binds: Array[Transform3D] = []
	for i in mesh.skin.get_bind_count():
		var bone_name := mesh.skin.get_bind_name(i)
		var bone := skeleton.find_bone(bone_name) if bone_name != &"" else mesh.skin.get_bind_bone(i)
		binds.append(skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(i))
	var bounds := AABB()
	var first := true
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var influences: int = bones.size() / vertices.size()
		for vertex in vertices.size():
			var point := Vector3.ZERO
			for influence in influences:
				var index := vertex * influences + influence
				if weights[index] > 0.0:
					point += (binds[bones[index]] * vertices[vertex]) * weights[index]
			point = to_model * point
			bounds = AABB(point, Vector3.ZERO) if first else bounds.expand(point)
			first = false
	return bounds
