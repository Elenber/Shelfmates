extends SceneTree

const Economy = preload("res://src/economy.gd")
const PROFILES := [[2, 2], [6, 4], [10, 8], [12, 48]]
const MAX_DAYS := 120

var printing: bool = true
var decor: Array = []

static func load_series(balance: Dictionary) -> Array:
	var series: Array = []
	for n in range(1, balance.print_multipliers.size() + 1):
		var path: String = "res://data/series_%d.json" % n
		if FileAccess.file_exists(path):
			series.append(JSON.parse_string(FileAccess.get_file_as_string(path)))
			continue
		var figures: Array = []
		for rarity in balance.rarities:
			for k in int(balance.rarities[rarity].count):
				var id: String = "s%d_%s%d" % [n, rarity[0], k + 1]
				figures.append({"id": id, "name": id, "role": "coins", "rarity": rarity, "sprite": "res://art/%s.svg" % id})
		series.append({"id": "s%d" % n, "name": "Series %d" % n, "figures": figures})
	return series

func _buy_one(game: Economy) -> bool:
	if game.buy_upgrade("opener"):
		return true
	var best := "capsule"
	var cheapest := game.capsule_cost()
	for key in game.upgrades:
		var cost := game.upgrade_cost(key)
		if cost >= 0 and cost < cheapest:
			best = key
			cheapest = cost
	var decor_id := ""
	for item in decor:
		if game.is_decor_owned(item.id):
			continue
		if item.price < cheapest:
			decor_id = item.id
			cheapest = int(item.price)
		break
	if game.golden_capsule_cost() < cheapest and game.can_buy_golden():
		return not game.buy_golden_capsule().is_empty()
	if not decor_id.is_empty():
		return game.buy_decor(decor_id)
	if best == "capsule":
		return not game.buy_capsule().is_empty()
	return game.buy_upgrade(best)

func _visit(game: Economy, series: Array) -> int:
	while game.hopper > 0:
		game.open_capsule()
	if not game.guest.is_empty():
		var ids := game.team.matching(game.guest, game.owned.keys(), game.forms)
		if not ids.is_empty():
			for id in game.walker_ids():
				if ids.size() < 3 and id not in ids:
					ids.append(id)
			game.load_walkers(ids)
			game.serve_guest()
			game.load_walkers(null)
	game.check_recipes()
	var purchases := 0
	while _buy_one(game):
		purchases += 1
	var figures: Array = []
	for i in range(game.series_index + 1):
		for id in game.mergeable(i):
			while game.merge(id):
				pass
		if printing:
			figures.append_array(series[i].figures)
	if printing:
		_print_figures(game, figures)
		for figure in figures:
			game.gild(figure.id)
	return purchases

func _print_figures(game: Economy, figures: Array) -> void:
	for figure in figures:
		if not game.owned.has(figure.id):
			game.print_figure(figure.id)
	while true:
		var best: String = ""
		var cheapest: float = INF
		for figure in figures:
			if figure.rarity == "secret" or not game.owned.has(figure.id):
				continue
			var cost: int = game.print_cost(figure.id)
			if cost < cheapest and game.can_print(figure.id):
				best = figure.id
				cheapest = cost
		if best.is_empty():
			return
		while game.print_figure(best):
			pass

func _target_gold(game: Economy) -> void:
	var most: int = 0
	for i in range(game.series_index + 1):
		var count: Array = game.golden_count(i)
		var missing: int = count[1] - count[0]
		if missing > most:
			most = missing
			game.set_machine_series(i)

func _target_series(game: Economy, finished: Dictionary) -> void:
	if not game.is_series_complete(game.series_index):
		if game.machine_series != game.series_index:
			game.set_machine_series(game.series_index)
		return
	if game.next_series():
		return
	for i in range(game.series_index + 1):
		if not finished.has(i):
			if game.machine_series != i:
				game.set_machine_series(i)
			return
	_target_gold(game)

func _progress(game: Economy) -> int:
	var total := 0
	for form in game.forms.values():
		total += int(form)
	return total

func _run(game: Economy, series: Array, hours: int, visits: int, collected: Array, maxed: Array,
		decor_days: Array, golden_days: Array, level_days: Dictionary, purchase_days: Dictionary, idle_days: Array) -> void:
	var milestones: Array = level_days.keys()
	var block: float = hours * 3600.0
	var gap: float = block / visits
	var collected_count := 0
	var finished := {}
	var idle := 0
	var decorated: bool = false
	var all_gold: bool = false
	var total: int = 0
	for shelf in series:
		total += shelf.figures.size()
	game.grant_starter()
	for day in range(1, MAX_DAYS + 1):
		game.set_day(str(day))
		var before := _progress(game)
		_target_series(game, finished)
		var purchases := 0
		for visit in visits:
			purchases += _visit(game, series)
			for i in range(game.series_index + 1):
				if not finished.has(i) and game.is_series_maxed(i):
					maxed[i].append(day)
					finished[i] = true
			_target_series(game, finished)
			if day > 60 and finished.size() == series.size() and decorated and all_gold:
				return
			game.advance(gap)
			while not milestones.is_empty() and game.collector_level() >= milestones[0]:
				level_days[milestones.pop_front()].append(day)
			if not decorated and game.decor_owned.size() == decor.size() and milestones.is_empty():
				decor_days.append(day)
				decorated = true
			if not all_gold and game.golden.size() == total:
				golden_days.append(day)
				all_gold = true
			_target_series(game, finished)
		# Include figures collected by the opener after the last visit.
		if collected_count < series.size():
			while collected_count <= game.series_index and game.is_series_complete(collected_count):
				collected[collected_count].append(day)
				collected_count += 1
			if collected_count == series.size():
				idle_days.append(idle)
			elif _progress(game) == before:
				idle += 1
		if purchase_days.has(day):
			purchase_days[day].append(purchases)
		game.advance_offline(86400.0 - block)

