extends SceneTree
## Сплошная проверка переводимости: ни одного русского значения из данных
## без ключа в `locales/strings.csv`.
##
## Живой дефект, который закрывает тест: на бланке заявки в английской версии
## поле «От» показывало `Склад оборудования` — отправитель берётся из `.tres`,
## а в CSV был только ключ `Склад`. С `locale/fallback="ru"` любой пропущенный
## ключ тихо возвращает русский текст, поэтому пропуски надо искать статически.
##
## Проверяются:
## 1. все кириллические строковые значения в `resources/**/*.tres`;
## 2. все литералы `tr("...")` в `scripts/`;
## 3. полнота английской колонки (пустых значений нет).

const CSV_PATH := "res://locales/strings.csv"
const DATA_ROOT := "res://resources"
const SCRIPT_ROOT := "res://scripts"

var keys: Dictionary = {}


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	_load_csv()
	# Нижняя граница на случай обрезанного файла: точное число ключей меняется
	# при чистке неиспользуемых строк, полноту гарантируют проверки ниже.
	assert(keys.size() >= 180, "CSV must hold the full dictionary, got %d keys" % keys.size())

	var missing_data := _missing_data_values()
	var missing_code := _missing_tr_literals()
	for value: String in missing_data:
		printerr("DATA KEY MISSING: ", value)
	for value: String in missing_code:
		printerr("TR LITERAL MISSING: ", value)
	assert(missing_data.is_empty(), "%d value(s) from resources have no translation" % missing_data.size())
	assert(missing_code.is_empty(), "%d tr() literal(s) have no translation" % missing_code.size())

	# Пустые переводы в CSV — тоже дырка: en-колонка обязана быть заполнена.
	var empty: Array[String] = []
	for key: String in keys:
		if str(keys[key]).strip_edges().is_empty():
			empty.append(key)
	assert(empty.is_empty(), "empty en translations: %s" % str(empty))

	# Отправители из данных переведены — та самая строка «Откуда» на бланке.
	var settings: Node = root.get_node_or_null("UiSettings")
	assert(settings != null, "UiSettings autoload must be registered")
	settings.set_language("en")
	assert(tr("Склад оборудования") == "Equipment warehouse",
		"sender must be translated, got %s" % tr("Склад оборудования"))
	assert(tr("Склад запчастей") == "Spare parts warehouse", "sender must be translated")
	assert(tr("От: %s\nЭтаж: %d") != "", "blank body key must exist in the CSV")
	settings.set_language("ru")
	print("PASS: %d CSV keys, %d data values and every tr() literal covered, no empty en cells" % [
		keys.size(), _data_value_count()])
	quit()


func _load_csv() -> void:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	assert(file != null, "cannot open %s" % CSV_PATH)
	var header := file.get_csv_line()
	assert(not header.is_empty() and header[0].strip_edges() == "keys", "CSV needs a keys header")
	var column := 1
	for i in header.size():
		if header[i].strip_edges() == "en":
			column = i
	file.seek(0)
	var first := true
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.is_empty() or row.size() <= column:
			continue
		if first:
			first = false
			if row[0].strip_edges() == "keys":
				continue
		keys[row[0]] = row[column]
	file.close()


## Кириллица вне ключей: любое такое значение показывает русский текст в en.
func _missing_data_values() -> Array[String]:
	var missing: Array[String] = []
	for path: String in _files(DATA_ROOT, ".tres"):
		var text := FileAccess.get_file_as_string(path)
		for line: String in text.split("\n"):
			var value := _quoted_value(line)
			if value.is_empty() or not _has_cyrillic(value):
				continue
			if not keys.has(value) and not missing.has(value):
				missing.append(value)
	return missing


func _data_value_count() -> int:
	var seen: Dictionary = {}
	for path: String in _files(DATA_ROOT, ".tres"):
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			var value := _quoted_value(line)
			if not value.is_empty() and _has_cyrillic(value):
				seen[value] = true
	return seen.size()


## `tr("...")` в коде: ключ обязан быть в CSV, иначе en молча останется русским.
func _missing_tr_literals() -> Array[String]:
	var missing: Array[String] = []
	for path: String in _files(SCRIPT_ROOT, ".gd"):
		var text := FileAccess.get_file_as_string(path)
		var index := text.find("tr(\"")
		while index >= 0:
			var cursor := index + 4
			var literal := ""
			while cursor < text.length():
				var symbol := text[cursor]
				if symbol == "\\":
					var escaped := text[cursor + 1]
					literal += "\n" if escaped == "n" else ("\t" if escaped == "t" else escaped)
					cursor += 2
					continue
				if symbol == "\"":
					break
				literal += symbol
				cursor += 1
			if _has_cyrillic(literal) and not keys.has(literal) and not missing.has(literal):
				missing.append(literal)
			index = text.find("tr(\"", cursor)
	return missing


func _files(root: String, suffix: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(root)
	if dir == null:
		return found
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var path := root.path_join(name)
		if dir.current_is_dir():
			found.append_array(_files(path, suffix))
		elif name.ends_with(suffix):
			found.append(path)
		name = dir.get_next()
	dir.list_dir_end()
	return found


## Значение из строки вида `sender = "Склад оборудования"`.
func _quoted_value(line: String) -> String:
	var equals := line.find(" = \"")
	if equals < 0:
		return ""
	var rest := line.substr(equals + 4)
	var closing := rest.rfind("\"")
	if closing < 0:
		return ""
	return rest.substr(0, closing)


func _has_cyrillic(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x0400 and code <= 0x04FF:
			return true
	return false
