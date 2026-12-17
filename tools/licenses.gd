extends SceneTree
## Writes the notices a shipped build must carry: Godot and the libraries inside it.
## godot --headless --path . -s tools/licenses.gd -- <output file>

func _initialize() -> void:
	var lines := ["Shelfmates использует движок Godot Engine (https://godotengine.org).", "",
		Engine.get_license_text(), "", "Сторонние компоненты движка", ""]
	for component in Engine.get_copyright_info():
		lines.append(component.name)
		for part in component.parts:
			for holder in part.copyright:
				lines.append("    © " + holder)
			lines.append("    Лицензия: " + part.license)
		lines.append("")
	var texts: Dictionary = Engine.get_license_info()
	for name in texts:
		lines.append_array(["=== " + name + " ===", "", texts[name], ""])
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0] if not args.is_empty() else "res://build/LICENSES.txt", FileAccess.WRITE)
	if file == null:
		printerr("Cannot write the license file")
		quit(1)
		return
	file.store_string("\n".join(lines))
	file.close()
	quit()
