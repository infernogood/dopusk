extends SceneTree
## E1b: локализация ru/en.
##
## Проверяет `locales/strings.csv` (ключ = дословная русская строка, значение =
## английский перевод), сохранность параметров `%s/%d/%.1f/%02d`, работу `tr()`
## в обеих локалях и запасной путь `UiSettings` (CSV → `Translation` в рантайме).
##
## Запуск: `--headless --script tests/test_localization.gd`.

const CSV_PATH := "res://locales/strings.csv"

const ASCII_KEYS: Array[String] = [
	"МАССА:",
	"СМЕНА %d/%d",
	"ЭТАЖ: %d",
	"Получить заявку",
	"Продолжить",
	"Закрыть",
	"Верный допуск",
	"Без ошибок",
	"Оценка: ",
	"допустить",
	"Количество: заявлено %d, прибыло %d.",
	"СМЕНА ЗАВЕРШЕНА",
]

const UNKNOWN_KEY := "КЛЮЧ, КОТОРОГО НЕТ В ТАБЛИЦЕ"


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var rows := _read_csv()
	assert(rows.size() > 0, "locales/strings.csv must not be empty")
	_check_rows(rows)
	_check_english(rows)
	_check_russian(rows)
	_check_unknown_key()
	_check_missing_translation_fallback(rows)
	print("PASS: %d translation keys, en/ru locales, params kept, CSV fallback" % rows.size())
	quit()


## Читает CSV построчно через `FileAccess.get_csv_line()` — он корректно
## разбирает многострочные ключи в кавычках.
func _read_csv() -> Array:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	assert(file != null, "cannot open %s" % CSV_PATH)
	var header := file.get_csv_line()
	assert(header.size() == 2 and header[0].strip_edges() == "keys" and header[1].strip_edges() == "en",
		"header must be keys,en, got %s" % str(header))
	var rows: Array = []
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.is_empty() or (row.size() == 1 and row[0].is_empty()):
			continue
		assert(row.size() >= 2, "row without translation: %s" % str(row))
		rows.append({"key": row[0], "en": row[1]})
	file.close()
	return rows


func _check_rows(rows: Array) -> void:
	var seen := {}
	for row: Dictionary in rows:
		var key := str(row["key"])
		var value := str(row["en"])
		assert(not key.is_empty(), "empty CSV key")
		assert(not value.is_empty(), "missing en for key: %s" % key)
		assert(not seen.has(key), "duplicate CSV key: %s" % key)
		seen[key] = true
		assert(not _has_cyrillic(value), "en still has Cyrillic: %s" % key)
		assert(_params(key) == _params(value), "params lost in en for key: %s" % key)


func _check_english(rows: Array) -> void:
	TranslationServer.set_locale("en")
	assert(TranslationServer.get_locale().begins_with("en"), "locale must switch to en")
	var checked := 0
	for row: Dictionary in rows:
		var key := str(row["key"])
		var value := str(row["en"])
		assert(TranslationServer.translate(key) == value, "en lookup failed for key: %s" % key)
		assert(TranslationServer.translate(value) == value, "en value must be stable: %s" % value)
		if checked < rows.size():
			checked += 1
	assert(checked == rows.size())
	for key: String in ASCII_KEYS:
		var text := TranslationServer.translate(key)
		assert(not text.is_empty(), "empty en text for: %s" % key)
		assert(text != key, "en text equals ru key: %s" % key)
		assert(_is_ascii(text), "en text is not ASCII: %s -> %s" % [key, text])
	# Многострочный ключ остаётся многострочным и в переводе.
	var lift := TranslationServer.translate("ЛИФТ 01\nКАМЕРА 1")
	assert(lift.contains("\n") and lift == "LIFT 01\nCAMERA 1", "multiline key broken: %s" % lift)
	var mass := TranslationServer.translate("№ %s\nМЕСТ: %d")
	assert(mass.count("%s") == 1 and mass.count("%d") == 1 and mass.contains("\n"))


func _check_russian(rows: Array) -> void:
	TranslationServer.set_locale("ru")
	assert(TranslationServer.get_locale().begins_with("ru"), "locale must switch to ru")
	var russian := 0
	for row: Dictionary in rows:
		var key := str(row["key"])
		assert(TranslationServer.translate(key) == key, "ru must fall back to the key: %s" % key)
		if _has_cyrillic(key):
			russian += 1
	assert(russian > 100, "most keys must stay Russian in ru, got %d" % russian)
	for key: String in ASCII_KEYS:
		var text := TranslationServer.translate(key)
		assert(_has_cyrillic(text) or text == key, "ru text must stay Russian: %s" % key)


func _check_unknown_key() -> void:
	for locale: String in ["ru", "en"]:
		TranslationServer.set_locale(locale)
		assert(TranslationServer.translate(UNKNOWN_KEY) == UNKNOWN_KEY,
			"unknown key must return itself in %s" % locale)


## Критично для --headless: рантайм-фолбэк `UiSettings` из CSV без импорта.
func _check_missing_translation_fallback(rows: Array) -> void:
	var settings := root.get_node_or_null("UiSettings")
	assert(settings != null, "UiSettings autoload must be registered")
	settings.reset_translations()
	var rebuilt: Translation = settings._translation_from_csv()
	assert(rebuilt != null, "CSV fallback must build a Translation")
	assert(rebuilt.locale == "en")
	assert(rebuilt.get_message_count() == rows.size(),
		"CSV fallback message count %d != %d" % [rebuilt.get_message_count(), rows.size()])
	for row: Dictionary in rows:
		var key := str(row["key"])
		assert(rebuilt.get_message(key) == str(row["en"]), "CSV fallback lost key: %s" % key)
	TranslationServer.add_translation(rebuilt)
	TranslationServer.set_locale("en")
	assert(TranslationServer.translate("Закрыть") == "Close", "fallback translation is not applied")
	TranslationServer.set_locale(settings.language)
	assert(settings.tr_key("Закрыть") == "Close" or settings.language != "en")


func _has_cyrillic(text: String) -> bool:
	var pattern := RegEx.new()
	pattern.compile("[А-Яа-яЁё]")
	return pattern.search(text) != null


func _is_ascii(text: String) -> bool:
	for i in text.length():
		if text.unicode_at(i) > 127:
			return false
	return true


## Параметры форматирования в порядке появления: %s, %d, %.1f, %02d, %%.
func _params(text: String) -> Array:
	var pattern := RegEx.new()
	pattern.compile("%(?:\\d+)?(?:\\.\\d+)?[sdf]|%%")
	var found: Array = []
	for match: RegExMatch in pattern.search_all(text):
		found.append(match.get_string())
	return found
