# Окно с жалюзи

`assets/models/OfficeWindow.glb` — окно с рамой, подоконником, центральной стойкой, стеклом, 19 ламелями, лентами и шнуром. Текстура 128×128 встроена в GLB и сохранена отдельно в `assets/models/OfficeWindow.png`. Исходник Blender с упакованной текстурой — `OfficeWindow.blend`.

Размер рамы — 1,80 × 1,80 м, ширина подоконника — 1,94 м. В Godot начало координат находится снизу посередине, лицевая сторона направлена по +Z.

## В игре

`scenes/office_window.tscn` подключена к `main.tscn` как OfficeWindow: (3.98, 1.05, 0.25), поворот Y −90°. За правой стеной находится дочерний ExteriorCube с внутренними гранями и текстурой ночного здания. Слабый холодный WindowLight освещает зону окна.

Текстура внешнего вида: `assets/textures/window/night_building.png`. Для замены откройте материал меша ExteriorCube и назначьте другую **Albedo → Texture**. Cube и WindowLight можно перемещать и настраивать в оконной сцене.

В main переопределён только меш `room/Cube`: `resources/room_window_mesh.tres` содержит проём X=4, Y=1.15…2.75, Z=−0.55…1.05. Исходный `room.glb` сохранён. Проём статический: при переносе окна на другое место нужно также изменить его координаты в `build_room_window_mesh.gd` и заново сохранить меш. После изменения модели комнаты ресурс проёма также нужно обновить.

Генерация моделей: `blender -b --python assets/models/source/build_office_window.py`. Генерация проёма: `godot --headless --path . --script assets/models/source/build_room_window_mesh.gd`.
