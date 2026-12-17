extends Node2D
## Desktop strip: machine, hopper tray, shelf. All rules live in economy.gd.

const Economy = preload("res://src/economy.gd")
const SaveStore = preload("res://src/save_store.gd")
const EventLog = preload("res://src/event_log.gd")
const Hints = preload("res://src/hints.gd")
const Sfx = preload("res://src/sfx.gd")
const Walkers = preload("res://src/walkers.gd")

const CARD := Rect2(122, 2, 166, 58)
const CARD_CENTER := Vector2(148, 31)
const SKILL := {"coins": "В команде: +жетоны", "speed": "В команде: капсулы чаще",
	"crumbs": "В команде: +крошки", "gold": "В команде: шанс золотой"}
const RARITY_NAME := {"common": "Обычная", "uncommon": "Необычная", "rare": "Редкая", "secret": "Секретная"}
const HINT_BOX := Rect2(122, 2, 166, 28)
const HINT_CLOSE := Rect2(268, 4, 18, 20)
const OPEN_ALL := Rect2(208, 64, 77, 16)
const TEAM_BUTTON := Rect2(260, 138, 54, 18)
const UPGRADE_BUTTON := Rect2(358, 138, 60, 18)
const MINIMIZE := Rect2(440, 138, 16, 18)
const BASE := Vector2i(480, 160)
## Project name before the rename; user:// is named after the project.
const OLD_USER_DIR := "Капсульная полка"
const SCALES := [1.0, 1.5, 2.0]
const SHAPE_EFFECTS := [Vector2(0, 0), Vector2(290, 0), Vector2(290, 30), Vector2(480, 30),
	Vector2(480, 160), Vector2(0, 160)]
const GLOBE := Vector2(60, 54)
const GLOBE_RADIUS := 49.0
## Capsules at rest: a heap on the bottom of the glass, lower ones first.
const GLOBE_PILE: Array[Vector2] = [
	Vector2(52, 92), Vector2(68, 92), Vector2(37, 85.5), Vector2(83, 85.5), Vector2(26.5, 73.5), Vector2(93.5, 73.5),
	Vector2(52, 78), Vector2(68, 78), Vector2(39.5, 69.5), Vector2(80.5, 69),
	Vector2(33, 58), Vector2(49, 64.5), Vector2(65, 63), Vector2(83, 57.5)]
const UPGRADES := [["motor", "Мотор"], ["hopper", "Бункер"], ["opener", "Автооткрывашка"], ["luck", "Удача"], ["sign", "Вывеска"]]

const INK := Color("2b2038")
const PAPER := Color("fff4e0")
const PANEL := Color("5b4b8a")
const PANEL_DARK := Color("3d3163")
const ACCENT := Color("ff6b6b")
const GOLD := Color("ffd23f")
const ROLE := {"coins": "жетоны", "speed": "скорость", "crumbs": "крошки", "gold": "золото"}
const ROLE_COLOR := {"coins": GOLD, "speed": Color("9ad1ff"), "crumbs": Color("4ecdc4"), "gold": Color("ff95db")}
const COMBO := {"Бригада": "Бригада ×1,5", "Мастера на все руки": "Разные умения ×1,25", "Земляки": "Земляки +10%"}
const RARITY := {"common": Color("9ad1d4"), "uncommon": Color("7bd389"), "rare": Color("ff9f43"), "secret": Color("ff5fd2")}
const CAPSULE_COLORS := [Color("ff6b6b"), Color("4ecdc4"), Color("ffd23f"), Color("a78bfa"), Color("7bd389")]

var eco: Economy
var balance: Dictionary = {}
var series: Array = []
var figures: Dictionary = {}  # id -> {name, rarity, texture, series}
var event_log: EventLog
var hints: Hints
var forced_hint := ""
var hint := ""
var hint_start := 0.0
var sfx: Sfx
var font: Font

var save_path := "user://save.json"
var settings_path := "user://settings.json"
var log_path := "user://events.jsonl"
var settings := {"rest_reminders": true, "scale": 0, "sound": true, "screen": -1, "placed": false, "x": 0, "y": 0}

var panel := ""
var rest_focus := 0  # Completed focus duration, or zero for an hourly reminder.
var rest_reward := 0
var active_seconds := 0.0
var snoozed := false
var team_series := 0
var book := false
var guest_announced := false
var team_messages: Array[String] = []
var first_insert_pending := false
var print_id := ""
var shown_series := 0
var hits: Array = []  # [Rect2, Callable], rebuilt on every draw
var particles: Array = []
var reveal: Dictionary = {}
var open_queue := 0
var merge_queue: Array = []
var merge_wait := 0.0
var queue_wait := 0.0
var toast := ""
var toast_time := 0.0
var glow := 0.0
var crank_angle := 0.0
var crank_target := 0.0
var drops := 0  # capsules still falling into the tray after an absence
var drop_wait := 0.0
var last_unix := 0.0
var autosave := 0.0
var redraw_wait := 0.0
var was_full := false
var series_arrived := false
var done_series: Dictionary = {}
var dragging := false
var drag_offset := Vector2i.ZERO
var shape_mode := 0
var walkers := Walkers.new()
var walker_layer := Node2D.new()
var shot_path := ""
var demo := false
var decor: Array = []
var gold_textures: Dictionary = {}

const MACHINE_COLORS := {"machine_red": Color("ff6b6b"), "machine_mint": Color("3fbf9f"),
	"machine_pink": Color("ff83b8"), "machine_emerald": Color("00976e"),
	"machine_night": Color("31407a"), "machine_gold": Color("e0a100")}
const THEMES := {"theme_violet": [Color("5b4b8a"), Color("3d3163")], "theme_forest": [Color("3f7a55"), Color("28533a")],
	"theme_chocolate": [Color("955b43"), Color("522e29")], "theme_midnight": [Color("34396b"), Color("161935")],
	"theme_ocean": [Color("2f6f9f"), Color("1f4a73")], "theme_sunset": [Color("a4506b"), Color("6e2f52")]}
var instance_lock := TCPServer.new()
var save_failed := false
var save_blocked := false
var demo_panel := ""
var demo_series := 0
var anim_demo := false
var demo_step := 0
var clock := 0.0
var motion_rng := RandomNumberGenerator.new()
var next_move := 2.0
var move_id := ""
var move_start := -1.0
var wiggle := false
var glint_start := -1.0
var next_wiggle := 5.0
var tray_start := -1.0
var arrivals: Dictionary = {}
var drop_start := -1.0
var crank_start := -1.0
var pressed := Rect2()
var press_start := -1.0
var panel_start := -1.0
var panel_offset := Vector2.ZERO
var was_moving := false
var normal_fps := 0


func _ready() -> void:
	normal_fps = Engine.max_fps
	_read_args()
	# A second copy would overwrite the first one's save. A local port works as a lock.
	if save_path == "user://save.json" and instance_lock.listen(47613, "127.0.0.1") != OK:
		set_process(false)
		set_process_unhandled_input(false)
		get_tree().quit()
		return
	_adopt_old_save()
	font = SystemFont.new()
	(font as SystemFont).font_names = PackedStringArray(["Segoe UI", "Arial"])
	(font as SystemFont).font_weight = 700
	get_viewport().transparent_bg = true
	get_tree().auto_accept_quit = false

	_load_data()
	event_log = EventLog.new(log_path)
	sfx = Sfx.new()
	add_child(sfx)
	_load_settings()
	var install: Variant = settings.get("install_id")
	if not install is String or install.length() != 16 or install.hex_decode().size() != 8:
		settings.install_id = Crypto.new().generate_random_bytes(8).hex_encode()
		_save_settings()
	sfx.enabled = bool(settings.sound)

	balance = _read_json("res://data/balance.json")
	decor = _read_json("res://data/decor.json")
	if anim_demo:
		seed(6006)
		motion_rng.seed = 6006
	eco = Economy.new(balance, series, 6006 if anim_demo else 0, decor)
	var saved := {} if anim_demo else SaveStore.load_game(save_path)
	last_unix = Time.get_unix_time_from_system()
	event_log.event("session_start", {"version": ProjectSettings.get_setting("application/config/version"),
		"install": settings.install_id})
	if typeof(settings.get("last_active")) in [TYPE_INT, TYPE_FLOAT] and is_finite(settings.last_active):
		event_log.last_active = settings.last_active
	hints = Hints.new(settings, not saved.is_empty(), demo, forced_hint)
	if not demo and not settings.get("hints") is Array:
		settings.hints = hints.done
		_save_settings()
	var broken := not anim_demo and saved.is_empty() and FileAccess.file_exists(save_path)
	if broken:
		var backup := "%s.broken-%d" % [save_path, int(last_unix)]
		save_blocked = FileAccess.file_exists(backup) or DirAccess.rename_absolute(save_path, backup) != OK
	if not saved.is_empty():
		eco.from_dict(saved.state)
		guest_announced = not eco.guest.is_empty()
		_come_back(maxf(0.0, last_unix - float(saved.saved_at)))
	if not demo:
		var migrate := not settings.get("inserts") is Array
		settings.inserts = Hints.shown_inserts(settings, not saved.is_empty(), eco.series_index)
		if migrate:
			_save_settings()
	_update_day()
	var gift := eco.grant_starter()
	if gift > 0:
		drops += gift
		_say("Подарок на старт: %d капсул" % gift, 4.0)
	shown_series = eco.machine_series
	for i in series.size():
		if eco.is_series_complete(i):
			done_series[i] = true
	was_full = eco.hopper >= eco.capacity()

	if demo:
		_fill_demo()
	else:
		_update_focus(last_unix, 0.0)
	if hints.preview != "":
		toast_time = 0.0
		drops = 0
	if save_blocked:
		_say("Сохранение не прочиталось и не будет перезаписано. Закройте игру и напишите автору", 15.0)
	elif broken:
		_say("Сохранение не прочиталось, копия оставлена", 6.0)
	walkers.sync(eco.walker_ids())
	walker_layer.draw.connect(_draw_walkers)
	add_child(walker_layer)
	_apply_window()
	_add_tray_icon()
	if shot_path != "":
		_take_shot()


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			save_path = arg.trim_prefix("--save=")
			settings_path = save_path + ".settings"
			log_path = save_path + ".log"
		elif arg.begins_with("--shot="):
			shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--hint="):
			forced_hint = arg.trim_prefix("--hint=")
		elif arg == "--demo":
			demo = true
		elif arg == "--anim-demo":
			anim_demo = true
			demo = true
		elif arg.begins_with("--panel="):
			demo_panel = arg.trim_prefix("--panel=")
		elif arg.begins_with("--series="):
			demo_series = int(arg.trim_prefix("--series=")) - 1
	if demo and save_path == "user://save.json":
		save_path = "user://demo-save.json"
		settings_path = save_path + ".settings"
		log_path = save_path + ".log"


## Brings the files over once from the folder of the old project name.
func _adopt_old_save() -> void:
	if save_path != "user://save.json" or FileAccess.file_exists(save_path):
		return
	var old := OS.get_user_data_dir().get_base_dir().path_join(OLD_USER_DIR)
	# The save goes last: an interrupted copy is repeated on the next start.
	for file in ["settings.json", "events.jsonl", "save.json"]:
		if FileAccess.file_exists(old.path_join(file)):
			DirAccess.copy_absolute(old.path_join(file), "user://" + file)


