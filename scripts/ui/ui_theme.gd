class_name UiTheme
extends RefCounted
## Единая фабрика стилей интерфейса «Допуска».
##
## Все окна, кнопки, бейджи и линейки собираются здесь, чтобы главное меню,
## HUD, пауза, журнал и окно телефона выглядели как один интерфейс.
##
## Ограничения ОС Аврора:
## * только `StyleBoxFlat` (радиус 8, альфа 0.72–0.85, рамка 1 px);
## * только `.ttf` из `res://assets/fonts/` — `SystemFont` запрещён, потому что
##   шаблоны собираются с `fontconfig=no`;
## * все размеры умножаются на `ui_scale` (базовый вьюпорт 1280×800),
##   минимальная сенсорная цель — 48 dp.

const INK := Color("eeeeec")
const MUTED := Color("a3a3a0")
const HOVER_EDGE := Color("aaaaa3")
const FRAME := Color("50504b")
const FRAME_SOFT := Color("62625e")
const BASE_VIEWPORT := Vector2(1280.0, 800.0)
## Минимальная сенсорная цель в базовых пикселях (48 dp на устройстве).
const MIN_TOUCH := 48.0
const RADIUS := 8
const WINDOW_ALPHA := 0.78

const MONO_FONT_PATH := "res://assets/fonts/LiberationMono-Regular.ttf"
const SANS_FONT_PATH := "res://assets/fonts/LiberationSans-Regular.ttf"
const BOLD_FONT_PATH := "res://assets/fonts/LiberationSans-Bold.ttf"
const PIXEL_FONT_PATH := "res://assets/fonts/TerminusTTF-Regular.ttf"
const PIXEL_BOLD_FONT_PATH := "res://assets/fonts/TerminusTTF-Bold.ttf"

## Порядок аварийного поиска шрифта: только реальные файлы проекта.
const FONT_CHAIN: Array[String] = [
	MONO_FONT_PATH,
	SANS_FONT_PATH,
	BOLD_FONT_PATH,
	PIXEL_FONT_PATH,
	PIXEL_BOLD_FONT_PATH,
]

## Подписи переключателя шрифтов — тоже ключи локализации.
const FONT_LABEL_DEFAULT := "Дефолтный (Liberation Sans / Mono)"
const FONT_LABEL_PIXEL := "Пиксельный (Terminus TTF)"

static var _cache: Dictionary = {}


## Загруженный `FontFile` по пути; null, если файла нет.
static func font_file(path: String) -> Font:
	if _cache.has(path):
		return _cache[path] as Font
	var font: Font = null
	if ResourceLoader.exists(path):
		var resource: Variant = load(path)
		if resource is Font:
			font = resource as Font
	_cache[path] = font
	return font


## Первый доступный шрифт из цепочки — предсказуемый аварийный вариант без
## системных шрифтов (на Авроре `SystemFont` может не найтись).
static func fallback_font() -> Font:
	for path: String in FONT_CHAIN:
		var font := font_file(path)
		if font != null:
			return font
	return null


## Набор шрифтов для режима `default` (Liberation) или `pixel` (Terminus).
## Возвращает `{mono, sans, bold}`; отсутствующий файл подменяется ближайшим
## из `res://`, поэтому падения из-за незавершённого импорта не будет.
## В режиме `pixel` ВСЕ три роли — Terminus: иначе текст, который рисуется
## темой по умолчанию (карточка задачи, пауза, модальные окна, бланк заявки),
## оставался гладким при пиксельном HUD.
static func fonts(mode: String) -> Dictionary:
	var pixel := mode == "pixel"
	var mono_path := PIXEL_FONT_PATH if pixel else MONO_FONT_PATH
	var bold_path := PIXEL_BOLD_FONT_PATH if pixel else BOLD_FONT_PATH
	var sans_path := PIXEL_FONT_PATH if pixel else SANS_FONT_PATH
	var mono := _or_fallback(font_file(mono_path))
	var bold := _or_fallback(font_file(bold_path))
	return {
		"mono": mono,
		"sans": _or_fallback(font_file(sans_path)),
		"bold": bold if bold != null else mono,
	}