func _percentile(days: Array, fraction: float) -> String:
	return "-" if days.is_empty() else str(days[ceili(days.size() * fraction) - 1])

func _stats(days: Array, runs: int) -> String:
	days.sort()
	return "%6s %4s %8.2f%%" % [_percentile(days, 0.5), _percentile(days, 0.9), 100.0 * days.size() / runs]

func _override(balance: Dictionary, assignment: String) -> bool:
	var parts := assignment.split("=", true, 1)
	if parts.size() != 2 or not parts[1].is_valid_float():
		return false
	var path := parts[0].split(".")
	var node := balance
	for i in path.size() - 1:
		if not node.get(path[i]) is Dictionary:
			return false
		node = node[path[i]]
	var value := parts[1].to_float()
	if typeof(node.get(path[-1])) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value):
		return false
	node[path[-1]] = value
	return true

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var pos: int = args.find("--runs")
	var runs: int = 300 if pos < 0 else (int(args[pos + 1]) if pos + 1 < args.size() else 0)
	if runs <= 0:
		printerr("--runs requires a positive integer")
		quit(1)
		return
	var balance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	for i in args.size():
		if args[i] == "--set" and (i + 1 >= args.size() or not _override(balance, args[i + 1])):
			printerr("--set requires an existing numeric path=value")
			quit(1)
			return
	if balance.shop_capsule.cost < 0.5 or balance.shop_capsule.growth < 1 or balance.upgrades.sign.cost < 0.5 or balance.upgrades.sign.growth < 1:
		printerr("Repeatable purchases require positive rounded costs and growth >= 1")
		quit(1)
		return
	var series: Array = load_series(balance)
	decor = JSON.parse_string(FileAccess.get_file_as_string("res://data/decor.json"))
	decor = decor.filter(func(item: Dictionary) -> bool: return not item.has("level"))
	decor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.price < b.price)
	printing = not args.has("--no-print")
	var report: String = "Printing: %s | Runs per profile: %d | Days 1-%d | Nearest rank among completions\n" % [
		"on" if printing else "off", runs, MAX_DAYS]
	report += "Hours/visits  Series     Collected (12)           Maxed\n"
	report += "                      Median  P90 Completed  Median  P90 Completed\n"
	for profile in PROFILES:
		var purchase_days := {1: [], 2: [], 7: [], 14: [], 30: [], 60: []}
		var level_days := {10: [], 20: [], 30: []}
		var decor_days: Array = []
		var golden_days: Array = []
		var idle_days: Array = []
		var collected: Array = []
		var maxed: Array = []
		for i in series.size():
			collected.append([])
			maxed.append([])
		for seed_index in runs:
			_run(Economy.new(balance, series, seed_index + 1, decor), series, profile[0], profile[1],
				collected, maxed, decor_days, golden_days, level_days, purchase_days, idle_days)
		for i in series.size():
			report += "%12s  %6d  %s  %s\n" % ["%dh/%d" % profile, i + 1,
				_stats(collected[i], runs), _stats(maxed[i], runs)]
		idle_days.sort()
		report += "Median days without a new figure or stage before collecting all series: %s\n" % _percentile(idle_days, 0.5)
		report += "All decor (median/P90/completed) %s | All golden %s | Median day" % [
			_stats(decor_days, runs), _stats(golden_days, runs)]
		for level in level_days:
			level_days[level].sort()
			report += "  L%d %s" % [level, _percentile(level_days[level], 0.5)]
		report += "\n%dh/%d median purchases/day" % profile
		for day in purchase_days:
			purchase_days[day].sort()
			report += "  D%d %s" % [day, _percentile(purchase_days[day], 0.5)]
		report += "\n"
	print(report)
	if args.has("--set"):
		quit()
		return
	DirAccess.make_dir_recursive_absolute("res://reports")
	var file := FileAccess.open("res://reports/balance.txt", FileAccess.WRITE)
	if file == null:
		printerr("Cannot write reports/balance.txt")
		quit(1)
		return
	file.store_string(report)
	file.close()
	quit()