func _texture(path: String) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string(FileAccess.get_file_as_string(path), 2.0)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _form(id: String) -> int:
	return maxi(1, eco.form_of(id))


func _name(id: String) -> String:
	var names: Array = figures[id].names
	return names[mini(_form(id), names.size()) - 1]


func _sprite(id: String, form := 0) -> Texture2D:
	var wanted := form if form > 0 else _form(id)
	return _gold(id, wanted) if eco.is_golden(id) else _sprite_plain(id, wanted)


func _sprite_plain(id: String, form: int) -> Texture2D:
	var textures: Array = figures[id].textures
	return textures[mini(form if form > 0 else _form(id), textures.size()) - 1]


## Gold version of a figure, made from the normal art on first use: brightness
## is mapped to a gold ramp, so outlines stay dark.
func _gold(id: String, form: int) -> Texture2D:
	var key := "%s_%d" % [id, form]
	if not gold_textures.has(key):
		var image: Image = _sprite_plain(id, form).get_image()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		var data := image.get_data()
		for i in range(0, data.size(), 4):
			if data[i + 3] == 0:
				continue
			var light := (data[i] * 0.3 + data[i + 1] * 0.55 + data[i + 2] * 0.15) / 255.0
			var tone := Color("3a2410").lerp(Color("e39b10"), clampf(light * 2.0, 0.0, 1.0))
			if light > 0.5:
				tone = Color("e39b10").lerp(Color("fff6b0"), (light - 0.5) * 2.0)
			data[i] = int(tone.r * 255.0)
			data[i + 1] = int(tone.g * 255.0)
			data[i + 2] = int(tone.b * 255.0)
		var gold := Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
		gold.generate_mipmaps()
		gold_textures[key] = ImageTexture.create_from_image(gold)
	return gold_textures[key]


func _short(value: float) -> String:
	if value >= 1e15:
		return "%.1fQ" % (value / 1e15)
	if value >= 1e12:
		return "%.1fT" % (value / 1e12)
	if value >= 1e9:
		return "%.1fB" % (value / 1e9)
	if value >= 1000000.0:
		return "%.1fM" % (value / 1000000.0)
	if value >= 10000.0:
		return "%.1fk" % (value / 1000.0)
	return "%d" % int(value)


func _active(slot: String, fallback: String) -> String:
	return str(eco.decor_active.get(slot, fallback))


func _theme_color(dark: bool) -> Color:
	return THEMES.get(_active("theme", "theme_violet"), THEMES.theme_violet)[1 if dark else 0]


func _sparkle(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(TAU * i / 8.0) * (radius if i % 2 == 0 else radius * 0.35))
	draw_colored_polygon(points, Color("fff6b0"))


func _read_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _load_data() -> void:
	for i in [1, 2, 3, 4]:
		var data: Dictionary = _read_json("res://data/series_%d.json" % i)
		series.append(data)
		for f in data.figures:
			var names: Array = [f.name]
			var textures: Array = [_texture(f.sprite)]
			for form in f.get("forms", []):
				names.append(form.name)
				textures.append(_texture(form.sprite))
			figures[f.id] = {"names": names, "textures": textures, "rarity": f.rarity, "series": i - 1,
				"about": f.get("about", "")}
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


# --- window ---------------------------------------------------------------

func _load_settings() -> void:
	if FileAccess.file_exists(settings_path):
		var data: Variant = _read_json(settings_path)
		if data is Dictionary:
			settings.merge(data, true)
			if not settings.rest_reminders is bool:
				settings.rest_reminders = true


func _save_settings() -> void:
	if not SaveStore.write_json(settings_path, settings):
		push_warning("Cannot save settings: " + settings_path)


func _scale() -> float:
	return SCALES[clampi(int(settings.scale), 0, SCALES.size() - 1)]


func _apply_window() -> void:
	var win := get_window()
	var size := Vector2i(Vector2(BASE) * _scale())
	var screen := int(settings.screen)
	if screen < 0 or screen >= DisplayServer.get_screen_count():
		screen = DisplayServer.get_primary_screen()
	var area := DisplayServer.screen_get_usable_rect(screen)
	var pos := Vector2i(int(settings.x), int(settings.y))
	if not bool(settings.placed) or not area.intersects(Rect2i(pos, size)):
		pos = area.end - size - Vector2i(8, 0)
	win.size = size
	win.position = pos
	_apply_shape(true)


## On Windows the passthrough polygon also clips drawing, so it grows while
## a panel or an effect needs the empty space.
func _apply_shape(force := false) -> void:
	var next := ""
	if panel == "" and reveal.is_empty() and toast_time <= 0.0 and drops == 0:
		next = hints.current(eco, shown_series)
	if next != hint:
		hint = next
		hint_start = clock
		force = true
		queue_redraw()
	var mode := 0
	if panel != "":
		mode = 2
	elif glow > 0.0 or not particles.is_empty() or reveal.get("golden", false):
		mode = 2
	elif not reveal.is_empty() or toast_time > 0.0:
		mode = 1
	if mode == shape_mode and not force and (mode != 0 or not walkers.dirty):
		return
	shape_mode = mode
	walker_layer.visible = mode == 0
	var points := PackedVector2Array()
	if mode != 2:
		var outline := PackedVector2Array(SHAPE_EFFECTS)
		if mode == 0:
			var boxes := walkers.boxes.duplicate()
			if hint != "":
				boxes.append(HINT_BOX)
			outline = Walkers.outline(boxes)
		for p in outline:
			points.append(p * _scale())
		if mode == 0:
			walkers.dirty = false
	get_window().mouse_passthrough_polygon = points


func _add_tray_icon() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			if Vector2(x - 15.5, y - 15.5).length() < 15.0:
				image.set_pixel(x, y, ACCENT if y < 16 else PAPER)
	var icon := StatusIndicator.new()
	icon.icon = ImageTexture.create_from_image(image)
	icon.tooltip = "Shelfmates — соседи по полке"
	icon.pressed.connect(func(_button: int, _pos: Vector2i) -> void: get_window().mode = Window.MODE_WINDOWED)
	add_child(icon)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	# The first failed save keeps the game open so the player can react; the next close exits.
	if not _save() and not save_failed:
		save_failed = true
		get_window().mode = Window.MODE_WINDOWED
		return
	event_log.event("session_end")
	get_tree().quit()


func _save() -> bool:
	if save_blocked or anim_demo:
		return true
	var ok := SaveStore.save_game(save_path, eco.to_dict(), Time.get_unix_time_from_system())
	if not ok:
		_say("Не удалось сохранить! Проверьте диск", 5.0)
	return ok


# --- time -----------------------------------------------------------------

## Time the game did not see: closed, or the computer was asleep.
func _come_back(seconds: float) -> void:
	var added := eco.advance_offline(seconds)
	if seconds >= 60.0:
		event_log.event("offline_return", {"hours": snappedf(seconds / 3600.0, 0.01), "capsules": added})
	if added > 0:
		drops = added
		_say("Пока вас не было: +%d" % added, 3.0)


func _update_day() -> void:
	var today := Time.get_date_string_from_system()
	if today == eco.current_day and not eco.first_day.is_empty():
		return
	var waiting := eco.series_wait() > 0
	eco.set_day(today)
	series_arrived = waiting and eco.can_advance_series()
	queue_redraw()


func _reset_reminder() -> void:
	active_seconds = 0.0
	snoozed = false


func _show_rest(minutes: int, capsules: int) -> void:
	_reset_reminder()
	rest_focus = minutes
	rest_reward = capsules
	if get_window().mode == Window.MODE_MINIMIZED:
		get_window().mode = Window.MODE_WINDOWED
	hits.clear()
	panel = "rest"
	panel_start = clock
	queue_redraw()


func _update_focus(now: float, passed: float) -> void:
	if passed > 300.0:
		_reset_reminder()
	if eco.focus_end > 0:
		if now >= eco.focus_end:
			var minutes := eco.focus_minutes
			var reward := eco.finish_focus(now)
			_save()
			event_log.event("focus_done", {"minutes": minutes, "capsules": reward.capsules})
			for result in reward.opened:
				_show_result(result, false)
			drops += reward.capsules - reward.opened.size()
			glow = 1.2
			sfx.play("chime")
			_show_rest(minutes, reward.capsules)
	elif eco.break_end > 0:
		if now >= eco.break_end:
			_end_break(true)
	elif settings.rest_reminders and panel != "rest" and passed <= 300.0:
		active_seconds += maxf(0.0, passed)
		var interval: float = balance.focus.snooze_minutes if snoozed else balance.focus.reminder_minutes
		if active_seconds >= interval * 60:
			_show_rest(0, 0)
			event_log.event("rest_reminder")


func _start_focus(minutes: int) -> void:
	eco.start_focus(minutes, Time.get_unix_time_from_system())
	_save()
	event_log.event("focus_start", {"minutes": minutes})
	panel = ""


func _cancel_focus() -> void:
	var now := Time.get_unix_time_from_system()
	if now >= eco.focus_end:
		_update_day()
		_update_focus(now, 0.0)
		return
	var left := ceili(eco.focus_end - now)
	eco.cancel_focus()
	_save()
	event_log.event("focus_cancel", {"left": left})
	panel = ""


func _break_minutes() -> int:
	var index: int = balance.focus.minutes.find(float(rest_focus)) if rest_focus else 0
	return int(balance.focus.breaks[index])


func _start_break() -> void:
	var minutes := _break_minutes()
	eco.start_break(minutes, Time.get_unix_time_from_system())
	_save()
	event_log.event("break_start", {"minutes": minutes, "source": "focus" if rest_focus else "reminder"})
	panel = ""


func _end_break(finished := false) -> void:
	eco.cancel_break()
	_reset_reminder()
	_save()
	event_log.event("break_done")
	if panel == "focus":
		panel = ""
		hits.clear()
	if finished:
		if get_window().mode == Window.MODE_MINIMIZED:
			get_window().mode = Window.MODE_WINDOWED
		sfx.play("chime")
		var message := "Перерыв окончен. Снова за дело?"
		if panel in ["level", "print", "insert"] or (panel == "" and not reveal.is_empty()):
			team_messages.push_front(message)
		else:
			_say(message, 4.0)
	queue_redraw()


func _snooze() -> void:
	snoozed = true
	active_seconds = 0.0
	panel = ""
	event_log.event("rest_snooze")


func _toggle_reminders() -> void:
	settings.rest_reminders = not settings.rest_reminders
	_reset_reminder()
	_save_settings()


