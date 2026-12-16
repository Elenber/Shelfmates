extends RefCounted

var _path: String

func _init(path: String = "user://events.jsonl") -> void:
	_path = path

func event(name: String, data: Dictionary = {}) -> void:
	var mode: int = FileAccess.READ_WRITE if FileAccess.file_exists(_path) else FileAccess.WRITE
	var file := FileAccess.open(_path, mode)
	if file == null:
		push_warning("Cannot open event log: " + _path)
		return
	file.seek_end()
	var record: Dictionary = data.duplicate()
	record.t = Time.get_unix_time_from_system()
	record.event = name
	file.store_line(JSON.stringify(record))
	file.close()
