extends CanvasLayer

@export var enabled: bool = true
@export_range(1.0, 6.0, 1.0) var pixel_size: float = 2.0
@export_range(2.0, 64.0, 1.0) var color_depth: float = 15.0
@export var dithering: bool = true
@export var preserve_reading: bool = false
@export var operator_ui: OperatorUI
@onready var effect: ColorRect = $Effect
var shader_material: ShaderMaterial

func _ready() -> void:
	shader_material = effect.material.duplicate() as ShaderMaterial
	effect.material = shader_material
	effect.visible = enabled
	shader_material.set_shader_parameter("col_depth", color_depth)
	shader_material.set_shader_parameter("dither_banding", dithering)
	shader_material.set_shader_parameter("pixel_size", pixel_size)
	if operator_ui != null:
		operator_ui.view_changed.connect(_on_view_changed)
		_on_view_changed(operator_ui.current_item)

func _on_view_changed(item: String) -> void:
	var reading := preserve_reading and item in ["Заявка", "Монитор"]
	shader_material.set_shader_parameter("pixel_size", 1.0 if reading else pixel_size)