func _process(delta: float) -> void:
	clock += delta
	if anim_demo:
		_play_demo()
	var now := Time.get_unix_time_from_system()
	if floori(now) != floori(last_unix):
		_update_day()
	var passed := delta if anim_demo else now - last_unix
	last_unix = now
	if passed > 120.0:
		_come_back(passed)
	else:
		var step := eco.advance(maxf(0.0, passed))
		if step.capsules_added > 0:
			_arrive(step.capsules_added)
			sfx.play("drop")
		for result in step.opened:
			_show_result(result, false)

	_update_focus(now, passed)
	if open_queue > 0 and not (reveal.get("merged", false) or reveal.get("golden", false)):
		queue_wait -= delta
		if queue_wait <= 0.0:
			queue_wait = 0.2
			open_queue -= 1
			_open_one(true)
	if not merge_queue.is_empty() and panel == "" and not reveal.get("golden", false):
		merge_wait -= delta
		if merge_wait <= 0.0:
			merge_wait = 0.9
			var id: String = merge_queue.pop_front()
			_merge(id)
			if eco.can_merge(id):
				merge_queue.append(id)
	if drops > 0 and panel != "rest":
		drop_wait -= delta
		if drop_wait <= 0.0:
			drop_wait = 0.07
			drops -= 1
			_arrive()
			sfx.play("drop")

	var full := eco.hopper >= eco.capacity()
	if full and not was_full:
		event_log.event("hopper_full")
	was_full = full

	autosave += delta
	if autosave >= 10.0:
		autosave = 0.0
		_save()

	if dragging:
		get_window().position = DisplayServer.mouse_get_position() - drag_offset

	if series_arrived and toast_time <= 0.0 and panel == "" and reveal.is_empty():
		series_arrived = false
		_say("Приехала новая серия!", 4.0)
		queue_redraw()
	_team_news()
	var moving := _animate(delta)
	if first_insert_pending and panel == "" and reveal.is_empty():
		_show_insert()
	if panel == "" and reveal.is_empty() and toast_time <= 0.0:
		_announce_level()
	if panel == "" and reveal.is_empty() and toast_time <= 0.0:
		var caption := walkers.caption
		if walkers.advance(clock, motion_rng, anim_demo):
			walker_layer.queue_redraw()
		if walkers.caption != caption:
			queue_redraw()
	_apply_shape()
	if hint != "" and clock - hint_start < 3.0:
		moving = true
	# Reduce wakeups between interactions, including during small shelf gestures.
	# Leave movie capture and both action queues at their original cadence.
	if not anim_demo and normal_fps > 15:
		var active := moving or dragging or open_queue > 0 or not merge_queue.is_empty() or (drops > 0 and panel != "rest")
		var fps := normal_fps if active else 15
		if Engine.max_fps != fps:
			Engine.max_fps = fps
	moving = _idle_motion() or moving
	redraw_wait -= delta
	if moving or was_moving or redraw_wait <= 0.0:
		redraw_wait = 1.0
		queue_redraw()
	was_moving = moving


func _arrive(count := 1) -> void:
	drop_start = clock
	var end := mini(24, eco.hopper - drops)
	for i in range(maxi(0, end - count), end):
		arrivals[i] = clock


func _idle_motion() -> bool:
	if panel != "" and panel != "print":
		return false
	if not anim_demo and clock >= next_move:
		next_move = clock + motion_rng.randf_range(1.5, 3.5)
		var owned: Array[String] = []
		var gold := false
		for f in series[shown_series].figures:
			if eco.owned.has(f.id):
				owned.append(f.id)
				gold = gold or eco.is_golden(f.id)
		if not owned.is_empty():
			move_id = owned[motion_rng.randi_range(0, owned.size() - 1)]
			move_start = clock
			wiggle = motion_rng.randf() < 0.5
		if gold and clock - glint_start > 3.0:
			glint_start = clock
	if was_full and clock >= next_wiggle:
		tray_start = clock
		next_wiggle = clock + motion_rng.randf_range(5.0, 9.0)
	return clock - move_start < 0.6 or clock - glint_start < 0.45 or clock - tray_start < 0.4


func _animate(delta: float) -> bool:
	var moving := clock - panel_start < 0.15 or clock - press_start < 0.12
	if panel == "print" and eco.owned.has(print_id):
		moving = true
	if clock - drop_start < 0.45 or clock - crank_start < 0.25:
		moving = true
	elif not arrivals.is_empty():
		arrivals.clear()
	if not is_equal_approx(crank_angle, crank_target):
		crank_angle = move_toward(crank_angle, crank_target, delta * 12.0)
		moving = true
	if not reveal.is_empty():
		if panel == "" or not reveal.get("golden", false):
			reveal.time += delta
			if reveal.has("burst") and reveal.time >= 0.2:
				_burst(CARD_CENTER, RARITY[figures[reveal.id].rarity], reveal.burst)
				reveal.erase("burst")
			if reveal.time > reveal.life:
				reveal = {}
			moving = true
	for p in particles:
		p.time += delta
		p.vel.y += 260.0 * delta
		p.pos += p.vel * delta
		moving = true
	if not particles.is_empty():
		particles = particles.filter(func(p: Dictionary) -> bool: return p.time < p.life)
	if toast_time > 0.0:
		toast_time -= delta
		moving = moving or toast_time <= 0.0
	if glow > 0.0:
		glow -= delta
		moving = true
	return moving


# --- actions --------------------------------------------------------------

func _say(text: String, seconds := 2.0) -> void:
	toast = text
	toast_time = seconds


func _reward_text(level: int) -> String:
	var config: Dictionary = balance.collector
	match eco.level_reward(level):
		"income":
			return "Доход +%d%%" % roundi(config.income * 100)
		"hopper":
			return "Бункер: +%d место" % int(config.hopper)
		"interval":
			return "Интервал капсул −%d%%" % roundi(config.interval * 100)
		"golden":
			return ("Шанс золота +%.2f%%" % (config.golden * 100)).replace(".", ",")
		"decor":
			for item in decor:
				if item.get("level", 0) == level:
					if item.slot == "garland":
						return "Золотая гирлянда"
					if item.slot == "crown":
						return "Корона с камнями"
					var slots := {"machine": "Автомат", "theme": "Тема"}
					return "%s «%s»" % [slots[item.slot], item.name]
	return ""


func _announce_level() -> void:
	var level := eco.collector_level()
	var gifts := level - eco.level_seen
	if gifts <= 0:
		return
	var reward := _reward_text(level)
	if gifts > 1:
		reward = "Подарков: %d" % gifts
	_say("Уровень %d! %s" % [level, reward], 3.0)
	_burst(Vector2(184, 69), GOLD, 12)
	sfx.play("buy")
	event_log.event("level_up", {"level": level})
	eco.level_seen = level
	_save()


func _finish_hint(id: String, skipped := false) -> void:
	if not hints.finish(id, skipped):
		return
	event_log.event("tutorial_step", {"id": id, "skipped": skipped})
	_save_settings()


func _crank() -> void:
	_finish_hint("crank")
	var before := eco.hopper
	if eco.click_crank():
		crank_start = clock
		if eco.hopper > before:
			_arrive()
		crank_target += TAU / 4.0
		sfx.play("click")


func _open_one(batch := false) -> void:
	var result := eco.open_capsule()
	if not result.is_empty():
		if not batch:
			_finish_hint("open")
		_show_result(result, true, batch)


func _tray_empty() -> bool:
	return eco.hopper == 0 and drops == 0 and open_queue == 0


func _buy_capsule() -> void:
	if not _tray_empty():
		return
	_update_day()
	var cost := eco.capsule_cost()
	var result := eco.buy_capsule()
	if result.is_empty():
		return
	_save()
	event_log.event("capsule_bought", {"cost": cost, "today": eco.capsules_today})
	_finish_hint("open")
	_show_result(result, true)


func _open_all() -> void:
	# Whoever opens them all has nothing left to learn about opening one.
	_finish_hint("open")
	_finish_hint("open_all")
	open_queue = eco.hopper
	queue_wait = 0.0


func _show_result(result: Dictionary, manual: bool, batch := false) -> void:
	if not demo and eco.series_index == 0 and 0 not in settings.inserts:
		first_insert_pending = true
	if hints.empty_after_open(eco.hopper):
		_finish_hint("open_all")
	if result.is_new or result.get("golden", false):
		walkers.sync(eco.walker_ids())
	var rarity: String = result.rarity
	var fancy := rarity == "rare" or rarity == "secret"
	# the card of a merge matters more than an auto-opened capsule
	if reveal.is_empty() or not (reveal.get("golden", false) or (reveal.get("merged", false) and not manual)):
		var life := 1.6 if manual else 1.0
		if manual and not batch:
			life = 3.0 if result.is_new else 2.0
		reveal = {"id": result.id, "new": result.is_new, "crumbs": result.crumbs, "time": 0.0,
			"life": life, "merged": false, "batch": batch}
		if not batch and not result.get("golden", false):
			reveal.burst = 36 if fancy else 8
		else:
			_burst(CARD_CENTER, RARITY[rarity], 36 if fancy else 8)
	sfx.play("rare" if fancy and result.is_new else ("new" if result.is_new else "pop"))
	if rarity == "secret":
		glow = 1.2
	var index: int = figures[result.id].series
	event_log.event("capsule_opened", {"series": index + 1, "rarity": rarity, "new": result.is_new})
	_check_series(index)
	if result.get("golden", false):
		_announce_gold(result.id)


func _burst(at: Vector2, color: Color, count: int) -> void:
	for i in count:
		particles.append({"pos": at, "vel": Vector2.from_angle(randf() * TAU) * randf_range(40.0, 130.0),
			"color": color if i % 3 else GOLD, "time": 0.0, "life": randf_range(0.5, 1.0)})


func _wait_text(days: int) -> String:
	return "завтра" if days == 1 else "через %d дн." % days


func _check_series(index: int) -> void:
	if not done_series.has(index) and eco.is_series_complete(index):
		done_series[index] = true
		event_log.event("series_complete", {"series": index + 1, "day": eco.play_day()})
		if index == series.size() - 1:
			_say("Серия собрана! Доход +50%", 4.0)
		elif index == eco.series_index and eco.series_wait() > 0:
			_say("Серия собрана! Новая приедет " + _wait_text(eco.series_wait()), 4.0)
		else:
			_say("Собрано! Жмите «Новая серия»", 4.0)


func _merge(id: String) -> void:
	if not eco.merge(id):
		return
	_save()
	_finish_hint("merge")
	walkers.sync(eco.walker_ids())
	var index: int = figures[id].series
	var rarity: String = figures[id].rarity
	panel = ""
	reveal = {"id": id, "new": true, "crumbs": 0, "time": 0.0, "life": 2.0, "merged": true}
	_burst(CARD_CENTER, GOLD, 30)
	sfx.play("rare")
	if _form(id) == 3:
		glow = 1.0
	event_log.event("figure_merged", {"series": index + 1, "rarity": rarity, "form": _form(id)})
	if eco.is_series_maxed(index):
		event_log.event("series_maxed", {"series": index + 1})
		_say("Вся серия на высшей ступени!", 4.0)


## Merges still waiting for their animation happen at once, without it.
func _flush_merges() -> void:
	while not merge_queue.is_empty():
		var id: String = merge_queue.pop_front()
		if eco.merge(id):
			_save()
			_finish_hint("merge")
			var index: int = figures[id].series
			event_log.event("figure_merged", {"series": index + 1, "rarity": figures[id].rarity, "form": _form(id)})
			if eco.can_merge(id):
				merge_queue.append(id)
			elif eco.is_series_maxed(index):
				event_log.event("series_maxed", {"series": index + 1})
	walkers.sync(eco.walker_ids())


func _merge_all() -> void:
	merge_queue = eco.mergeable(shown_series)
	merge_wait = 0.0


