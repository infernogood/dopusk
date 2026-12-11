extends Node
## Автозагрузка SaveService.
##
## Единственное место записи в проекте — `user://`. В песочнице Sailjail (ОС Аврора)
## этот путь разворачивается в `~/.local/share/<organization>/<name>`, поэтому
## дополнительных разрешений (`Permissions`) для сохранений не требуется.
## Каталог `res://` (в RPM — `/usr/share/<package>`) доступен только для чтения.

const SESSION_PATH := "user://session.json"
const SESSION_TMP_PATH := "user://session.tmp"
const FORMAT_VERSION := 1

var last_error: String = ""


## Сохраняет снимок текущей смены. Вызывается при сворачивании приложения
## и при ручной паузе. Возвращает true, если файл записан.
func save_session(shift: ShiftController) -> bool:
	if shift == null:
		last_error = "shift is null"
		return false
	var data := {
		"version": FORMAT_VERSION,
		"saved_at": Time.get_datetime_string_from_system(true),
		"shift_number": shift.shift_number,
		"request_index": shift.index,
		"score": shift.score,
		"phase": int(shift.phase),
		"document_ready": shift.document_ready,
		"closing_call_pending": shift.closing_call_pending,
		"passenger_present": shift.passenger_present,
		"decisions": shift.decisions.duplicate(),
		"journal": _journal_snapshot(shift.journal),
	}
	return _write_json(SESSION_PATH, data)


func has_session() -> bool:
	return FileAccess.file_exists(SESSION_PATH)


func load_session() -> Dictionary:
	if not has_session():
		return {}
	var file := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if file == null:
		last_error = "cannot open %s (error %d)" % [SESSION_PATH, FileAccess.get_open_error()]
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		last_error = "invalid session json"
		return {}
	var data := parsed as Dictionary
	if int(data.get("version", 0)) != FORMAT_VERSION:
		last_error = "unsupported session version %s" % str(data.get("version", "?"))
		return {}
	last_error = ""
	return data


func clear_session() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		last_error = "cannot open user:// directory"
		return
	if dir.file_exists("session.json"):
		dir.remove("session.json")
	if dir.file_exists("session.tmp"):
		dir.remove("session.tmp")
	last_error = ""


## Абсолютный путь к файлу сессии — для диагностики и тестов.
func session_path() -> String:
	return ProjectSettings.globalize_path(SESSION_PATH)


func _journal_snapshot(journal: Array[DeliveryRecord]) -> Array:
	var rows: Array = []
	for record: DeliveryRecord in journal:
		if record == null or record.request == null:
			continue
		rows.append({
			"request_id": record.request.request_id,
			"allowed": record.allowed,
			"correct": record.correct,
			"completed": record.completed,
			"reasons": Array(record.reasons),
		})
	return rows


func _write_json(path: String, data: Dictionary) -> bool:
	last_error = ""
	var file := FileAccess.open(SESSION_TMP_PATH, FileAccess.WRITE)
	if file == null:
		last_error = "cannot write %s (error %d)" % [SESSION_TMP_PATH, FileAccess.get_open_error()]
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		last_error = "cannot open user:// directory"
		return false
	if dir.file_exists("session.json"):
		dir.remove("session.json")
	var err := dir.rename("session.tmp", "session.json")
	if err != OK:
		# Запасной путь: прямая запись, если ФС не поддерживает переименование.
		var direct := FileAccess.open(path, FileAccess.WRITE)
		if direct == null:
			last_error = "rename failed (%d) and direct write failed" % err
			return false
		direct.store_string(JSON.stringify(data, "\t"))
		direct.close()
		dir.remove("session.tmp")
	return true
