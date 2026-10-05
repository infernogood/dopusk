# Текстуры комнаты

Созданы встроенным image_gen. Игровые версии: walls.png (256×512), floor.png и ceiling.png (256×256). Полноразмерные изображения находятся в source/.

Материалы: resources/room/walls.tres, floor.tres, ceiling.tres. В main они назначены поверхностям room/Cube через resources/room_window_mesh.tres. Исходный room.glb сохранён.

Текущая ширина комнаты — 5 м, от X=−1 до X=4. Левая граница задана LEFT_WALL_X в скрипте пересборки; масштаб рисунка не зависит от ширины комнаты.

Чтобы заменить рисунок, замените Albedo Texture соответствующего материала. Стены повторяются по горизонтали через 2 м, по высоте один рисунок на 5,6 м; пол — 4 плитки на 1,2 м; потолок повторяется через 2 м. Фильтрация Nearest сохраняет пиксели.

Пересобрать геометрию с проёмом и развёрткой: Godot --headless --path . --script assets/models/source/build_room_window_mesh.gd.

## Промпты

### walls

Use case: stylized-concept. Asset type: production albedo texture for walls of a PS1 style Soviet industrial night shift operator office, game Dopusk. Make ONE flat rectangular portrait wall surface, perpendicular orthographic view, filling all image edges. Upper 70 percent: worn warm grey beige plaster, small chips, faint old damp stains, subdued grime, muted warm neutral colors. Lower 30 percent: faded dark olive brown painted wainscot plaster with scratches, narrow simple dark horizontal paint border at the transition. This is a texture of paint and plaster ONLY, not wooden panels. Flat even diffuse lighting, no baked light or cast shadows. Hand painted low resolution pixel texture appearance suitable for 256x512 pixel game texture, chunky restrained details, not photo noise. Horizontally seamless repeating, left and right edges match; vertical height represents full wall from floor at bottom to ceiling at top. No perspective, furniture, door, window, typography, logos, outlines, decorative framing, borders or watermark. Moderately light albedo so the game lights determine darkness.

### floor

Use case: stylized-concept. Asset type: seamless square production albedo texture for a PS1 style old Soviet industrial office floor, game Dopusk. ONE flat tileable surface filling every edge, orthographic top down. Worn brown grey linoleum square tiles, 4 by 4 evenly spaced tiles, very thin dark seams, mottled faded ochre taupe brown surfaces, scattered subtle scratches and scuffs, small stained patches. Muted palette compatible with warm lamp and dark olive walls, medium albedo brightness. Hand painted chunky pixel texture, clear forms suitable for 256x256 game texture, restrained variation, no photographic fine noise. Flat even diffuse lighting, no reflections or baked shadows. Seamless repeating on BOTH axes, opposite edges match, tile seams continue across borders. No perspective, room render, props, text, logos, border or watermark.

### ceiling

Use case: stylized-concept. Asset type: seamless square production albedo texture for a PS1 style old Soviet industrial office plaster ceiling, game Dopusk. ONE flat material sample filling the entire image edge to edge, perpendicular orthographic view. Worn warm grey beige plaster with very subtle dirty mottling, sparse thin hairline cracks, subdued faded water stains, medium light neutral albedo. Hand painted low resolution pixel texture suitable for 256x256 game texture, chunky subdued detail, no sharp high contrast cracks or photographic noise. Uniform diffuse lighting, no baked light or cast shadows, seamless repeating on BOTH axes, all opposite edges match. No room scene, architectural objects, fixtures, borders, lettering, logos, watermark or perspective.
