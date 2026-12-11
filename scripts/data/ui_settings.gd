extends Node
## Автозагрузка UiSettings: язык интерфейса и выбранный шрифт.
##
## Настройки живут в `user://settings.json` (на Авроре Sailjail разворачивает
## `user://` в каталог приложения, дополнительных разрешений не нужно).
## Файл пишется атомарно: временный `settings.tmp`, затем переименование —
## тот же приём, что в `scripts/data/save_service.gd`.
##
## Переводы подключаются двумя путями:
## 1. `res://locales/strings.csv` импортируется Godot в
##    `res://locales/strings.en.translation` (`--headless --import`), ресурс
##    загружается и отдаётся `TranslationServer.add_translation()`;
## 2. если ресурса нет (чистый экспорт без импорта, `--headless --script`) —
##    CSV читается через `FileAccess` и собирается `Translation` в рантайме.
##    Русская колонка в CSV отсутствует намеренно: `ru` работает как ключ
##    (`internationalization/locale/fallback="ru"` в `project.godot`).

const SETTINGS_PATH := "user://settings.json"
const SETTINGS_TMP_PATH := "user://settings.tmp"
const CSV_PATH := "res://locales/strings.csv"
const TRANSLATION_PATH := "res://locales/strings.en.translation"
const SUPPORTED_LANGUAGES: Array[String] = ["ru", "en"]
const SUPPORTED_FONTS: Array[String] = ["default", "pixel"]
const DEFAULT_LANGUAGE := "ru"
const DEFAULT_FONT := "default"

signal changed

var language: String = DEFAULT_LANGUAGE
var font: String = DEFAULT_FONT
var last_error: String = ""

var _en_translation: Translation = null


func _ready() -> void:
	_reload()
	# Автозагрузка живёт вне дерева сцены: держим её всегда активной.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_font()
	_apply_language(false)


## Читает `user://settings.json` (отсутствие файла — валидное состояние).
func _reload() -> void:
	language = DEFAULT_LANGUAGE
	font = DEFAULT_FONT
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		last_error = "cannot open %s (error %d)" % [SETTINGS_PATH, FileAccess.get_open_error()]
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		last_error = "invalid settings json"
		return
	var data := parsed as Dictionary
	var read_language := str(data.get("language", DEFAULT_LANGUAGE))
	var read_font := str(data.get("font", DEFAULT_FONT))
	language = read_language if read_language in SUPPORTED_LANGUAGES else DEFAULT_LANGUAGE
	font = read_font if read_font in SUPPORTED_FONTS else DEFAULT_FONT
	last_error = ""


## Переключает язык (`ru`/`en`) и сразу применяет его ко всему интерфейсу.
func set_language(code: String) -> void:
	# Невалидный код не должен молча сбрасывать язык: чужая ошибка не меняет настройку.
	if not (code in SUPPORTED_LANGUAGES):
		last_error = "unsupported language %s" % code
		return
	if code == language:
		_apply_language(false)
		return
	language = code
	save()
	_apply_language(true)


## Переключает семейство шрифта (`default`/`pixel`); шрифт применяет UiTheme.
func set_font(mode: String) -> void:
	if not (mode in SUPPORTED_FONTS):
		last_error = "unsupported font %s" % mode
		return
	if mode == font:
		_apply_font()
		return
	font = mode
	save()
	_apply_font()
	changed.emit()


## Глобальный шрифт по умолчанию.
## В `project.godot` прописан `gui/theme/custom_font = LiberationMono`, поэтому
## контролы без явного оверрайда (бланк заявки в SubViewport, метки CRT)
## оставались гладкими в пиксельном режиме. Держим фолбэк в соответствии
## с настройкой: любой новый Label/Button сразу получает нужное семейство.
func _apply_font() -> void:
	var body := UiTheme.fonts(font).get("sans") as Font
	if body != null:
		ThemeDB.fallback_font = body


## Сохраняет настройки атомарно: tmp + rename, с прямым фолбэком.
func save() -> bool:
	last_error = ""
	var data := {"language": language, "font": font}
	var file := FileAccess.open(SETTINGS_TMP_PATH, FileAccess.WRITE)
	if file == null:
		last_error = "cannot write %s (error %d)" % [SETTINGS_TMP_PATH, FileAccess.get_open_error()]
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		last_error = "cannot open user:// directory"
		return false
	if dir.file_exists("settings.json"):
		dir.remove("settings.json")
	var err := dir.rename("settings.tmp", "settings.json")
	if err != OK:
		var direct := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		if direct == null:
			last_error = "rename failed (%d) and direct write failed" % err
			return false
		direct.store_string(JSON.stringify(data, "\t"))
		direct.close()
		dir.remove("settings.tmp")
	return true


## true, когда активен английский интерфейс.
func is_english() -> bool:
	return TranslationServer.get_locale().begins_with("en")


## Обёртка над `tr()` для строк из данных/ресурсов — единая точка перевода.
func tr_key(text: String) -> String:
	return tr(text)


## Сбрасывает кэш подключённого перевода (нужно тестам и горячей перезагрузке).
func reset_translations() -> void:
	if _en_translation != null and TranslationServer.has_translation(_en_translation):
		TranslationServer.remove_translation(_en_translation)
	_en_translation = null


func _apply_language(emit: bool) -> void:
	TranslationServer.set_locale(language)
	_ensure_translation()
	if emit:
		changed.emit()


## Подключает английский перевод: сначала импортированный ресурс, затем CSV.
func _ensure_translation() -> void:
	if _en_translation != null:
		return
	var resource: Variant = null
	if ResourceLoader.exists(TRANSLATION_PATH):
		resource = load(TRANSLATION_PATH)
	if resource is Translation:
		_en_translation = resource as Translation
	else:
		_en_translation = _translation_from_csv()
	if _en_translation == null:
		return
	# Импортированный ресурс — OptimizedTranslation: у него нет текстов сообщений
	# (`get_message_count()` вернёт 0), поэтому пустоту проверяем только у CSV.
	TranslationServer.add_translation(_en_translation)


## Рантайм-фолбэк: собирает `Translation` из CSV без импорта Godot.
func _translation_from_csv() -> Translation:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	if file == null:
		last_error = "cannot open %s (error %d)" % [CSV_PATH, FileAccess.get_open_error()]
		return null
	var header := file.get_csv_line()
	var keyed := not header.is_empty() and header[0].strip_edges() == "keys"
	var column := 1
	if keyed:
		for i in header.size():
			if header[i].strip_edges() == "en":
				column = i
				break
	var translation := Translation.new()
	translation.locale = "en"
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.is_empty() or row.size() <= column:
			continue
		var key := row[0]
		var value := row[column]
		if key.is_empty() or value.is_empty():
			continue
		# Первая строка CSV — шапка; при отсутствии шапки она тоже пара ключ/значение.
		if not keyed and translation.get_message_count() == 0 and key.strip_edges() == "keys":
			continue
		translation.add_message(key, value)
	file.close()
	return translation