func _choose_series(step: int) -> void:
	if eco.set_machine_series(shown_series + step):
		shown_series = eco.machine_series
		open_queue = 0
		_flush_merges()
		panel = ""
		_say("Капсулы: " + series[shown_series].name, 2.5)
		event_log.event("machine_series", {"series": shown_series + 1})


func _announce_gold(id: String) -> void:
	walkers.sync(eco.walker_ids())
	reveal = {"id": id, "new": true, "crumbs": 0, "time": 0.0, "life": 2.2, "merged": false, "golden": true}
	_burst(CARD_CENTER, GOLD, 40)
	glow = 1.2
	sfx.play("rare")
	event_log.event("figure_golden", {"series": figures[id].series + 1, "rarity": figures[id].rarity})


func _gild(id: String) -> void:
	if eco.gild(id):
		_save()
		panel = ""
		_announce_gold(id)


func _buy_golden() -> void:
	var result := eco.buy_golden_capsule()
	if result.is_empty():
		return
	_save()
	panel = ""
	_announce_gold(result.id)
	event_log.event("golden_capsule_bought", {"count": eco.golden_bought})


func _press_decor(id: String) -> void:
	if eco.is_decor_owned(id):
		eco.toggle_decor(id)
		_save()
		sfx.play("click")
	elif eco.buy_decor(id):
		_save()
		sfx.play("buy")
		event_log.event("decor_bought", {"id": id})


func _print_figure() -> void:
	var id := print_id
	var was_new := not eco.owned.has(id)
	if eco.print_figure(id):
		_save()
		if was_new:
			walkers.sync(eco.walker_ids())
			panel = ""
		sfx.play("new")
		_burst(Vector2(205, 42), RARITY[figures[id].rarity], 18)
		event_log.event("figure_printed", {"series": figures[id].series + 1, "rarity": figures[id].rarity, "new": was_new})
		_check_series(figures[id].series)


func _buy(key: String) -> void:
	if eco.buy_upgrade(key):
		sfx.play("buy")
		event_log.event("upgrade_bought", {"key": key, "level": eco.upgrades[key]})
		_save()


func _next_series() -> void:
	if eco.next_series():
		series_arrived = false
		event_log.event("series_open", {"series": eco.series_index + 1, "day": eco.play_day()})
		shown_series = eco.machine_series
		open_queue = 0
		_flush_merges()
		sfx.play("rare")
		_burst(Vector2(385, 80), GOLD, 40)
		_save()
		if shown_series not in settings.get("inserts", []):
			_show_insert()


func _show_insert() -> void:
	first_insert_pending = false
	panel = "insert"
	panel_start = clock
	if not demo and shown_series not in settings.inserts:
		settings.inserts.append(shown_series)
		_save_settings()
	event_log.event("insert_shown", {"series": shown_series + 1})


func _press_figure(id: String) -> void:
	print_id = id
	panel_start = clock
	panel = "print"
	_finish_hint("card")
	event_log.event("figure_card", {"series": figures[id].series + 1, "owned": eco.owned.has(id)})


func _toggle_walker(id: String) -> void:
	eco.toggle_walker(id)
	walkers.sync(eco.walker_ids())
	event_log.event("team_changed", {"size": walkers.ids.size()})
	if panel == "print":
		panel = ""
	_save()


func _team_news() -> void:
	for recipe in eco.check_recipes():
		event_log.event("recipe_found", {"id": recipe.id})
		team_messages.append("Сочетание «%s»! +%d крошек" % [recipe.name, balance.team.recipe_crumbs])
	if not guest_announced and not eco.guest.is_empty():
		guest_announced = true
		team_messages.append("Пришёл гость! Загляните в «Команда»")
	if not team_messages.is_empty() and toast_time <= 0 and reveal.is_empty() and panel in ["", "team"]:
		_say(team_messages.pop_front(), 3.0)


func _serve_guest() -> void:
	var reward := eco.serve_guest()
	if reward.is_empty():
		return
	_save()
	guest_announced = false
	event_log.event("guest_served", reward)
	var message := "Гость доволен! +%s жет., +%d крош." % [_short(reward.tokens), reward.crumbs]
	if reward.golden != "":
		# The golden reveal waits until the panel is closed.
		_announce_gold(reward.golden)
		message += " И золото!"
	team_messages.push_front(message)


func _rate(id: String) -> int:
	var gold: float = balance.golden_income if eco.is_golden(id) else 1
	return int(balance.rarities[figures[id].rarity].income * balance.form_income[_form(id) - 1] * gold)


func _toggle_panel(name_: String) -> void:
	if name_ == "team":
		team_series = shown_series
		book = false
	panel = "" if panel == name_ else name_
	if panel == "team":
		_finish_hint("team")
	elif panel == "upgrades":
		_finish_hint("upgrade")
	panel_start = clock


func _cycle_size() -> void:
	settings.scale = (int(settings.scale) + 1) % SCALES.size()
	settings.placed = false
	_save_settings()
	_apply_window()


func _cycle_screen() -> void:
	var current := get_window().current_screen
	settings.screen = (current + 1) % DisplayServer.get_screen_count()
	settings.placed = false
	_save_settings()
	_apply_window()


func _toggle_sound() -> void:
	settings.sound = not bool(settings.sound)
	sfx.enabled = settings.sound
	_save_settings()


func _minimize() -> void:
	get_window().mode = Window.MODE_MINIMIZED


func _open_log_folder() -> void:
	event_log.event("log_folder_opened")
	OS.shell_open(ProjectSettings.globalize_path("user://"))


# --- input ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if anim_demo:
		return
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if dragging:
			dragging = false
			settings.x = get_window().position.x
			settings.y = get_window().position.y
			settings.screen = get_window().current_screen
			settings.placed = true
			_save_settings()
		return
	if event_log.active(Time.get_unix_time_from_system()):
		settings.last_active = event_log.last_active
		_save_settings()
	if panel == "" and not reveal.is_empty() and CARD.has_point(event.position):
		reveal = {}
		queue_redraw()
		return
	if hint != "" and HINT_CLOSE.has_point(event.position):
		_finish_hint(hint, true)
		_apply_shape()
		return
	if walker_layer.visible:
		for i in walkers.art.size():
			if walkers.art[i].has_point(event.position):
				walkers.click(i, clock)
				queue_redraw()
				return
	for i in range(hits.size() - 1, -1, -1):
		if hits[i][0].has_point(event.position):
			var before := panel
			pressed = hits[i][0]
			press_start = clock
			hits[i][1].call()
			if panel != before:
				hits.clear()
			_apply_shape()
			queue_redraw()
			return
	if panel == "":
		dragging = true
		drag_offset = DisplayServer.mouse_get_position() - get_window().position


# --- drawing --------------------------------------------------------------

func _draw() -> void:
	hits.clear()
	if eco == null:
		return
	if panel != "" and panel != "print":
		_slide_panel()
	if panel == "upgrades":
		_draw_upgrades()
	elif panel == "settings":
		_draw_settings()
	elif panel == "focus":
		_draw_focus()
	elif panel == "rest":
		_draw_rest()
	elif panel == "level":
		_draw_level()
	elif panel == "team":
		_draw_team()
	elif panel == "shop":
		_draw_shop()
	elif panel == "insert":
		_draw_insert()
	else:
		_draw_machine()
		if panel != "print":
			_draw_tray()
		_draw_shelf()
		_draw_hud()
		if panel == "print":
			_slide_panel()
			_draw_print()
	panel_offset = Vector2.ZERO
	draw_set_transform(Vector2.ZERO)
	_draw_effects()
	if hint != "" and panel == "" and reveal.is_empty():
		_draw_hint()


func _show_next_series() -> bool:
	return eco.series_index + 1 < series.size() and eco.is_series_complete(eco.series_index)


func _merge_button() -> Rect2:
	return Rect2(296, 118, 86, 15) if _show_next_series() else Rect2(330, 118, 110, 15)


func _draw_hint() -> void:
	_box(HINT_BOX, PANEL_DARK, 6)
	_fit(Vector2(128, 14), Hints.TEXT[hint][0], 138, 9)
	_fit(Vector2(128, 25), Hints.TEXT[hint][1], 138, 9)
	_text(Vector2(268, 18), "×", 12, GOLD, 18, HORIZONTAL_ALIGNMENT_CENTER)
	var target := Rect2()
	match hint:
		"open":
			var count := clampi(eco.hopper, 1, 24)
			var rows := ceili(count / 8.0)
			target = Rect2(121, 130 - rows * 17, mini(count, 8) * 17.5 + (rows - 1) * 6, rows * 17)
		"open_all": target = OPEN_ALL
		"crank": target = Rect2(36, 102, 48, 48)
		"card": target = Rect2(295, 51, 180, 64)
		"team": target = TEAM_BUTTON
		"away": target = MINIMIZE
		"upgrade": target = UPGRADE_BUTTON
		"merge": target = _merge_button()
	var age := clock - hint_start
	var alpha := 0.65 + 0.35 * cos(age * TAU * 2) if age < 3.0 else 1.0
	draw_rect(target.grow(1), Color(GOLD, alpha), false, 2.0)


func _draw_walkers() -> void:
	for i in walkers.ids.size():
		var rect := walkers.art[i]
		walker_layer.draw_set_transform(rect.get_center(), 0.0, Vector2(walkers.facing[i], 1))
		walker_layer.draw_texture_rect(_sprite(walkers.ids[i]), Rect2(-rect.size / 2, rect.size), false)


func _slide_panel() -> void:
	var left := maxf(0.0, 1.0 - (clock - panel_start) / 0.15)
	panel_offset.y = roundf(14.0 * left * left)
	draw_set_transform(panel_offset)


func _box(rect: Rect2, color: Color, radius := 8.0, border := 2.0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(radius))
	style.set_border_width_all(int(border))
	style.border_color = Color(INK, color.a)
	draw_style_box(style, rect)


