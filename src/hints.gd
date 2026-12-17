extends RefCounted

const Economy = preload("res://src/economy.gd")
const TEXT := {
	"open": ["Щёлкните по капсуле,", "чтобы открыть её"],
	"open_all": ["Остальные можно открыть", "разом: «Открыть всё»"],
	"crank": ["Крутите ручку: следующая", "капсула упадёт раньше"],
	"card": ["Щёлкните фигурку на полке,", "чтобы узнать, что она умеет"],
	"team": ["Умения работают в команде:", "до трёх фигурок, «Команда»"],
	"away": ["Капсулы копятся сами, пока", "вы заняты. «–» свернёт окно"],
	"upgrade": ["Хватает на улучшение!", "Загляните в «Прокачка»"],
	"merge": ["Три копии! Нажмите", "«Объединить» на полке"],
}

var done: Array = []
var preview := ""

static func shown_inserts(settings: Dictionary, has_save: bool, index: int) -> Array:
	if not settings.get("inserts") is Array:
		return range(index + 1) if has_save else []
	# JSON loads numbers as floats, but Array membership checks the type too.
	var shown := []
	for value in settings.inserts:
		if typeof(value) in [TYPE_INT, TYPE_FLOAT]:
			shown.append(int(value))
	return shown

static func counted(n: int, one: String, few: String, many: String) -> String:
	var word := many
	if n % 100 < 11 or n % 100 > 14:
		if n % 10 == 1:
			word = one
		elif n % 10 in [2, 3, 4]:
			word = few
	return "%d %s" % [n, word]

static func crumbs(n: int) -> String:
	return counted(n, "крошка", "крошки", "крошек")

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
	if "card" not in done and "open" in done and eco.owned.size() >= 2:
		return "card"
	if "team" not in done and eco.owned.size() >= 3:
		return "team"
	if "away" not in done and "open" in done and "crank" in done and "team" in done:
		return "away"
	if "upgrade" not in done and affordable(eco):
		return "upgrade"
	if "merge" not in done and not eco.mergeable(shelf).is_empty():
		return "merge"
	return ""