## Подпись режима шрифта для окна настроек (ключ локализации).
static func font_label(mode: String) -> String:
	return FONT_LABEL_PIXEL if mode == "pixel" else FONT_LABEL_DEFAULT


static func _or_fallback(font: Font) -> Font:
	return font if font != null else fallback_font()


## Масштаб интерфейса от размера вьюпорта (как в `OperatorUI._refresh_metrics`).
static func scale_for(viewport_size: Vector2) -> float:
	return clampf(maxf(viewport_size.x / BASE_VIEWPORT.x, viewport_size.y / BASE_VIEWPORT.y), 0.85, 1.5)


## Отступы безопасной зоны в координатах вьюпорта.
## На десктопном Linux `DisplayServer` часто возвращает пустой Rect2 или зону
## всего монитора — тогда отступы нулевые (окно не полноэкранное).
static func safe_insets(viewport_size: Vector2) -> Dictionary:
	var empty := {"l": 0.0, "t": 0.0, "r": 0.0, "b": 0.0}
	var win := DisplayServer.window_get_size()
	var safe_area := DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0 or safe_area.size.x <= 0 or safe_area.size.y <= 0:
		return empty
	var screen := DisplayServer.screen_get_size()
	if screen.x > 0 and screen.y > 0 and (win.x < screen.x - 2 or win.y < screen.y - 2):
		return empty
	var sx := viewport_size.x / maxf(1.0, float(win.x))
	var sy := viewport_size.y / maxf(1.0, float(win.y))
	return {
		"l": maxf(0.0, float(safe_area.position.x) * sx),
		"t": maxf(0.0, float(safe_area.position.y) * sy),
		"r": maxf(0.0, float(win.x - safe_area.end.x) * sx),
		"b": maxf(0.0, float(win.y - safe_area.end.y) * sy),
	}


## Стиль окна/карточки: полупрозрачная подложка, рамка 1 px, радиус 8.
static func window(
	fill: Color = Color(0.075, 0.075, 0.072, WINDOW_ALPHA),
	edge: Color = FRAME,
	padding: float = 16.0,
	scale: float = 1.0,
	radius: int = RADIUS
) -> StyleBoxFlat:
	return _surface(fill, edge, radius, padding, scale)


## Стиль кнопки для конкретного состояния.
## normal — тихая подложка, hover — светлая рамка, pressed — затемнение,
## focus — рамка INK на прозрачном фоне (без двойной заливки).
static func button(state: String, scale: float = 1.0, padding: float = 14.0, radius: int = RADIUS) -> StyleBoxFlat:
	var fill := Color(0.16, 0.16, 0.155, 0.78)
	var edge := FRAME_SOFT
	match state:
		"hover", "hover_pressed":
			fill = Color(0.22, 0.22, 0.21, 0.86)
			edge = HOVER_EDGE
		"pressed":
			fill = Color(0.09, 0.09, 0.088, 0.9)
			edge = INK
		"focus":
			fill = Color(0, 0, 0, 0)
			edge = INK
		"disabled":
			fill = Color(0.12, 0.12, 0.118, 0.6)
			edge = Color("383836")
	var style := _surface(fill, edge, radius, padding, scale)
	if state == "focus":
		style.set_border_width_all(2)
	return style


## Применяет полный набор состояний к кнопке (все состояния с одинаковыми
## отступами, чтобы подпись не «дёргалась» при наведении).
static func style_button(target: Button, scale: float = 1.0, padding: float = 14.0, radius: int = RADIUS) -> void:
	if target == null:
		return
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		target.add_theme_stylebox_override(state, button(state, scale, padding, radius))


## Стиль бейджа с иконкой.
static func badge(scale: float = 1.0, side: float = 52.0) -> StyleBoxFlat:
	return _surface(Color(0.19, 0.19, 0.18, 0.85), Color("55554f"), 9, 10, scale)


## Тонкая линейка-разделитель.
static func rule(thickness: int = 1, alpha: float = 0.45) -> StyleBoxLine:
	var style := StyleBoxLine.new()
	style.color = Color(0.5, 0.5, 0.48, alpha)
	style.thickness = thickness
	return style


static func _surface(fill: Color, edge: Color, radius: int, padding: float, scale: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(maxi(0, radius))
	style.set_content_margin_all(maxi(1, int(round(padding * scale))))
	return style
