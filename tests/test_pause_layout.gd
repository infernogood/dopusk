extends SceneTree
## E3: полное окно паузы без прокрутки и обрезанных кнопок.
## Проверяет ландшафт 1280×800 и портрет 720×1280.

const SIZES: Array[Vector2i] = [Vector2i(1280, 800), Vector2i(720, 1280)]
const MIN_TOUCH := 48.0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		push_error("FAIL: " + message)

func settle(seconds: float = 0.4) -> void:
	await create_timer(seconds).timeout
	await process_frame
	await process_frame

func run() -> void:
	for size: Vector2i in SIZES:
		await _check_pause(size)
	if errors == 0:
		print("PASS: pause fully fits 4 actions without scrollbar at 1280x800 and 720x1280")
	quit()

func _check_pause(size: Vector2i) -> void:
	root.size = size
	await settle(0.2)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.get_node("ShiftController").finish_with_phone = false
	root.add_child(scene)
	await settle(1.0)
	var mode: MenuMode = scene.get_node("MenuMode")
	var ui: OperatorUI = scene.get_node("OperatorUI")
	mode.start_game(false)
	await settle(1.5)
	ui.pause_requested.emit()
	await settle(0.6)

	var tag := "%dx%d" % [size.x, size.y]
	check(ui.paused, "%s: pause opened" % tag)
	var scroll := ui.modal_scroll
	check(scroll != null, "%s: shared modal scroll control exists" % tag)
	if scroll == null:
		scene.queue_free()
		return
	var content := scroll.get_child(0) as Control
	check(content != null, "%s: modal content exists" % tag)
	if content == null:
		scene.queue_free()
		return
	var content_min := content.get_combined_minimum_size()
	var modal_rect := ui.modal.get_global_rect()
	var content_rect := content.get_global_rect()
	var vbar := scroll.get_v_scroll_bar()
	print("  %s: modal=%s content_min=%s content_rect=%s vbar=%s" % [tag, ui.modal.size, content_min, content_rect, vbar.visible])

	check(ui.modal.size.y >= content_min.y + 40.0,
		"%s: window %s includes full content %s and inner padding" % [tag, ui.modal.size.y, content_min.y])
	check(scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"%s: pause scrolling is explicitly disabled" % tag)
	check(not vbar.visible, "%s: no visible scrollbar" % tag)
	check(vbar.max_value <= vbar.page, "%s: no scroll range (max=%s page=%s)" % [tag, vbar.max_value, vbar.page])

	var buttons: Array[Button] = []
	for child in content.get_children():
		if child is Button:
			buttons.append(child as Button)
	check(buttons.size() == 4, "%s: exactly four pause actions, got %d" % [tag, buttons.size()])
	check(buttons.size() > 0 and buttons[0].text == tr("Продолжить"), "%s: first action is resume" % tag)
	for button: Button in buttons:
		check(button.custom_minimum_size.y >= MIN_TOUCH, "%s: '%s' touch min %s" % [tag, button.text, button.custom_minimum_size.y])
		check(button.size.y >= MIN_TOUCH, "%s: '%s' rendered touch height %s" % [tag, button.text, button.size.y])
		check(modal_rect.encloses(button.get_global_rect()), "%s: '%s' is fully inside modal: %s vs %s" % [tag, button.text, button.get_global_rect(), modal_rect])
		check(content_rect.encloses(button.get_global_rect()), "%s: '%s' is not clipped by content viewport" % [tag, button.text])
		check(button.is_visible_in_tree(), "%s: '%s' is visible" % [tag, button.text])

	var modal_style := ui.modal.get_theme_stylebox("panel") as StyleBoxFlat
	check(modal_style != null and modal_style.bg_color.a >= 0.84 and modal_style.bg_color.a <= 0.88,
		"%s: warm charcoal pause surface" % tag)
	check(ui.modal.find_child("PanelGrain", false, false) != null, "%s: pause window has light panel grain" % tag)
	ui.pause_requested.emit()
	await settle(0.2)
	scene.queue_free()
	await settle(0.2)
