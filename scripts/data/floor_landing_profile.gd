class_name FloorLandingProfile
extends Resource

## title — данные профиля (ключ перевода; переводится в точке вывода, если попадает на экран).
@export var floor_number: int = 0
@export var title: String = "Этаж"
@export var floor_material: StandardMaterial3D
@export var wall_color: Color = Color("626665")
@export var light_color: Color = Color("eee8d2")
@export_range(0.0, 5.0) var light_energy: float = 1.0
