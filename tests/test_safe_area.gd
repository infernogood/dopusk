extends SceneTree

## Проверяет расчёт безопасной зоны и адаптивную вёрстку HUD.
## На десктопном Linux DisplayServer.get_display_safe_area() часто возвращает пустой Rect2 —
## в этом случае отступы должны быть нулевыми, а не «минус весь экран».

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var ui: OperatorUI = scene.get_node("OperatorUI")
	var viewport_size: Vector2 = ui.get_viewport().get_visible_rect().size
	assert(viewport_size.x > 0.0 and viewport_size.y > 0.0)

	var insets: Dictionary = ui._safe_insets()
	for key: String in ["l", "t", "r", "b"]:
		assert(insets.has(key), "missing inset " + key)
		assert(insets[key] >= 0.0, "%s inset is negative: %s" % [key, insets[key]])
		assert(insets[key] < viewport_size.x, "%s inset is absurd: %s" % [key, insets[key]])
	assert(insets["l"] <= viewport_size.x and insets["r"] <= viewport_size.x)
	assert(insets["t"] <= viewport_size.y and insets["b"] <= viewport_size.y)

	# Пустая safe area (типичный десктоп/headless) должна давать ровно нули.
	var safe_area := DisplayServer.get_display_safe_area()
	if safe_area.size.x <= 0 or safe_area.size.y <= 0:
		assert(insets["l"] == 0.0 and insets["t"] == 0.0 and insets["r"] == 0.0 and insets["b"] == 0.0,
			"empty safe area produced non-zero insets: %s" % insets)

	# Масштаб UI и вспомогательные функции.
	var base_scale: float = ui.ui_scale
	assert(base_scale >= 0.85 and base_scale <= 1.5, "ui_scale out of range: %s" % base_scale)
	ui.ui_scale = 1.5
	assert(ui._fs(20) == 30, "_fs(20) at 1.5 = %d" % ui._fs(20))
	assert(is_equal_approx(ui._px(100.0), 150.0), "_px(100) at 1.5 = %s" % ui._px(100.0))
	assert(ui._fs(2) >= 12, "font size floor is broken")
	ui._refresh_metrics()

	# После вёрстки все четыре блока HUD должны быть внутри экрана и не схлопнуты.
	ui._apply_layout()
	await process_frame
	for entry: Array in [["статус", ui.left_plate], ["этаж", ui.right_plate], ["задача", ui.guidance_card], ["кнопки", ui.bottom_box]]:
		var control: Control = entry[1]
		var rect := control.get_global_rect()
		assert(rect.size.x > 1.0 and rect.size.y > 1.0, "%s block collapsed: %s" % [entry[0], rect])
		assert(rect.position.x >= -1.0 and rect.position.y >= -1.0, "%s block outside top-left: %s" % [entry[0], rect])
		assert(rect.end.x <= viewport_size.x + 1.0, "%s block outside right: %s" % [entry[0], rect])
		assert(rect.end.y <= viewport_size.y + 1.0, "%s block outside bottom: %s" % [entry[0], rect])

	# Минимальные сенсорные цели.
	assert(ui.back_button.custom_minimum_size.y >= 48.0, "back button is too small")
	assert(ui.pause_button.custom_minimum_size.y >= 48.0, "pause button is too small")
	assert(ui.pause_button.custom_minimum_size.x >= 48.0, "pause button is too narrow")

	print("PASS: safe area insets, ui scaling and HUD layout (viewport %s, scale %.2f)" % [viewport_size, ui.ui_scale])
	scene.queue_free()
	await create_timer(0.3).timeout
	quit()
