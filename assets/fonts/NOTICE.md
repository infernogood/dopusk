# NOTICE — сторонние ассеты «Допуск»

Все ассеты ниже распространяются по открытым лицензиям, совместимым с поставкой
внутри `.pck` игры для ОС Аврора 5.2.1. Дата загрузки/подготовки: **2026-11-18**.

---

## 1. Шрифт: Terminus (TTF)

| Поле | Значение |
|---|---|
| Название | **Terminus (TTF)** — Regular / Bold |
| Файлы | `assets/fonts/TerminusTTF-Regular.ttf` (500 668 Б), `assets/fonts/TerminusTTF-Bold.ttf` (500 572 Б) |
| Автор | Dimitar Toshkov Zhekov (оригинальный Terminus Font), TTF-конвертация — Tilman Blumenbach |
| Версия | 4.49.3 (2023-04-28) |
| Лицензия | **SIL Open Font License 1.1** (текст: `assets/fonts/LICENSE-TerminusTTF`) |
| Reserve Font Name | «Terminus Font» / «Terminus (TTF)» — имена не изменялись |
| Источник | официальный сайт автора TTF-сборки: <https://files.ax86.net/terminus-ttf/> → `files/latest.zip` (распаковка: `terminus-ttf-4.49.3/`) |
| SHA-256 архива | `0ead921d98d99a4590ffe6cd66dc037fc0a2ceea1c735d866ba73fe058257577` (`latest.zip`, 558 303 Б) |
| SHA-256 Regular | `f668ad7884635e112bcfa2ced6ccb9550128f643bf539cb049bd90bd8afbf4b3` |
| SHA-256 Bold | `6be22b2f690c54a848da85cbbb2461843105214ef74f4a71ba139fbeecb25ef5` |
| Дата загрузки | 2026-11-18 |

### Почему Terminus

- Моноширинный пиксельный (bitmap-derived) шрифт: ширина знака ровно 0.5 em
  (`unitsPerEm = 1000`, advance `500`), поэтому на 12/14/16 px шаг целый.
- Полная кириллица + латиница + типографика (`«»`, `—`, `–`, `№`), 1356 глифов в `cmap`.
- OFL-1.1 — самая чистая из проверенных лицензий; альтернатива Departure Mono
  (OFL, 1079 глифов) отклонена: автор публикует только `.otf`/`.woff`, а ТЗ
  требует `.ttf` (плюс Terminus точнее ложится на сетку 12–16 px).

### Проверка покрытия (script: `tools/check_font_cmap.py`, exit code 0 = OK)

| Набор | Покрытие |
|---|---|
| Критический набор ТЗ (`А Я а я Ё ё « » — № 0–9 : • %`) | **24/24** |
| Кириллица ЗАГЛАВНЫЕ | 33/33 |
| Кириллица строчные | 33/33 |
| Латиница A–Z | 26/26 |
| Латиница a–z | 26/26 |
| Цифры 0–9 | 10/10 |
| Типографика `« » — – № … · •` | 8/8 |
| Пунктуация/символы | 33/33 |
| Пиксельная сетка (advance при 12/14/16 px) | целая на всех трёх кеглях |

Итог проверки: **24/24 критических символа, кириллица 33/33 ЗАГЛАВНЫЕ + 33/33
строчные, латиница 26/26 + 26/26, типографика 8/8; пиксельная сетка целая на
12/14/16 px** (`OK: все обязательные символы присутствуют`).

Повторить:

```bash
.venv-tools/bin/python tools/check_font_cmap.py assets/fonts/TerminusTTF-Regular.ttf
./utilities/Godot_v4.7.2-auroraos1_linux.x86_64 --headless \
    --script tools/check_font.gd --res://assets/fonts/TerminusTTF-Regular.ttf
```

---

## 2. Иконки интерфейса (`assets/ui/icons/*.svg`)

Собственные SVG 24×24 (`play`, `settings`, `credits`, `quit`, `back`, `check`,
`cancel`), монохром `#ffffff`, без градиентов/фильтров/внешних ссылок,
вес 203–355 Б. Лицензия — MIT (в составе проекта).

| Файл | Источник пути |
|---|---|
| `github.svg` | официальный Octocat-mark, путь **`mark-github` (24 px)** из репозитория **`github/octicons`**, лицензия **MIT** (<https://github.com/primer/octicons>, `icons/mark-github-24.svg`). Геометрия не изменялась, изменена только заливка на `#ffffff`. GitHub® и Octocat® — товарные знаки GitHub, Inc.; иконка используется как ссылка на профиль автора. |

Валидация: `tools/check_icons.gd` — 8/8 иконок загружаются через
`Image.load_svg_from_string`, рендер 24×24 viewBox без ошибок, вес ≤ 4 КБ.

---

## 3. Звук помех CRT (`assets/sounds/crt_static.ogg`)

Сгенерирован в проекте (не сторонняя запись), CC0 / public domain — см.
`assets/sounds/README.md` и генератор `tools/gen_crt_static.py`.