func _text(at: Vector2, text: String, size := 11, color := PAPER, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(font, at, text, align, width, size, 4, Color(INK, color.a))
	draw_string(font, at, text, align, width, size, color)


func _fit_size(text: String, width: float, size: int) -> int:
	while size > 1 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size


func _fit(at: Vector2, text: String, width: float, size := 10, color := PAPER) -> void:
	_text(at, text, _fit_size(text, width, size), color)


func _button(rect: Rect2, label: String, action: Callable, color := ACCENT, size := 11) -> void:
	var push := pressed == rect and clock - press_start < 0.12
	if push:
		var squeeze := 0.12 * sin(PI * (clock - press_start) / 0.12)
		draw_set_transform(panel_offset + rect.get_center() * squeeze, 0.0, Vector2.ONE * (1.0 - squeeze))
	_box(rect, color, 6.0)
	_text(Vector2(rect.position.x, rect.get_center().y + size * 0.38), label, size, PAPER, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if push:
		draw_set_transform(panel_offset)
	hits.append([rect, action])


func _capsule(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at, radius + 1.5, INK)
	draw_circle(at, radius, PAPER)
	var top := PackedVector2Array()
	for i in 13:
		top.append(at + Vector2.from_angle(PI + PI * i / 12.0) * radius)
	draw_colored_polygon(top, color)
	draw_line(at + Vector2(-radius, 0), at + Vector2(radius, 0), INK, 1.0)
	draw_circle(at + Vector2(-radius * 0.35, -radius * 0.45), radius * 0.18, Color(1, 1, 1, 0.8))


func _draw_machine() -> void:
	var impact := minf(1.0, (clock - drop_start) / 0.32)
	# No rebound above rest: the crown already touches the top of the window.
	var squash := maxf(0.0, 0.055 * sin(TAU * impact) * (1.0 - impact))
	var stretch := Vector2(1.0 + squash, 1.0 - squash)
	draw_set_transform(Vector2(60, 158) * (Vector2.ONE - stretch), 0.0, stretch)
	var shake := maxf(0.0, 1.0 - (clock - crank_start) / 0.25)
	shake = maxf(shake, 1.0 - impact)
	_box(Rect2(10, 96, 100, 62), MACHINE_COLORS.get(_active("machine", "machine_red"), ACCENT), 10.0, 3.0)
	draw_circle(GLOBE, GLOBE_RADIUS + 3.0, INK)
	draw_circle(GLOBE, GLOBE_RADIUS, Color(0.82, 0.94, 1.0, 0.92))
	for i in GLOBE_PILE.size():
		var at: Vector2 = GLOBE_PILE[i]
		var phase := clock * 38.0 + i * 2.4
		at += Vector2(2.5 * sin(phase), -5.0 * absf(cos(phase))) * shake
		# The whole capsule, outline included, stays inside the glass.
		at = GLOBE + (at - GLOBE).limit_length(GLOBE_RADIUS - 10.0)
		_capsule(at, 8.0, CAPSULE_COLORS[i % CAPSULE_COLORS.size()])
	draw_arc(Vector2(60, 54), 40, PI * 1.1, PI * 1.4, 12, Color(1, 1, 1, 0.9), 4.0)
	if eco.decor_active.get("crown", "") != "":
		var crown := PackedVector2Array([Vector2(46, 14), Vector2(43, 1), Vector2(52, 7), Vector2(60, 0),
			Vector2(68, 7), Vector2(77, 1), Vector2(74, 14)])
		draw_colored_polygon(crown, GOLD)
		crown.append(crown[0])
		draw_polyline(crown, INK, 2.0)
		if eco.is_decor_active("crown_gems"):
			for x in [51, 60, 69]:
				draw_circle(Vector2(x, 10), 3, INK)
				draw_circle(Vector2(x, 10), 2, Color("ff4b92") if x == 60 else Color("54eaff"))
	if eco.decor_active.get("garland", "") != "":
		for i in 9:
			var bulb := Vector2(12 + i * 12, 111 + 3.0 * sin(i * PI / 2.0))
			draw_circle(bulb, 4.5, INK)
			if eco.is_decor_active("garland_gold"):
				draw_circle(bulb, 3.2, GOLD)
				draw_circle(bulb - Vector2.ONE, 1.3, PAPER)
			else:
				draw_circle(bulb, 3.2, CAPSULE_COLORS[i % CAPSULE_COLORS.size()])
	var center := Vector2(60, 126)
	var full := eco.hopper >= eco.capacity()
	draw_circle(center, 24, INK)
	draw_circle(center, 21, PAPER)
	var progress := 1.0 if full else clampf(1.0 - eco.timer / eco.interval(), 0.0, 1.0)
	draw_arc(center, 18.5, -PI / 2, -PI / 2 + TAU * progress, 32, GOLD, 5.0)
	draw_circle(center, 13, PANEL)
	var arm := Vector2.from_angle(crank_angle) * 12.0
	draw_line(center - arm, center + arm, PAPER, 5.0)
	draw_set_transform(Vector2.ZERO)
	hits.append([Rect2(8, 4, 104, 152), _crank])
	_text(Vector2(10, 155), "ПОЛНО" if full else _clock(eco.timer), 10, GOLD if full else PAPER, 100, HORIZONTAL_ALIGNMENT_CENTER)


func _clock(seconds: float) -> String:
	var s := int(ceil(seconds))
	return "%d:%02d" % [s / 60, s % 60]


func _draw_tray() -> void:
	_box(Rect2(118, 62, 170, 70), _theme_color(true))
	var visible_count := mini(maxi(0, eco.hopper - drops), 24)
	for i in visible_count:
		var at := Vector2(130 + (i % 8) * 17.5 + (i / 8) * 6.0, 122 - (i / 8) * 17.0)
		hits.append([Rect2(at - Vector2(9, 9), Vector2(18, 18)), _open_one])
		if arrivals.has(i):
			var t := minf(1.0, (clock - float(arrivals[i])) / 0.45)
			at.y -= 15.0 * absf(cos(t * PI * 2.5)) * (1.0 - t) ** 2
		if was_full and clock - tray_start < 0.4:
			var wave := (clock - tray_start) / 0.4
			at += Vector2(1.8 * sin(wave * TAU * 2 + i), -1.5) * sin(PI * wave)
		_capsule(at, 8.0, CAPSULE_COLORS[(i * 3) % CAPSULE_COLORS.size()])
	if drops > 0:
		_capsule(Vector2(140 + (drops * 37) % 126, 70 + drop_wait * 300.0), 8.0, CAPSULE_COLORS[drops % 5])
	_text(Vector2(122, 75), "%d/%d" % [eco.hopper, eco.capacity()], 10)
	var badge := Rect2(163, 63, 43, 17)
	_box(badge, PANEL, 5.0, 1.0)
	_text(Vector2(163, 74), "Ур. %d" % eco.collector_level(), 10, GOLD, 43, HORIZONTAL_ALIGNMENT_CENTER)
	_level_bar(Rect2(168, 76, 33, 2))
	hits.append([badge, _toggle_panel.bind("level")])
	if _tray_empty():
		var cost := eco.capsule_cost()
		_button(Rect2(140, 90, 126, 22), "Купить капсулу · %s" % _short(cost), _buy_capsule,
			ACCENT if eco.tokens >= cost else Color("70747e"), 9)
		_text(Vector2(140, 124), "цена обнулится завтра", 8, PAPER, 126, HORIZONTAL_ALIGNMENT_CENTER)
	elif eco.hopper > 1:
		_button(OPEN_ALL, "Открыть всё", _open_all, ACCENT, 10)


func _draw_owned(id: String, art: Rect2) -> void:
	var moving := id == move_id and clock - move_start < 0.6
	if moving:
		var t := (clock - move_start) / 0.6
		var pivot := art.get_center() + Vector2(0, 12)
		var tilt := 0.0
		var jump := 0.0
		var squash := 0.0
		if wiggle:
			tilt = 0.26 * sin(2.0 * TAU * t) * sin(PI * t)
		else:
			var air := clampf((t - 0.18) / 0.62, 0.0, 1.0)
			var height := 4.0 if art.position.y < 80 else 7.0
			jump = 4.0 * height * air * (1.0 - air)
			squash = 0.16 * sin(PI * clampf(t / 0.18, 0.0, 1.0))
			squash += 0.12 * sin(PI * maxf(0.0, (t - 0.8) / 0.2)) - jump * 0.012
		draw_set_transform(pivot - Vector2(0, jump), tilt, Vector2(1.0 + squash, 1.0 - squash))
		art.position -= pivot
	draw_texture_rect(_sprite(id), art, false)
	if eco.is_golden(id) and clock - glint_start < 0.45:
		var phase := (clock - glint_start) / 0.45
		if phase > 0.01 and phase < 0.99:
			_sparkle(art.position + Vector2(6 + 14 * phase, 10 - 5 * phase), 7 * sin(PI * phase))
	if moving:
		draw_set_transform(Vector2.ZERO)


func _draw_shelf() -> void:
	_box(Rect2(291, 32, 187, 103), _theme_color(false))
	var data: Dictionary = series[shown_series]
	var have := 0
	for f in data.figures:
		if f.rarity != "secret" and eco.owned.has(f.id):
			have += 1
	var title := "%s %d/12 ★%d" % [data.name, have, eco.series_stars(shown_series)[0]]
	if eco.golden_count(shown_series)[0] > 0:
		title += " ✦%d" % eco.golden_count(shown_series)[0]
	if shape_mode == 0 and walkers.caption != "":
		title = _name(walkers.caption) + " · " + ROLE[eco.team.figures[walkers.caption].role]
	_text(Vector2(309, 46), title, 9, PAPER, 151, HORIZONTAL_ALIGNMENT_CENTER)
	hits.append([Rect2(309, 34, 151, 16), _show_insert])
	if shown_series > 0:
		_button(Rect2(295, 35, 14, 14), "‹", _choose_series.bind(-1), PANEL_DARK)
	if shown_series < eco.series_index:
		_button(Rect2(460, 35, 14, 14), "›", _choose_series.bind(1), PANEL_DARK)
	for i in data.figures.size():
		var f: Dictionary = data.figures[i]
		var row := 0 if i < 7 else 1
		var rect := Rect2(295 + (i - row * 7) * 26 + row * 13, 51 + row * 34, 24, 30)
		draw_rect(Rect2(rect.position.x, rect.end.y - 4, 24, 4), RARITY[f.rarity])
		draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.end.y), INK, 2.0)
		var art := Rect2(rect.position + Vector2(-1, 1), Vector2(26, 26))
		if eco.owned.has(f.id):
			_draw_owned(f.id, art)
			if eco.is_golden(f.id):
				_sparkle(rect.position + Vector2(3, 23), 4.5)
			for star in _form(f.id) - 1:
				var at := rect.position + Vector2(3 + star * 6, 2)
				draw_circle(at, 3.0, INK)
				draw_circle(at, 2.0, GOLD)
			if eco.can_merge(f.id):
				var badge := rect.position + Vector2(21, 3)
				draw_circle(badge, 5.5, INK)
				draw_circle(badge, 4.5, Color("5ee05e"))
				draw_colored_polygon(PackedVector2Array([badge + Vector2(0, -3), badge + Vector2(3, 1), badge + Vector2(-3, 1)]), INK)
		else:
			draw_texture_rect(_sprite(f.id), art, false, Color(0, 0, 0, 0.45))
			_text(Vector2(rect.position.x, rect.position.y + 19), "?", 12, PAPER, 24, HORIZONTAL_ALIGNMENT_CENTER)
		hits.append([rect, _press_figure.bind(f.id)])
	var ready: int = eco.mergeable(shown_series).size()
	if ready > 0:
		_button(_merge_button(),
			"Объединить (%d)" % ready, _merge_all, Color("2f9e44"), 10)
	if _show_next_series():
		var days := eco.series_wait()
		if days == 0:
			_button(Rect2(386, 118, 88, 15), "Новая серия!", _next_series, Color("e8a400"), 10)
		else:
			_text(Vector2(386, 124), "Новая серия", 8, GOLD, 88, HORIZONTAL_ALIGNMENT_CENTER)
			_text(Vector2(386, 132), _wait_text(days), 8, GOLD, 88, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_hud() -> void:
	_box(Rect2(118, 136, 360, 22), _theme_color(true), 7.0)
	draw_circle(Vector2(125, 147), 4, GOLD)
	_fit(Vector2(131, 150), _short(eco.tokens), 26, 9)
	var income := eco.income_per_minute()
	var rate := ("+%s/мин" if income < 1000 else "%s/мин") % _short(income)
	_fit(Vector2(159, 150), rate, 33, 8, Color("c9f2c7"))
	draw_colored_polygon(PackedVector2Array([Vector2(198, 143), Vector2(202, 147), Vector2(198, 151), Vector2(194, 147)]), Color("4ecdc4"))
	_fit(Vector2(204, 150), _short(eco.crumbs), 21, 8)
	var timer := Rect2(227, 138, 31, 18)
	var running := eco.focus_end > 0 or eco.break_end > 0
	_button(timer, _remaining() if running else "", _toggle_panel.bind("focus"),
		ACCENT if eco.focus_end > 0 else (Color("2f9e44") if running else PANEL), 9)
	if not running:
		var center := Vector2(242, 147)
		draw_circle(center, 5.5, PAPER, false, 1.5, true)
		draw_polyline([center + Vector2(0, -4), center, center + Vector2(3, 1)], PAPER, 1.5, true)
	var affordable := hints.affordable(eco)
	var ready_guest := eco.can_serve()
	_button(TEAM_BUTTON, "Команда●" if ready_guest else "Команда",
		_toggle_panel.bind("team"), Color("2f9e44") if ready_guest else PANEL, 9)
	_button(Rect2(316, 138, 40, 18), "Лавка", _toggle_panel.bind("shop"), Color("b8860b"), 10)
	_button(UPGRADE_BUTTON, "Прокачка●" if affordable else "Прокачка", _toggle_panel.bind("upgrades"), ACCENT if affordable else PANEL, 9)
	_button(Rect2(420, 138, 18, 18), "⚙", _toggle_panel.bind("settings"), PANEL, 12)
	_button(MINIMIZE, "–", _minimize, PANEL, 12)
	_button(Rect2(458, 138, 18, 18), "×", _quit, PANEL, 12)


func _effect_line(key: String) -> String:
	match key:
		"sign":
			return "доход +%d%%" % roundi(eco.sign_bonus() * 100.0)
		"motor":
			return "капсула раз в %d с" % int(round(eco.interval()))
		"hopper":
			return "вмещает %d" % eco.capacity()
		"opener":
			if eco.upgrades.opener == 0:
				return "пока нет"
			return "открывает %d%% капсул сама" % roundi(100.0 * eco.interval() / eco.opener_interval())
	var odds := eco.odds()
	return "редкая %.1f%%" % (float(odds.rare) * 100.0)


func _draw_upgrades() -> void:
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_text(Vector2(14, 20), "Улучшения", 14, GOLD)
	_text(Vector2(150, 19), "жетоны: %s" % _short(eco.tokens), 11)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("upgrades"), PANEL, 12)
	for i in UPGRADES.size():
		var key: String = UPGRADES[i][0]
		var y := 28 + i * 25
		_box(Rect2(10, y, 460, 23), PANEL, 6.0)
		_text(Vector2(18, y + 18), "%s  ур. %d" % [UPGRADES[i][1], int(eco.upgrades[key])], 11)
		_text(Vector2(175, y + 18), _effect_line(key), 10, Color("c9f2c7"))
		var cost := eco.upgrade_cost(key)
		if cost < 0:
			_text(Vector2(370, y + 18), "максимум", 11, GOLD)
		else:
			_button(Rect2(364, y + 2, 100, 19), "купить · %s" % _short(cost), _buy.bind(key), ACCENT if cost <= eco.tokens else Color("7a6f96"), 10)


