extends RefCounted

var _path: String
var last_active := -600.0

func _init(path: String = "user://events.jsonl") -> void:
	_path = path

func active(now: float) -> bool:
	if now - last_active < 600.0:
		var offset: int = Time.get_time_zone_from_system().bias * 60
		if floor((now + offset) / 86400.0) == floor((last_active + offset) / 86400.0):
			return false
	last_active = now
	event("active", {}, now)
	return true

func event(name: String, data: Dictionary = {}, now := Time.get_unix_time_from_system()) -> void:
	var mode: int = FileAccess.READ_WRITE if FileAccess.file_exists(_path) else FileAccess.WRITE
	var file := FileAccess.open(_path, mode)
	if file == null:
		push_warning("Cannot open event log: " + _path)
		return
	file.seek_end()
	var record: Dictionary = data.duplicate()
	record.t = now
	record.event = name
	# Keep rapid consecutive merges distinct when reports deduplicate by (t, event).
	file.store_line(JSON.stringify(record, "", true, true))
	file.close()
