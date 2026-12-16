extends SceneTree

const Economy = preload("res://src/economy.gd")
const PROFILES := [[2, 2], [6, 4], [10, 8]]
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

func _visit(game: Economy, series: Array) -> void:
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
	while true:
		if game.buy_upgrade("opener"):
			continue
		var best: String = ""
		var cheapest: float = INF
		for key in game.upgrades:
			var cost: int = game.upgrade_cost(key)
			if cost >= 0 and cost <= game.tokens and cost < cheapest:
				best = key
				cheapest = cost
		if best.is_empty():
			break
		game.buy_upgrade(best)
	for item in decor:
		if item.price > game.tokens:
			break
		game.buy_decor(item.id)
	while not game.buy_golden_capsule().is_empty():
		pass
	for id in game.mergeable(game.machine_series):
		while game.merge(id):
			pass
	if printing:
		_print_figures(game, series[game.machine_series].figures)
		for figure in series[game.machine_series].figures:
			game.gild(figure.id)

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

func _target_gold(game: Economy, series: Array) -> void:
	var most: int = 0
	for i in series.size():
		var count: Array = game.golden_count(i)
		var missing: int = count[1] - count[0]
		if missing > most:
			most = missing
			game.set_machine_series(i)

func _run(game: Economy, series: Array, hours: int, visits: int, collected: Array, maxed: Array,
		decor_days: Array, golden_days: Array, level_days: Dictionary) -> void:
	var milestones: Array = level_days.keys()
	var block: float = hours * 3600.0
	var gap: float = block / visits
	var recorded: bool = false
	var all_maxed: bool = false
	var decorated: bool = false
	var all_gold: bool = false
	var total: int = 0
	for shelf in series:
		total += shelf.figures.size()
	game.grant_starter()
	for day in range(1, MAX_DAYS + 1):
		for visit in visits:
			_visit(game, series)
			var i: int = game.machine_series
			if not recorded and game.is_series_complete(i):
				collected[i].append(day)
				recorded = true
			if not all_maxed and game.is_series_maxed(i):
				maxed[i].append(day)
				all_maxed = not game.next_series()
				recorded = all_maxed
			if all_maxed:
				_target_gold(game, series)
			if all_maxed and decorated and all_gold:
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
			if all_maxed:
				_target_gold(game, series)
			# The opener can collect the last figure between visits.
			if not recorded and game.is_series_complete(game.machine_series):
				collected[game.machine_series].append(day)
				recorded = true
		game.advance_offline(86400.0 - block)

func _percentile(days: Array, fraction: float) -> String:
	return "-" if days.is_empty() else str(days[ceili(days.size() * fraction) - 1])

func _stats(days: Array, runs: int) -> String:
	days.sort()
	return "%6s %4s %8.2f%%" % [_percentile(days, 0.5), _percentile(days, 0.9), 100.0 * days.size() / runs]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var pos: int = args.find("--runs")
	var runs: int = 300 if pos < 0 else (int(args[pos + 1]) if pos + 1 < args.size() else 0)
	if runs <= 0:
		printerr("--runs requires a positive integer")
		quit(1)
		return
	var balance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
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
		var level_days := {10: [], 20: [], 30: []}
		var decor_days: Array = []
		var golden_days: Array = []
		var collected: Array = []
		var maxed: Array = []
		for i in series.size():
			collected.append([])
			maxed.append([])
		for seed_index in runs:
			_run(Economy.new(balance, series, seed_index + 1, decor), series, profile[0], profile[1],
				collected, maxed, decor_days, golden_days, level_days)
		for i in series.size():
			report += "%12s  %6d  %s  %s\n" % ["%dh/%d" % profile, i + 1,
				_stats(collected[i], runs), _stats(maxed[i], runs)]
		report += "All decor (median/P90/completed) %s | All golden %s | Median day" % [
			_stats(decor_days, runs), _stats(golden_days, runs)]
		for level in level_days:
			level_days[level].sort()
			report += "  L%d %s" % [level, _percentile(level_days[level], 0.5)]
		report += "\n"
	print(report)
	DirAccess.make_dir_recursive_absolute("res://reports")
	var file := FileAccess.open("res://reports/balance.txt", FileAccess.WRITE)
	if file == null:
		printerr("Cannot write reports/balance.txt")
		quit(1)
		return
	file.store_string(report)
	file.close()
	quit()
