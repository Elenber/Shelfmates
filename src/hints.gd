extends RefCounted

const Economy = preload("res://src/economy.gd")
const TEXT := {
	"open": ["Щёлкните по капсуле,", "чтобы открыть её"],
	"open_all": ["Остальные можно открыть", "разом: «Открыть всё»"],
	"crank": ["Крутите ручку: следующая", "капсула упадёт раньше"],
	"team": ["Фигурки приносят жетоны.", "Соберите их в «Команда»"],
	"away": ["Капсулы копятся сами, пока", "вы заняты. «–» свернёт окно"],
	"upgrade": ["Хватает на улучшение!", "Загляните в «Прокачка»"],
	"merge": ["Три копии! Нажмите", "«Объединить» на полке"],
}

var done: Array = []
var preview := ""

func _init(settings: Dictionary, has_save: bool, demo := false, forced := "") -> void:
	if forced in TEXT:
		preview = forced
	if demo:
		done = TEXT.keys()
	elif settings.get("hints") is Array:
		done = settings.hints
	elif has_save:
		done = TEXT.keys()

func finish(id: String, skipped := false) -> bool:
	# Screenshot previews never change saved progress.
	if preview != "":
		if skipped and id == preview:
			preview = ""
			done = TEXT.keys()
		return false
	if id not in TEXT or id in done:
		return false
	done.append(id)
	return true

func empty_after_open(hopper: int) -> bool:
	return hopper == 0 and "open" in done and "open_all" not in done

func affordable(eco: Economy) -> bool:
	for key in eco.upgrades:
		var cost := eco.upgrade_cost(key)
		if cost >= 0 and cost <= eco.tokens:
			return true
	return false

func current(eco: Economy, shelf: int) -> String:
	if preview != "":
		return preview
	if "open" not in done and eco.hopper > 0:
		return "open"
	if "open_all" not in done and eco.hopper >= 2:
		return "open_all"
	if "crank" not in done:
		return "crank"
	if "team" not in done and eco.owned.size() >= 3:
		return "team"
	if "away" not in done and "open" in done and "crank" in done and "team" in done:
		return "away"
	if "upgrade" not in done and affordable(eco):
		return "upgrade"
	if "merge" not in done and not eco.mergeable(shelf).is_empty():
		return "merge"
	return ""