func _remaining() -> String:
	return _clock(maxf(0.0, maxf(eco.focus_end, eco.break_end) - last_unix))


func _center_line(y: float, label: String, size: int, color := PAPER) -> void:
	_text(Vector2(16, y), label, _fit_size(label, 448, size), color, 448, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_focus() -> void:
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_text(Vector2(14, 20), "Фокус", 14, GOLD)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("focus"), PANEL, 12)
	if eco.focus_end > 0:
		_center_line(58, _remaining(), 34)
		var progress := clampf(1.0 - (eco.focus_end - last_unix) / (eco.focus_minutes * 60), 0.0, 1.0)
		_box(Rect2(110, 70, 260, 10), PANEL, 5.0)
		draw_rect(Rect2(113, 73, 254 * progress, 4), ACCENT)
		_button(Rect2(172, 94, 136, 26), "Прервать", _cancel_focus, ACCENT, 12)
		_center_line(140, "Прерванный фокус не даёт капсулу", 11)
	elif eco.break_end > 0:
		_center_line(60, _remaining(), 34, Color("9fe7a8"))
		_center_line(86, "Встаньте, разомнитесь, посмотрите вдаль", 13)
		_draw_buddies()
		_button(Rect2(153, 105, 174, 28), "Закончить перерыв", _end_break, Color("2f9e44"), 12)
	else:
		for i in balance.focus.minutes.size():
			var minutes := int(balance.focus.minutes[i])
			_button(Rect2(96 + i * 150, 46, 138, 36), "%d мин" % minutes, _start_focus.bind(minutes), ACCENT, 15)
		_center_line(113, "Каждые %d минут фокуса — капсула. Сегодня: %d из %d" % [
			balance.focus.reward_per, eco.focus_today, balance.focus.daily_cap], 12)


## Two figures from the shelf stretch along with the player.
func _draw_buddies() -> void:
	var ids: Array = walkers.ids.duplicate()
	for id in eco.owned:
		if ids.size() >= 2:
			break
		if id not in ids:
			ids.append(id)
	for i in mini(ids.size(), 2):
		var phase := clock * 3.0 + i * PI
		var stretch := 0.5 + 0.5 * sin(phase)
		var size := Vector2(40 - 4 * stretch, 40 + 10 * stretch)
		var foot := Vector2(44 if i == 0 else 436, 150)
		draw_texture_rect(_sprite(ids[i]), Rect2(foot - Vector2(size.x / 2.0, size.y), size), false)


func _draw_rest() -> void:
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("rest"), PANEL, 12)
	_draw_buddies()
	var minutes := _break_minutes()
	if rest_focus:
		var bonus := "+%d %s" % [rest_reward, "капсула" if rest_reward == 1 else "капсулы"]
		if rest_reward == 0:
			bonus = "Дневной лимит достигнут"
		_center_line(46, "Фокус %d мин завершён! %s" % [rest_focus, bonus], 17, GOLD)
		_center_line(74, "Пора отдохнуть %d минут" % minutes, 14)
	else:
		_center_line(46, "Вы за компьютером уже час.", 17, GOLD)
		_center_line(74, "Разомнитесь?", 14)
	_button(Rect2(90, 96, 144, 30), "Отдохнуть" if rest_focus else "Перерыв %d мин" % minutes,
		_start_break, Color("2f9e44"), 13)
	_button(Rect2(246, 96, 144, 30), "Ещё фокус" if rest_focus else "Позже",
		_start_focus.bind(rest_focus) if rest_focus else _snooze, PANEL, 13)


func _draw_settings() -> void:
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_text(Vector2(14, 20), "Настройки", 14, GOLD)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("settings"), PANEL, 12)
	_button(Rect2(14, 34, 140, 24), "Размер: %s×" % str(_scale()), _cycle_size, PANEL)
	_button(Rect2(170, 34, 140, 24), "Другой монитор", _cycle_screen, PANEL)
	_button(Rect2(326, 34, 140, 24), "Звук: %s" % ("вкл" if settings.sound else "выкл"), _toggle_sound, PANEL)
	_text(Vector2(14, 84), "Это прототип. Игра пишет журнал действий в файл events.jsonl", 10)
	_text(Vector2(14, 100), "(без личных данных). Пришлите его разработчику.", 10)
	_button(Rect2(14, 112, 140, 24), "Открыть папку", _open_log_folder, ACCENT)
	_button(Rect2(326, 112, 140, 24), "Отдых: %s" % ("вкл" if settings.rest_reminders else "выкл"), _toggle_reminders, PANEL)


func _level_bar(rect: Rect2) -> void:
	var level := eco.collector_level()
	var progress := 1.0
	if level < balance.collector.max_level:
		var start := eco.xp_for_level(level)
		progress = float(eco.collector_xp() - start) / (eco.xp_for_level(level + 1) - start)
	draw_rect(rect, INK)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * progress, rect.size.y)), GOLD)


