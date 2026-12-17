extends RefCounted

static func save_game(path: String, state: Dictionary, now_unix: float) -> bool:
	return write_json(path, {"state": state, "saved_at": now_unix})

static func write_json(path: String, data: Dictionary) -> bool:
	var temp: String = path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "", true, true))
	file.flush()
	var ok: bool = file.get_error() == OK
	file.close()
	if ok and DirAccess.rename_absolute(temp, path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false

static func load_game(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	var value: Variant = json.data
	if not value is Dictionary or not value.get("state") is Dictionary:
		return {}
	if typeof(value.get("saved_at")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value.saved_at):
		return {}
	return {"state": value.state, "saved_at": float(value.saved_at)}
