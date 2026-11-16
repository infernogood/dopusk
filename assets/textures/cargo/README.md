# Маркировка груза

Пять текстурных наклеек созданы встроенным imagegen. Они печатаются сверху на ящиках и в заявке; у чемодана с инструментами знак находится рядом с ручкой и дублируется на стороне, обращённой к камере.

| Файл | Тип | Знак |
|---|---|---|
| equipment.png | Оборудование / Box1 | Станок |
| spare_parts.png | Запчасти / Box2 | Шестерёнка |
| documents.png | Документы / Box3 | Листы |
| instruments.png | Приборы / Box4 | Стрелочный измеритель |
| tools.png | Инструменты / Box5 | Ключ |

Размещение — scripts/props/cargo_markings.gd. Используется фактический тип груза для ящиков и ожидаемый тип для документа. Материал реагирует на освещение кабины, фильтрация ближайших пикселей. Импорт ограничен 256 пикселями для экономии памяти; исходные изображения сохранены в этих PNG. Чтобы заменить знак, замените соответствующий PNG и дождитесь импорта Godot.

## Запросы генерации

### equipment

Use case: stylized-concept. Asset type: square albedo texture for a shipping label on top of a low-poly cargo box in a PS1-style dark industrial game. Primary request: a chunky industrial bench machine / drill press silhouette: a vertical pillar, a thick horizontal head, a drill pointing downward over a table, and a wide base. It must read as factory MACHINERY, not a gear or handheld tool. Draw ONLY ONE centered pictogram in thick nearly black ink on a flat aged pale ivory paper square, filling 75 percent of the square. Uniform straight-on orthographic flat texture, no perspective, no lighting gradient, no shadows, no mockup, no cargo box, no border. Restrained faded paper grain and a few tiny wear marks; the dark pictogram must remain bold and complete. High contrast, thick solid shapes and large empty spaces for readability when downscaled to 128x128 pixels and shown on a grainy security monitor. Same palette throughout: paper #c7b991, ink #22231e. No words, letters, numbers, logos, watermarks or extra signs. Square 1024x1024 image, opaque background.

### spare_parts

Use case: stylized-concept. Asset type: square albedo texture for a shipping label on top of a low-poly cargo box in a PS1-style dark industrial game. Primary request: one large simple gear with exactly eight broad teeth and a large round hole at its center. Spare machine parts. Draw ONLY ONE centered pictogram in thick nearly black ink on a flat aged pale ivory paper square, filling 75 percent of the square. Uniform straight-on orthographic flat texture, no perspective, no lighting gradient, no shadows, no mockup, no cargo box, no border. Restrained faded paper grain and a few tiny wear marks; the dark pictogram must remain bold and complete. High contrast, thick solid shapes and large empty spaces for readability when downscaled to 128x128 pixels and shown on a grainy security monitor. Same palette throughout: paper #c7b991, ink #22231e. No words, letters, numbers, logos, watermarks or extra signs. Square 1024x1024 image, opaque background.

### documents

Use case: stylized-concept. Asset type: square albedo texture for a shipping label on top of a low-poly cargo box in a PS1-style dark industrial game. Primary request: a stack of three sheets of paper, front sheet with a folded top-right corner and three thick short horizontal lines. Draw ONLY ONE centered pictogram in thick nearly black ink on a flat aged pale ivory paper square, filling 75 percent of the square. Uniform straight-on orthographic flat texture, no perspective, no lighting gradient, no shadows, no mockup, no cargo box, no border. Restrained faded paper grain and a few tiny wear marks; the dark pictogram must remain bold and complete. High contrast, thick solid shapes and large empty spaces for readability when downscaled to 128x128 pixels and shown on a grainy security monitor. Same palette throughout: paper #c7b991, ink #22231e. No words, letters, numbers, logos, watermarks or extra signs. Square 1024x1024 image, opaque background.

### instruments

Use case: stylized-concept. Asset type: square albedo texture for a shipping label on top of a low-poly cargo box in a PS1-style dark industrial game. Primary request: one square analog measuring instrument with a thick housing, a large semicircular dial, and a single diagonal needle. It must clearly read as a METER / INSTRUMENT, not a clock. Draw ONLY ONE centered pictogram in thick nearly black ink on a flat aged pale ivory paper square, filling 75 percent of the square. Uniform straight-on orthographic flat texture, no perspective, no lighting gradient, no shadows, no mockup, no cargo box, no border. Restrained faded paper grain and a few tiny wear marks; the dark pictogram must remain bold and complete. High contrast, thick solid shapes and large empty spaces for readability when downscaled to 128x128 pixels and shown on a grainy security monitor. Same palette throughout: paper #c7b991, ink #22231e. No words, letters, numbers, logos, watermarks or extra signs. Square 1024x1024 image, opaque background.

### tools

Use case: stylized-concept. Asset type: square albedo texture for a shipping label on top of a low-poly cargo box in a PS1-style dark industrial game. Primary request: one large diagonal open-ended spanner / wrench silhouette, with a broad open jaw and a thick handle ending in a round eye. Draw ONLY ONE centered pictogram in thick nearly black ink on a flat aged pale ivory paper square, filling 75 percent of the square. Uniform straight-on orthographic flat texture, no perspective, no lighting gradient, no shadows, no mockup, no cargo box, no border. Restrained faded paper grain and a few tiny wear marks; the dark pictogram must remain bold and complete. High contrast, thick solid shapes and large empty spaces for readability when downscaled to 128x128 pixels and shown on a grainy security monitor. Same palette throughout: paper #c7b991, ink #22231e. No words, letters, numbers, logos, watermarks or extra signs. Square 1024x1024 image, opaque background.