func _draw_level() -> void:
	var level := eco.collector_level()
	var cap := int(balance.collector.max_level)
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_text(Vector2(14, 21), "Коллекционер · уровень %d" % level, 14, GOLD)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("level"), PANEL, 12)
	_level_bar(Rect2(16, 32, 448, 5))
	if level == cap:
		_text(Vector2(0, 79), "Высший уровень! Все награды получены", 15, GOLD, 480, HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(0, 103), "%d опыта" % eco.collector_xp(), 12, PAPER, 480, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var remaining := eco.xp_for_level(level + 1) - eco.collector_xp()
		_box(Rect2(12, 46, 456, 30), PANEL, 6.0)
		_text(Vector2(21, 65), "До уровня %d осталось %d опыта" % [level + 1, remaining], 12)
		_text(Vector2(240, 65), _reward_text(level + 1), 13, GOLD, 218, HORIZONTAL_ALIGNMENT_CENTER)
		for i in mini(3, cap - level - 1):
			var x := 14 + i * 152
			var next := level + 2 + i
			_text(Vector2(x, 97), "Уровень %d" % next, 10, RARITY.common, 148, HORIZONTAL_ALIGNMENT_CENTER)
			_text(Vector2(x, 115), _reward_text(next), 11, PAPER, 148, HORIZONTAL_ALIGNMENT_CENTER)
	var config: Dictionary = balance.collector
	var line := "Опыт: новая фигурка +%d   ·   эволюция +%d   ·   позолота +%d" % [
		config.figure_xp, config.stage_xp, config.golden_xp]
	_text(Vector2(0, 146), line, 11, PAPER, 480, HORIZONTAL_ALIGNMENT_CENTER)


func _show_book(value: bool) -> void:
	book = value


func _browse_team(step: int) -> void:
	team_series = wrapi(team_series + step, 0, series.size())


func _draw_team() -> void:
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_text(Vector2(12, 20), "Команда", 14, GOLD)
	_button(Rect2(88, 6, 60, 18), "Состав", _show_book.bind(false), PANEL if book else ACCENT, 10)
	_button(Rect2(150, 6, 54, 18), "Книга", _show_book.bind(true), ACCENT if book else PANEL, 10)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("team"), PANEL, 12)
	if book:
		_draw_book()
		return

	var ids := eco.walker_ids()
	for i in 3:
		var slot := Rect2(9 + i * 73, 29, 70, 53)
		_box(slot, PANEL)
		if i >= ids.size():
			_text(slot.position + Vector2(0, 32), "+", 16, PAPER, 70, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var id := ids[i]
		var role: String = eco.team.figures[id].role
		draw_texture_rect(_sprite(id), Rect2(slot.position + Vector2(18, 3), Vector2(34, 34)), false)
		_text(slot.position + Vector2(0, 47), ROLE[role], 10, ROLE_COLOR[role], 70, HORIZONTAL_ALIGNMENT_CENTER)
		hits.append([slot, _toggle_walker.bind(id)])

	var index := 0
	for role in ROLE:
		var digits := 2 if role == "gold" else (1 if role == "speed" else 0)
		var value := String.num(eco.team.bonus[role] * 100, digits).trim_suffix(".0").replace(".", ",")
		var at := Vector2(13 + index % 2 * 109, 95 + index / 2 * 13)
		_text(at, "%s +%s%%" % [ROLE[role], value], 10, ROLE_COLOR[role])
		index += 1
	var active: Array = eco.team.combos.map(func(combo: String) -> String: return COMBO[combo])
	if active.is_empty():
		_text(Vector2(12, 122), "Бонус: 3 одинаковых или 3 разных", 9, Color("cbc2df"), 214, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(Vector2(12, 123), " · ".join(active), 10, GOLD, 214, HORIZONTAL_ALIGNMENT_CENTER)

	var shelf: Dictionary = series[team_series]
	_button(Rect2(237, 29, 22, 18), "‹", _browse_team.bind(-1), PANEL)
	_text(Vector2(260, 42), shelf.name, 11, PAPER, 187, HORIZONTAL_ALIGNMENT_CENTER)
	_button(Rect2(448, 29, 22, 18), "›", _browse_team.bind(1), PANEL)
	for j in shelf.figures.size():
		var f: Dictionary = shelf.figures[j]
		var rect := Rect2(235 + j % 7 * 34 + j / 7 * 17, 51 + j / 7 * 37, 32, 34)
		if f.id in ids:
			_box(rect, GOLD, 6, 0)
			_box(rect.grow(-2), PANEL, 5, 0)
		var owned := eco.owned.has(f.id)
		draw_texture_rect(_sprite(f.id), rect.grow(-2), false, Color.WHITE if owned else INK)
		draw_circle(rect.position + Vector2(27, 28), 4, INK)
		draw_circle(rect.position + Vector2(27, 28), 3, ROLE_COLOR[f.role])
		if owned:
			hits.append([rect, _toggle_walker.bind(f.id)])
	_draw_guest()


func _request_text(request: Dictionary) -> String:
	match request.kind:
		"role":
			return "Двое с умением «%s»" % ROLE[request.role]
		"series":
			return "Трое из серии «%s»" % series[int(request.series)].name
		"figure":
			return "Покажите фигурку «%s»" % _name(request.id)
		"variety":
			return "Три разных умения"
		"rare":
			return "Двое редких или секретных"
		"stage":
			return "Двое на ступени 2+"
	return ""


func _draw_guest() -> void:
	_box(Rect2(8, 129, 464, 25), PANEL)
	if eco.guest.is_empty():
		var line := "Соберите 3 фигурки" if eco.owned.size() < 3 else "Следующий гость через " + _clock(eco.guest_left)
		_text(Vector2(16, 146), line, 11)
		return
	_text(Vector2(15, 145), _request_text(eco.guest), 10)
	var reward := eco.guest_reward()
	var label := "+%s жет. · +%d крош." % [_short(reward.tokens), reward.crumbs]
	if reward.golden:
		label += " · золото"
	_text(Vector2(230, 145), label, 10, GOLD, 159, HORIZONTAL_ALIGNMENT_RIGHT)
	_button(Rect2(395, 131, 74, 21), "Угостить", _serve_guest, Color("2f9e44") if eco.can_serve() else Color("777184"), 10)


func _draw_book() -> void:
	var recipes := Economy.Team.recipes
	var line := "Найдено %d/%d · каждое даёт +%d%% дохода" % [
		eco.found_recipes.size(), recipes.size(), roundi(balance.team.recipe_income * 100)]
	_text(Vector2(216, 19), line, 10)
	for i in recipes.size():
		var recipe: Dictionary = recipes[i]
		var found := eco.found_recipes.has(recipe.id)
		var at := Vector2(8 + i % 3 * 155, 28 + i / 3 * 32)
		_box(Rect2(at, Vector2(153, 30)), PANEL)
		_text(at + Vector2(5, 19), recipe.name, 9, GOLD if found else PAPER)
		for j in 3:
			var id: String = recipe.members[j]
			var pos := at + Vector2(94 + j * 19, 6)
			if found or j == 0:
				var tint := Color.WHITE if found or eco.owned.has(id) else INK
				draw_texture_rect(_sprite(id), Rect2(pos, Vector2(19, 19)), false, tint)
			else:
				_text(pos + Vector2(6, 14), "?", 13)


func _draw_shop() -> void:
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_text(Vector2(14, 20), "Лавка", 14, GOLD)
	_text(Vector2(70, 19), "жетоны: %s" % _short(eco.tokens), 11)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("shop"), PANEL, 12)
	for i in decor.size():
		var item: Dictionary = decor[i]
		var rect := Rect2(10 + (i % 4) * 116, 27 + (i / 4) * 24, 112, 21)
		var label: String = item.name
		var color := PANEL
		if eco.is_decor_active(item.id):
			label = "✔ " + item.name
			color = Color("2f9e44")
		elif not eco.is_decor_owned(item.id):
			if item.has("level"):
				_box(rect, Color("49425e"), 6.0)
				_text(rect.position + Vector2(0, 14), "%s · ур. %d" % [item.name, item.level],
					10, Color("cbc2df"), rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
				continue
			label += " · " + _short(item.price)
			if eco.tokens < item.price:
				color = Color("6a6080")
		_button(rect, label, _press_decor.bind(item.id), color, 10)
	var gold: Array = eco.golden_count(shown_series)
	var cost := eco.golden_capsule_cost()
	_text(Vector2(14, 134), "Золотые на этой полке: %d/%d" % [gold[0], gold[1]], 10, GOLD)
	_text(Vector2(14, 149), "Блестящая копия даёт вдвое больше жетонов", 9)
	_button(Rect2(336, 124, 136, 28), "Золотая капсула · %s" % _short(cost), _buy_golden,
		Color("b8860b") if eco.can_buy_golden() else Color("6a6080"), 10)


func _draw_insert() -> void:
	var data: Dictionary = series[shown_series]
	_box(Rect2(1, 1, 478, 158), PANEL_DARK, 10.0, 3.0)
	_fit(Vector2(14, 20), "Набор %d · %s" % [shown_series + 1, data.name], 430, 14, GOLD)
	_button(Rect2(452, 6, 20, 18), "×", _toggle_panel.bind("insert"), PANEL, 12)
	var counts := {"common": 0, "uncommon": 0, "rare": 0, "secret": 0}
	for i in data.figures.size():
		var f: Dictionary = data.figures[i]
		counts[f.rarity] += 1
		var at := Vector2(14 + 35 * i, 27)
		_box(Rect2(at, Vector2(32, 33)), PANEL, 5)
		draw_rect(Rect2(at + Vector2(4, 28), Vector2(24, 3)), RARITY[f.rarity])
		var owned := eco.owned.has(f.id)
		if not owned and f.rarity == "secret":
			_text(at + Vector2(0, 22), "?", 16, GOLD, 32, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw_texture_rect(_sprite(f.id), Rect2(at + Vector2(3, 2), Vector2(26, 26)), false, Color.WHITE if owned else INK)
	var summary := "%s: %s, %s, %s и %s" % [
		Hints.counted(data.figures.size(), "фигурка", "фигурки", "фигурок"),
		Hints.counted(counts.common, "обычная", "обычных", "обычных"),
		Hints.counted(counts.uncommon, "необычная", "необычных", "необычных"),
		Hints.counted(counts.rare, "редкая", "редких", "редких"),
		Hints.counted(counts.secret, "секретная", "секретных", "секретных")]
	var reward := "Соберите всех: доход +%d%%" % roundi(balance.series_bonus * 100)
	if shown_series + 1 < series.size():
		reward += " и следующий набор"
	_fit(Vector2(14, 74), summary, 452)
	_fit(Vector2(14, 89), "Каждая новая приносит жетоны в минуту. Повторы дают крошки на печать.", 452)
	_fit(Vector2(14, 104), "Три копии объединяются в ступень выше: доход больше.", 452)
	_fit(Vector2(14, 119), reward + ".", 452, 10, GOLD)
	_button(Rect2(178, 127, 124, 24), "Понятно", _toggle_panel.bind("insert"))


func _draw_print() -> void:
	var id := print_id
	var rect := Rect2(122, 2, 166, 128)
	_box(rect, PANEL_DARK)
	var rarity: String = figures[id].rarity
	var owned := eco.owned.has(id)
	var role: String = eco.team.figures[id].role
	var bob := 1.7 * sin((clock - panel_start) * 4.0) if owned else 0.0
	draw_texture_rect(_sprite(id), Rect2(127, 7 + bob, 28, 28), false, Color.WHITE if owned else INK)
	_fit(Vector2(158, 17), _name(id) if owned else "Ещё не найдена", 103, 10, RARITY[rarity])
	_button(Rect2(264, 5, 18, 15), "×", _toggle_panel.bind("print"), PANEL, 11)
	_fit(Vector2(158, 31), "%s · %s" % [RARITY_NAME[rarity], series[figures[id].series].name], 124, 9)
	# The character line is kept for the figure in hand; a missing one stays a mystery.
	var about: String = figures[id].about if owned else ""
	var top := 43
	if about != "":
		_fit(Vector2(128, 43), about, 154, 9, Color("cbc2df"))
		top = 55
	_fit(Vector2(128, top), SKILL[role], 154, 10, ROLE_COLOR[role])
	if owned:
		var line := "Ступень %d/3" % _form(id)
		if rarity != "secret":
			var target := eco.merge_target(id)
			line += " · копий %d/%d" % [eco.copies_of(id), target if target > 0 else balance.merge_costs.back()]
		_fit(Vector2(128, top + 12), line + " · %d ж./мин" % _rate(id), 154, 9)
		_button(Rect2(128, 84, 154, 18), "Убрать из команды" if id in walkers.ids else "В команду",
			_toggle_walker.bind(id), PANEL, 10)
	var combos: Array[String] = []
	for recipe in Economy.Team.recipes:
		if id in recipe.members:
			combos.append(recipe.name if eco.found_recipes.has(recipe.id) else "?")
	if not combos.is_empty():
		var y := 79 if about != "" else (67 if owned else 58)
		var names := "Сочетания: " + ", ".join(combos)
		if about == "" and combos.size() > 1 and _fit_size(names, 154, 9) < 8:
			_fit(Vector2(128, y), "Сочетания: " + combos[0] + ",", 154, 9)
			_fit(Vector2(128, y + 11), ", ".join(combos.slice(1)), 154, 9)
		else:
			if _fit_size(names, 154, 9) < 8:
				names = "Сочетания: %s и ещё %d" % [combos[0], combos.size() - 1]
			_fit(Vector2(128, y), names, 154, 9)
	var button := Rect2(128, 104, 154, 21)
	if eco.can_merge(id):
		_button(button, "Объединить", _merge.bind(id), Color("2f9e44"), 10)
	elif not owned and rarity == "secret" and not eco.is_series_complete(figures[id].series):
		_text(Vector2(128, 118), "Сначала соберите 12", 10)
	elif owned and not eco.is_golden(id) and (rarity == "secret" or eco.copies_of(id) >= int(balance.merge_costs[1])):
		var label := "Позолотить: %s (есть %s)" % [Hints.crumbs(eco.gild_cost(id)), _short(eco.crumbs)]
		_button(button, label, _gild.bind(id), Color("b8860b") if eco.can_gild(id) else Color("7a6f96"),
			_fit_size(label, button.size.x - 6, 9))
	elif not owned or (rarity != "secret" and eco.merge_target(id) > 0):
		var label := "%s: %s (есть %s)" % ["Копия" if owned else "Печать", Hints.crumbs(eco.print_cost(id)), _short(eco.crumbs)]
		_button(button, label, _print_figure, ACCENT if eco.can_print(id) else Color("7a6f96"),
			_fit_size(label, button.size.x - 6, 9))


func _draw_shell(at: Vector2, color: Color, t: float) -> void:
	if t < 0.0:
		var shake := sin(t * TAU * 14.0)
		draw_set_transform(at + Vector2(3 * shake, 0), shake * 0.22)
		_capsule(Vector2.ZERO, 14, color)
		draw_set_transform(Vector2.ZERO)
		return
	if t >= 1.0:
		return
	for side in [-1.0, 1.0]:
		var offset := Vector2(side * 36 * t, side * 12 * t + 12 * t * t)
		draw_set_transform(at + offset, side * t * 2.6, Vector2.ONE * (1.0 - t * t))
		var half := PackedVector2Array()
		for i in 17:
			half.append(Vector2.from_angle(PI * i / 16.0) * Vector2(14, side * 14))
		draw_colored_polygon(half, color if side < 0 else PAPER)
		half.append(half[0])
		draw_polyline(half, INK, 2.0)
		if side < 0:
			draw_circle(Vector2(-5, -6), 2.5, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_effects() -> void:
	if glow > 0.0:
		draw_rect(Rect2(2, 2, 476, 156), Color(1.0, 0.37, 0.82, minf(glow, 1.0)), false, 5.0)
	if not reveal.is_empty() and panel == "":
		var t: float = reveal.time
		var id: String = reveal.id
		var size := 0.0
		var at := CARD_CENTER
		var merged: bool = reveal.get("merged", false)
		if merged:
			var rush := clampf(t / 0.35, 0.0, 1.0)
			if t < 0.35:
				var old := _sprite(id, _form(id) - 1)
				for side in [-1.0, 0.0, 1.0]:
					var from := at + Vector2(side * 38.0 * (1.0 - rush), 0)
					draw_texture_rect(old, Rect2(from - Vector2(14, 14), Vector2(28, 28)), false)
			var grow := clampf((t - 0.35) / 0.18, 0.0, 1.0)
			size = 40.0 * (grow + 0.3 * sin(grow * PI))
		else:
			var batch: bool = reveal.get("batch", false)
			if not reveal.get("golden", false):
				t -= 0.0 if batch else 0.2
				_draw_shell(at, RARITY[figures[id].rarity], t / (0.18 if batch else 0.38))
			var left := 1.0 - clampf(t / (0.14 if batch else 0.3), 0.0, 1.0)
			size = 40.0 * (1.0 + left * left * (2.4 - 3.4 * left))
		if t > 0.0 and (size > 0.0 or merged):
			var landed := 0.53 if merged else (0.14 if reveal.get("batch", false) else 0.3)
			_draw_reveal(id, at, size, merged, clampf((t - landed) / 0.15, 0.0, 1.0))
	_draw_particles()


func _draw_reveal(id: String, at: Vector2, size: float, merged: bool, alpha: float) -> void:
	if alpha > 0.0:
		_box(CARD, Color(PANEL_DARK, alpha))
	if size > 0.0:
		draw_texture_rect(_sprite(id), Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), false)
	if alpha <= 0.0:
		return
	var rarity: String = figures[id].rarity
	var role: String = eco.team.figures[id].role
	var found := 0
	var total := 0
	for f in series[figures[id].series].figures:
		if f.rarity == "secret":
			continue
		total += 1
		if eco.owned.has(f.id):
			found += 1
	var badge := ""
	var line := ""
	if reveal.get("golden", false):
		badge = "ЗОЛОТАЯ!"
		line = "Блестящая: жетонов ×%d" % balance.golden_income
	elif merged:
		badge = "СТУПЕНЬ %d!" % _form(id)
		line = "Ступень %d/3 · %d ж./мин" % [_form(id), _rate(id)]
	elif reveal.new:
		badge = "НОВАЯ!"
		line = "+%d ж./мин на полке" % _rate(id)
	else:
		line = "Повтор: +%s на печать" % Hints.crumbs(reveal.crumbs)
	if badge != "":
		# A sticker under the figure keeps the whole line for the name.
		var badge_size := _fit_size(badge, 42, 8)
		var badge_width := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_size).x + 6
		var sticker := Color("b8860b") if reveal.get("golden", false) else (Color("2f9e44") if merged else ACCENT)
		_box(Rect2(at.x - badge_width / 2.0, 46, badge_width, 13), Color(sticker, alpha), 4.0, 1.0)
		_text(Vector2(at.x - badge_width / 2.0, 56), badge, badge_size, Color(PAPER, alpha), badge_width, HORIZONTAL_ALIGNMENT_CENTER)
	_fit(Vector2(172, 14), _name(id), 112, 10, Color(RARITY[rarity], alpha))
	# The shelf counts the secret apart from the twelve, so it gets no counter of its own.
	var place := "%d/%d" % [found, total] if rarity != "secret" else "%d-я в наборе" % series[figures[id].series].figures.size()
	_fit(Vector2(172, 27), "%s · %s" % [RARITY_NAME[rarity], place], 112, 9, Color(PAPER, alpha))
	_fit(Vector2(172, 40), SKILL[role], 112, 9, Color(ROLE_COLOR[role], alpha))
	_fit(Vector2(172, 53), line, 112, 9, Color(PAPER, alpha))


func _draw_particles() -> void:
	for p in particles:
		var fade: float = 1.0 - p.time / p.life
		draw_rect(Rect2(p.pos - Vector2(2, 2), Vector2(4, 4)), Color(p.color, fade))
	if toast_time > 0.0 and panel not in ["level", "print", "insert"] and (reveal.is_empty() or panel != ""):
		var spot := Rect2(122, 26, 166, 24) if panel == "" else Rect2(264, 4, 182, 22)
		if panel == "team":
			spot = Rect2(207, 4, 242, 22)
			if font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > 234:
				spot = Rect2(8, 4, 438, 22)
		elif panel == "" and font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > 158:
			spot = Rect2(6, 30, 468, 22)
		elif font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > spot.size.x - 8:
			spot = Rect2(8, 4, 438, 22)
		_box(spot, PANEL_DARK)
		var size := 9 if font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > spot.size.x - 8 else 10
		_text(spot.position + Vector2(4, 15), toast, size, PAPER, spot.size.x - 8, HORIZONTAL_ALIGNMENT_CENTER)


# --- debug ----------------------------------------------------------------

func _fill_demo() -> void:
	var shown := demo_series if demo_series > 0 else 0
	var list: Array = series[shown].figures
	var forms := [3, 2, 1, 1, 0, 0, 2, 1, 0, 0, 3, 0, 0]
	for i in list.size():
		if forms[i] > 0:
			eco.owned[list[i].id] = true
			eco.forms[list[i].id] = forms[i]
			eco.copies[list[i].id] = [1, 4, 11][forms[i] - 1]
	eco.copies[list[2].id] = 3
	eco.copies[list[3].id] = 2
	eco.tokens = 240.0
	eco.crumbs = 137
	eco.hopper = eco.capacity() - 1
	eco.series_index = shown
	eco.machine_series = shown
	shown_series = shown
	for i in [0, 6]:
		eco.golden[list[i].id] = true
	eco.found_recipes = {"salad": true, "standup": true}
	eco.load_walkers([list[0].id, list[6].id, list[10].id])
	eco.guest = {"kind": "figure", "id": list[2].id}
	guest_announced = true
	team_series = shown
	eco.tokens = 9000000.0
	for id in ["machine_night", "theme_ocean", "garland", "crown"]:
		eco.buy_decor(id)
	eco.tokens = 48000.0
	eco.level_seen = eco.collector_level()
	toast_time = 0.0
	if anim_demo:
		drops = 0
		eco.timer = 4.0
		return
	eco.cancel_focus()
	eco.cancel_break()
	if demo_panel in ["focus", "focus_running", "focus_button", "focus_break", "rest_done", "rest_hour"]:
		drops = 0
		eco.focus_today = 0
		panel = "focus"
		if demo_panel in ["focus_running", "focus_button"]:
			eco.start_focus(25, last_unix - 378)
			if demo_panel == "focus_button":
				panel = ""
		elif demo_panel == "focus_break":
			eco.start_break(5, last_unix - 42)
		elif demo_panel == "rest_done":
			eco.start_focus(25, last_unix - 1500)
			var reward := eco.finish_focus(last_unix)
			glow = 1.2
			drops = reward.capsules
			_show_rest(25, reward.capsules)
		elif demo_panel == "rest_hour":
			_show_rest(0, 0)
		return
	if demo_panel.begins_with("card_"):
		var id: String = list[11].id if demo_panel == "card_new" else list[7].id
		eco.owned[id] = true
		eco.forms[id] = 2 if demo_panel == "card_merge" else 1
		eco.copies[id] = 3 if demo_panel == "card_merge" else (2 if demo_panel == "card_dupe" else 1)
		if demo_panel == "card_gold":
			eco.golden[id] = true
		reveal = {"id": id, "new": demo_panel != "card_dupe", "time": 1.0, "life": 30.0,
			"crumbs": int(balance.rarities[figures[id].rarity].crumbs),
			"merged": demo_panel == "card_merge", "golden": demo_panel == "card_gold"}
		return
	if demo_panel == "insert":
		_show_insert()
		return
	if demo_panel in ["print", "print_missing"]:
		eco.golden.erase(list[0].id)
		eco.forms[list[0].id] = 2
		eco.copies[list[0].id] = 4
		_press_figure(list[0].id if demo_panel == "print" else list[5].id)
		return
	if demo_panel == "gold":
		_announce_gold(list[1].id)
		eco.golden[list[1].id] = true
		reveal.life = 30.0
		return
	if demo_panel == "merge":
		_merge(list[2].id)
		reveal.life = 30.0
	elif demo_panel != "" and demo_panel != "gold":
		book = demo_panel == "book"
		panel = "team" if book else demo_panel
		print_id = list[3].id
		reveal = {}
		particles = []


func _play_demo() -> void:
	const TIMES := [0.2, 0.9, 1.6, 2.4, 3.3, 5.1, 7.0, 9.3, 10.0]
	var list: Array = series[shown_series].figures
	while demo_step < TIMES.size() and clock + 0.00001 >= TIMES[demo_step]:
		match demo_step:
			0, 1, 2:
				if demo_step == 0:
					walkers.stroll(0, 1, clock, 1.25)
				if demo_step == 2:
					walkers.click(1, clock)
				move_id = list[[1, 7, 6][demo_step]].id
				move_start = clock
				if demo_step == 2:
					glint_start = clock
			3:
				_crank()
			4:
				_open_one()
			5:
				_merge(list[2].id)
			6:
				eco.golden[list[1].id] = true
				_announce_gold(list[1].id)
				glint_start = clock
			7:
				_toggle_panel("shop")
			8:
				_quit()
		demo_step += 1


func _take_shot() -> void:
	await get_tree().create_timer(0.5).timeout
	queue_redraw()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_path)
	get_tree().quit()
