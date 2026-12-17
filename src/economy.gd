extends RefCounted

const Team = preload("res://src/team.gd")

var team: Team
var found_recipes := {}
var _new_recipes := []
var _check_loaded_team := false
var crumb_fraction := 0.0
var guest := {}
var guest_left := 0.0
var guests_served := 0

var tokens: float = 0.0
var first_day: String = ""
var shop_day := ""
var current_day := ""
var capsules_today := 0
var focus_end := 0.0
var focus_minutes := 0
var break_end := 0.0
var focus_today := 0
var crumbs: int = 0
var hopper: int = 0
var timer: float
var series_index: int = 0
var machine_series: int = 0
var copies: Dictionary = {}
var forms: Dictionary = {}
var owned: Dictionary = {}
var golden: Dictionary = {}
var golden_bought: int = 0
var decor_owned: Dictionary = {}
var decor_active: Dictionary = {}
var upgrades: Dictionary = {"motor": 0, "hopper": 0, "opener": 0, "luck": 0, "sign": 0}
var dry_streak: int = 0
var level_seen: int = 1
var starter_given: bool = false
var _manual_walkers := false
var _walkers: Array[String] = []

var _balance: Dictionary
var _collector: Dictionary
var _thresholds: Array[int] = [0]
var _series: Array
var _index: Dictionary
var _decor: Dictionary = {}
var _groups: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _cooldown: float = 0.0
var _opener_left: float = INF

func _init(balance: Dictionary, series: Array, rng_seed: int = 0, decor: Array = []) -> void:
	_balance = balance
	team = Team.new(balance.team, series)
	_index = team.shelves
	_collector = balance.collector
	for level in range(1, int(_collector.max_level)):
		_thresholds.append(_thresholds[-1] + int(_collector.base_cost + level * _collector.cost_step))
	_series = series
	for item in decor:
		_decor[item.id] = item
	_load_decor({}, {})
	if rng_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = rng_seed
	for i in series.size():
		var groups: Dictionary = {}
		for rarity in balance.rarities:
			groups[rarity] = []
		for figure in series[i].figures:
			groups[figure.rarity].append(figure.id)
		_groups.append(groups)
	timer = interval()

func collector_xp() -> int:
	var stages: int = 0
	for form in forms.values():
		stages += int(form) - 1
	return int(owned.size() * _collector.figure_xp + stages * _collector.stage_xp + golden.size() * _collector.golden_xp)

func xp_for_level(level: int) -> int:
	return _thresholds[level - 1]

func collector_level() -> int:
	return _thresholds.bsearch(collector_xp(), false)

func level_reward(level: int) -> String:
	if level < 2 or level > _collector.max_level:
		return ""
	return _collector.cycle[(level - 2) % _collector.cycle.size()]

func _bonus(key: String) -> float:
	var first: int = 2 + _collector.cycle.find(key)
	var count: int = ceili(float(collector_level() - first + 1) / _collector.cycle.size())
	return count * _collector[key]

func golden_chance() -> float:
	return _balance.golden_chance + _bonus("golden") + team.bonus.gold

func interval() -> float:
	var base: float = _balance.interval * _balance.series_interval_multipliers[machine_series]
	return (1.0 - team.bonus.speed) * (1.0 - _bonus("interval")) * base * pow(_balance.upgrades.motor.interval_factor, upgrades.motor)

func capacity() -> int:
	return int(_balance.capacity + _bonus("hopper") + upgrades.hopper * _balance.upgrades.hopper.extra)

## The auto-opener is always slower than the machine, so part of the capsules
## stays in the hopper and its size keeps mattering.
func opener_interval() -> float:
	if upgrades.opener == 0:
		return INF
	return interval() * float(_balance.upgrades.opener.arrival_factors[upgrades.opener - 1])

func odds() -> Dictionary:
	var result: Dictionary = {}
	for rarity in _balance.rarities:
		result[rarity] = _balance.rarities[rarity].chance
	var rare_cut: float = result.rare * (1.0 - _balance.series_rare_factors[machine_series])
	result.rare -= rare_cut
	result.common += rare_cut
	for rarity in ["uncommon", "rare"]:
		var extra: float = result[rarity] * upgrades.luck * _balance.upgrades.luck.bonus
		result[rarity] += extra
		result.common -= extra
	return result

func sign_bonus() -> float:
	return upgrades.sign * _balance.upgrades.sign.income

func income_per_minute() -> float:
	var base: float = 0.0
	var completed: int = 0
	for i in _series.size():
		if is_series_complete(i):
			completed += 1
		for figure in _series[i].figures:
			if owned.has(figure.id):
				var income: float = _balance.rarities[figure.rarity].income * _balance.form_income[form_of(figure.id) - 1]
				base += income * _balance.golden_income if is_golden(figure.id) else income
	base *= (1.0 + team.bonus.coins) * (1.0 + found_recipes.size() * team.rules.recipe_income)
	return base * (1.0 + sign_bonus()) * (1.0 + _bonus("income")) * (1.0 + completed * _balance.series_bonus)

func advance(seconds: float) -> Dictionary:
	_advance_guest(seconds)
	var remaining: float = maxf(0.0, seconds)
	_cooldown = maxf(0.0, _cooldown - remaining)
	var opened: Array = []
	var added: int = 0
	var period: float = interval()
	var limit: int = capacity()
	var cadence: float = opener_interval()
	var rate: float = income_per_minute() / 60.0
	var chances: Dictionary = odds()
	var gold_chance: float = golden_chance()
	var complete: bool = is_series_complete(machine_series)
	_opener_left = minf(_opener_left, cadence)
	while remaining > 0.0:
		var arrival: float = timer if hopper < limit else INF
		# Skip empty opener ticks, retaining the phase. Arrivals win ties.
		if hopper == 0 and cadence < INF and _opener_left < minf(arrival, remaining):
			_opener_left += ceil((minf(arrival, remaining) - _opener_left) / cadence) * cadence
		var step: float = minf(remaining, minf(arrival, _opener_left))
		tokens += rate * step
		remaining -= step
		if hopper < limit:
			timer -= step
			if timer <= 1e-9:
				hopper += 1
				added += 1
				timer = period
		else:
			timer = period
		_opener_left -= step
		if _opener_left <= 1e-9:
			_opener_left = cadence
			if hopper > 0:
				hopper -= 1
				var result: Dictionary = _open_capsule(chances, complete, gold_chance)
				opened.append(result)
				if result.is_new:
					complete = is_series_complete(machine_series)
				if result.is_new or result.golden:
					period = interval()
					cadence = opener_interval()
					_opener_left = minf(_opener_left, cadence)
					limit = capacity()
					gold_chance = golden_chance()
					rate = income_per_minute() / 60.0
	return {"capsules_added": added, "opened": opened}

func advance_offline(seconds: float) -> int:
	_advance_guest(seconds)
	var before: int = hopper
	var limit: int = capacity()
	var period: float = interval()
	if hopper < limit:
		timer -= maxf(seconds, 0.0)
		while timer <= 1e-9 and hopper < limit:
			hopper += 1
			timer += period
	if hopper >= limit:
		timer = period
	return hopper - before

## Welcome pack, once per save: a new player has something to open right away.
func grant_starter() -> int:
	if starter_given:
		return 0
	starter_given = true
	var added: int = clampi(int(_balance.starter_capsules), 0, capacity() - hopper)
	hopper += added
	if hopper >= capacity():
		timer = interval()
	return added

func click_crank() -> bool:
	if _cooldown > 1e-9 or hopper >= capacity():
		return false
	_cooldown = _balance.crank_cooldown
	timer -= _balance.crank_seconds
	if timer <= 1e-9:
		hopper += 1
		timer = interval()
	return true

func _draw(chances: Dictionary, complete: bool) -> String:
	if not complete and dry_streak >= _balance.pity * _balance.series_pity_multipliers[machine_series]:
		var missing: Array[String] = []
		for figure in _series[machine_series].figures:
			if figure.rarity != "secret" and not owned.has(figure.id):
				missing.append(figure.id)
		if not missing.is_empty():
			return missing[_rng.randi_range(0, missing.size() - 1)]
	var roll: float = _rng.randf()
	var selected: String = "common"
	for rarity in chances:
		roll -= chances[rarity]
		if roll < 0.0:
			selected = rarity
			break
	var pool: Array = _groups[machine_series][selected]
	return pool[_rng.randi_range(0, pool.size() - 1)]

func _rarity(id: String) -> String:
	return team.figures[id].rarity

func open_capsule() -> Dictionary:
	if hopper <= 0:
		return {}
	hopper -= 1
	return _open_capsule(odds(), false, golden_chance())

func start_focus(minutes: int, now: float) -> void:
	if float(minutes) not in _balance.focus.minutes or focus_end > 0 or break_end > 0:
		return
	focus_minutes = minutes
	focus_end = now + minutes * 60

func cancel_focus() -> void:
	focus_end = 0.0
	focus_minutes = 0

func start_break(minutes: int, now: float) -> void:
	if float(minutes) in _balance.focus.breaks and focus_end == 0 and break_end == 0:
		break_end = now + minutes * 60

func cancel_break() -> void:
	break_end = 0.0

func finish_focus(now: float) -> Dictionary:
	var opened := []
	if focus_end <= 0 or now < focus_end:
		return {"capsules": 0, "opened": opened}
	var count := mini(floori(float(focus_minutes) / _balance.focus.reward_per),
		int(_balance.focus.daily_cap) - focus_today)
	cancel_focus()
	focus_today += count
	for i in count:
		if hopper < capacity():
			hopper += 1
		else:
			opened.append(_open_capsule(odds(), is_series_complete(machine_series), golden_chance()))
	return {"capsules": count, "opened": opened}

func set_day(day: String) -> void:
	current_day = day
	if first_day.is_empty():
		first_day = day
	if day == shop_day:
		return
	var previous: Variant = _day_number(shop_day)
	var next: Variant = _day_number(day)
	if previous == null or next == null or next > previous:
		shop_day = day
		capsules_today = 0
		focus_today = 0

func _day_number(day: String) -> Variant:
	if day.is_valid_int():
		return day.to_int()
	var parts := day.split("-")
	if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return null
	for part in parts:
		if not part.is_valid_int() or part.begins_with("+"):
			return null
	var year := parts[0].to_int()
	var month := parts[1].to_int()
	var date := parts[2].to_int()
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var lengths := [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if month < 1 or month > 12 or date < 1 or date > lengths[month - 1]:
		return null
	@warning_ignore("integer_division")
	return Time.get_unix_time_from_datetime_string(day) / 86400

func play_day() -> int:
	var first: Variant = _day_number(first_day)
	var today: Variant = _day_number(current_day)
	if first == null or today == null:
		return 1
	return 1 + maxi(0, today - first)

func series_wait() -> int:
	var next := series_index + 1
	if next >= _series.size():
		return 0
	return maxi(0, int(_balance.series_days[next]) - play_day())

func capsule_cost() -> int:
	var shop: Dictionary = _balance.shop_capsule
	return roundi(clampf(shop.cost * pow(shop.growth, capsules_today), 0.0, 1e15))

func buy_capsule() -> Dictionary:
	var cost := capsule_cost()
	if cost <= 0 or tokens < cost:
		return {}
	tokens -= cost
	capsules_today += 1
	# A new team can change the interval, but keep the pending arrival intact.
	var pending := timer
	var result := _open_capsule(odds(), false, golden_chance())
	timer = pending
	return result

func _open_capsule(chances: Dictionary, complete: bool, gold_chance: float) -> Dictionary:
	var id: String = _draw(chances, complete)
	var became_golden: bool = _rng.randf() < gold_chance and not is_golden(id)
	var old_period: float = interval() if became_golden or not owned.has(id) else 0.0
	if became_golden:
		golden[id] = true
	var rarity: String = _rarity(id)
	var fresh: bool = _add_copy(id)
	if old_period > 0.0:
		_refresh_team(old_period)
	var reward: int = 0
	if fresh:
		dry_streak = 0
	else:
		dry_streak += 1
		reward = int(_balance.rarities[rarity].crumbs)
		crumb_fraction += reward * team.bonus.crumbs
		var extra := floori(crumb_fraction + 1e-9)
		crumb_fraction = maxf(0.0, crumb_fraction - extra)
		reward += extra
		crumbs += reward
	return {"id": id, "rarity": rarity, "is_new": fresh, "crumbs": reward, "golden": became_golden}

func _refresh_team(old_period: float) -> void:
	var ids := walker_ids()
	team.update(ids, forms, golden)
	timer *= interval() / old_period
	_find_recipes(ids)
	_advance_guest(0.0)

func _find_recipes(ids: Array) -> void:
	_check_loaded_team = false
	if ids.size() != 3:
		return
	for recipe in Team.recipes:
		if found_recipes.has(recipe.id):
			continue
		var members: Array = recipe.members
		if members[0] in ids and members[1] in ids and members[2] in ids:
			found_recipes[recipe.id] = true
			crumbs += int(team.rules.recipe_crumbs)
			_new_recipes.append(recipe)

func check_recipes() -> Array:
	if _check_loaded_team:
		_find_recipes(walker_ids())
	var found := _new_recipes
	_new_recipes = []
	return found

func _guest_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_rng.seed, guests_served])
	return rng

func _advance_guest(seconds: float) -> void:
	if not guest.is_empty():
		return
	guest_left = maxf(0.0, guest_left - maxf(0.0, seconds))
	if guest_left <= 1e-9 and owned.size() >= 3:
		guest = team.choose_guest(owned.keys(), walker_ids(), forms, _guest_rng())

func can_serve() -> bool:
	return not guest.is_empty() and not team.matching(guest, walker_ids(), forms).is_empty()

func guest_reward() -> Dictionary:
	var rules := team.rules
	return {"tokens": maxf(rules.guest_min_tokens, income_per_minute() * rules.guest_income_minutes),
		"crumbs": int(rules.guest_crumbs + rules.guest_crumbs_step * mini(guests_served, 20)),
		"golden": (guests_served + 1) % int(rules.guest_golden_every) == 0 and golden.size() < owned.size()}

func serve_guest() -> Dictionary:
	if not can_serve():
		return {}
	var reward := guest_reward()
	tokens += reward.tokens
	crumbs += reward.crumbs
	guests_served += 1
	guest = {}
	guest_left = team.rules.guest_wait
	var id := ""
	if reward.golden:
		var candidates := owned.keys().filter(func(key): return not is_golden(key))
		candidates.sort()
		id = candidates[_guest_rng().randi_range(0, candidates.size() - 1)]
		var old_period := interval()
		golden[id] = true
		_refresh_team(old_period)
	reward.golden = id
	return reward

func is_golden(id: String) -> bool:
	return golden.has(id)

func walker_ids() -> Array[String]:
	if _manual_walkers:
		return _walkers.duplicate()
	var ids: Array[String] = []
	ids.assign(owned.keys())
	ids.sort_custom(_prefer_walker)
	return ids.slice(0, 3)

func _prefer_walker(a: String, b: String) -> bool:
	if is_golden(a) != is_golden(b):
		return is_golden(a)
	if form_of(a) != form_of(b):
		return form_of(a) > form_of(b)
	const RANK := ["common", "uncommon", "rare", "secret"]
	var diff := RANK.find(_rarity(a)) - RANK.find(_rarity(b))
	return diff > 0 if diff != 0 else a < b

func toggle_walker(id: String) -> void:
	if not owned.has(id):
		return
	var old_period := interval()
	if not _manual_walkers:
		_walkers = walker_ids()
		_manual_walkers = true
	if id in _walkers:
		_walkers.erase(id)
	else:
		if _walkers.size() == 3:
			_walkers.pop_front()
		_walkers.append(id)
	_refresh_team(old_period)

func load_walkers(choice: Variant) -> void:
	var old_period := interval()
	_set_walkers(choice)
	_refresh_team(old_period)

func _set_walkers(choice: Variant) -> void:
	_manual_walkers = choice is Array
	_walkers.clear()
	if _manual_walkers:
		for id in choice:
			if id is String and owned.has(id) and id not in _walkers:
				_walkers.append(id)
				if _walkers.size() == 3:
					break

func golden_count(series_i: int) -> Array:
	if series_i < 0 or series_i >= _series.size():
		return [0, 0]
	var count: int = 0
	for figure in _series[series_i].figures:
		if is_golden(figure.id):
			count += 1
	return [count, _series[series_i].figures.size()]

func golden_capsule_cost() -> int:
	return roundi(_balance.golden_capsule_cost * pow(_balance.golden_capsule_growth, golden_bought))

func _golden_candidates() -> Array[String]:
	var ids: Array[String] = []
	for figure in _series[machine_series].figures:
		if owned.has(figure.id) and not is_golden(figure.id):
			ids.append(figure.id)
	return ids

func can_buy_golden() -> bool:
	return tokens >= golden_capsule_cost() and not _golden_candidates().is_empty()

func buy_golden_capsule() -> Dictionary:
	var cost: int = golden_capsule_cost()
	if tokens < cost:
		return {}
	var ids := _golden_candidates()
	if ids.is_empty():
		return {}
	var id: String = ids[_rng.randi_range(0, ids.size() - 1)]
	tokens -= cost
	golden_bought += 1
	var old_period: float = interval()
	golden[id] = true
	_refresh_team(old_period)
	return {"id": id, "rarity": _rarity(id)}

func gild_cost(id: String) -> int:
	return int(print_cost(id) * _balance.golden_gild_factor) if _index.has(id) else -1

func can_gild(id: String) -> bool:
	return _index.has(id) and owned.has(id) and not is_golden(id) and crumbs >= gild_cost(id) \
		and (_rarity(id) == "secret" or copies_of(id) >= _balance.merge_costs[1])

func gild(id: String) -> bool:
	if not can_gild(id):
		return false
	crumbs -= gild_cost(id)
	var old_period: float = interval()
	golden[id] = true
	_refresh_team(old_period)
	return true

func _load_decor(purchased: Dictionary, active: Dictionary) -> void:
	decor_owned.clear()
	decor_active.clear()
	for item in _decor.values():
		if item.has("level"):
			continue
		if item.price == 0 or _flag(purchased.get(item.id)):
			decor_owned[item.id] = true
			if item.price == 0:
				decor_active[item.slot] = item.id
	for slot in active:
		var id: Variant = active[slot]
		if id is String and is_decor_owned(id) and _decor[id].slot == slot:
			decor_active[slot] = id

func is_decor_owned(id: String) -> bool:
	if _decor.has(id) and _decor[id].has("level"):
		return collector_level() >= _decor[id].level
	return decor_owned.has(id)

func is_decor_active(id: String) -> bool:
	return _decor.has(id) and decor_active.get(_decor[id].slot) == id

func buy_decor(id: String) -> bool:
	if not _decor.has(id) or _decor[id].has("level") or is_decor_owned(id) or tokens < _decor[id].price:
		return false
	tokens -= _decor[id].price
	decor_owned[id] = true
	return toggle_decor(id)

func toggle_decor(id: String) -> bool:
	if not is_decor_owned(id):
		return false
	var slot: String = _decor[id].slot
	if slot in ["garland", "crown"] and is_decor_active(id):
		decor_active.erase(slot)
	else:
		decor_active[slot] = id
	return true

func form_of(id: String) -> int:
	return int(forms.get(id, 1)) if owned.has(id) else 0

func copies_of(id: String) -> int:
	return int(copies.get(id, 1)) if owned.has(id) else 0

func _add_copy(id: String) -> bool:
	var fresh: bool = not owned.has(id)
	copies[id] = copies_of(id) + 1
	if fresh:
		owned[id] = true
		forms[id] = 1
	return fresh

func merge_target(id: String) -> int:
	if not _index.has(id) or _rarity(id) == "secret":
		return -1
	var step: int = maxi(form_of(id), 1) - 1
	return int(_balance.merge_costs[step]) if step < _balance.merge_costs.size() else -1

func can_merge(id: String) -> bool:
	var target: int = merge_target(id)
	return target > 0 and copies_of(id) >= target

func merge(id: String) -> bool:
	if not can_merge(id):
		return false
	var old_period: float = interval()
	forms[id] = form_of(id) + 1
	_refresh_team(old_period)
	return true

func mergeable(series_i: int) -> Array:
	var ids: Array[String] = []
	if series_i >= 0 and series_i < _series.size():
		for figure in _series[series_i].figures:
			if can_merge(figure.id):
				ids.append(figure.id)
	return ids

func series_stars(i: int) -> Array:
	var gained: int = 0
	var total: int = 0
	if i >= 0 and i < _series.size():
		for figure in _series[i].figures:
			if figure.rarity != "secret":
				total += _balance.merge_costs.size()
				gained += maxi(0, form_of(figure.id) - 1)
	return [gained, total]

func is_series_maxed(i: int) -> bool:
	var stars: Array = series_stars(i)
	return stars[1] > 0 and stars[0] == stars[1]

func print_cost(id: String) -> int:
	if not _index.has(id):
		return -1
	return int(_balance.rarities[_rarity(id)].print * _balance.print_multipliers[_index[id]])

func can_print(id: String) -> bool:
	if not _index.has(id) or _index[id] > series_index:
		return false
	if crumbs < print_cost(id):
		return false
	if _rarity(id) == "secret":
		return not owned.has(id) and is_series_complete(_index[id])
	return copies_of(id) < _balance.merge_costs[-1]

func print_figure(id: String) -> bool:
	if not can_print(id):
		return false
	crumbs -= print_cost(id)
	var old_period: float = interval()
	_add_copy(id)
	_refresh_team(old_period)
	return true

func upgrade_cost(key: String) -> int:
	if not upgrades.has(key):
		return -1
	var config: Dictionary = _balance.upgrades[key]
	if config.has("max") and upgrades[key] >= config.max:
		return -1
	return roundi(config.cost * pow(config.growth, upgrades[key]))

func buy_upgrade(key: String) -> bool:
	var cost: int = upgrade_cost(key)
	if cost < 0 or tokens < cost:
		return false
	var old_period: float = interval()
	var old_cadence: float = opener_interval()
	tokens -= cost
	upgrades[key] += 1
	if key == "motor":
		timer = interval() * (timer / old_period)
	if key == "opener" or (key == "motor" and old_cadence < INF):
		_opener_left = opener_interval() * (_opener_left / old_cadence if old_cadence < INF else 1.0)
	return true

func is_series_complete(index: int) -> bool:
	if index < 0 or index >= _series.size():
		return false
	for figure in _series[index].figures:
		if figure.rarity != "secret" and not owned.has(figure.id):
			return false
	return true

func can_advance_series() -> bool:
	return series_index + 1 < _series.size() and is_series_complete(series_index) and series_wait() == 0

func next_series() -> bool:
	if not can_advance_series():
		return false
	series_index += 1
	return set_machine_series(series_index)

func set_machine_series(i: int) -> bool:
	if i < 0 or i > series_index:
		return false
	var fraction: float = timer / interval()
	machine_series = i
	timer = interval() * fraction
	return true

func to_dict() -> Dictionary:
	# JSON numbers cannot preserve every bit of a 64-bit RNG state.
	return {"tokens": tokens, "crumbs": crumbs, "hopper": hopper, "timer": timer,
		"focus_end": focus_end, "focus_minutes": focus_minutes, "break_end": break_end, "focus_today": focus_today,
		"first_day": first_day, "shop_day": shop_day, "capsules_today": capsules_today,
		"crumb_fraction": crumb_fraction, "found_recipes": found_recipes.duplicate(),
		"guest": guest.duplicate(), "guest_left": guest_left, "guests_served": guests_served,
		"walkers": _walkers.duplicate() if _manual_walkers else null,
		"machine_series": machine_series, "copies": copies.duplicate(), "forms": forms.duplicate(),
		"golden": golden.duplicate(), "golden_bought": golden_bought,
		"decor_owned": decor_owned.duplicate(), "decor_active": decor_active.duplicate(),
		"series_index": series_index, "owned": owned.duplicate(), "upgrades": upgrades.duplicate(),
		"level_seen": level_seen, "dry_streak": dry_streak, "starter_given": starter_given, "cooldown": _cooldown,
		"opener_left": _opener_left if is_finite(_opener_left) else null,
		"seed": str(_rng.seed), "rng_state": str(_rng.state)}

static func _map(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _flag(value: Variant) -> bool:
	return value is bool and value

static func _number(value: Variant, fallback := 0.0) -> float:
	if (value is float or value is int) and is_finite(value):
		return value
	return fallback

static func _count(value: Variant, maximum := 9007199254740991, minimum := 0) -> int:
	return int(clampf(_number(value, minimum), minimum, maximum))

static func _rng_value(value: Variant, fallback: int) -> int:
	if value is String and value.is_valid_int():
		return value.to_int()
	if value is int or (value is float and absf(value) < 9.22e18):
		return int(value)
	return fallback

func _load_guest(request: Dictionary) -> Dictionary:
	match request.get("kind"):
		"variety", "rare", "stage":
			return {"kind": request.kind}
		"figure":
			if request.get("id") is String and owned.has(request.id):
				return {"kind": "figure", "id": request.id}
		"role":
			if request.get("role") is String and team.bonus.has(request.role):
				return {"kind": "role", "role": request.role}
		"series":
			var index := _number(request.get("series"), -1.0)
			if index >= 0 and index < _series.size() and index == floor(index):
				return {"kind": "series", "series": int(index)}
	return {}

func from_dict(state: Variant) -> void:
	var d := _map(state)
	# Far above anything the economy reaches, and still short enough for the counter.
	tokens = clampf(_number(d.get("tokens")), 0.0, 1e15)
	first_day = d.first_day if d.get("first_day") is String else ""
	shop_day = d.shop_day if d.get("shop_day") is String else ""
	current_day = shop_day
	capsules_today = _count(d.get("capsules_today"), 40)
	focus_today = _count(d.get("focus_today"), int(_balance.focus.daily_cap))
	focus_end = maxf(0.0, _number(d.get("focus_end")))
	focus_minutes = _count(d.get("focus_minutes"))
	if focus_end == 0 or float(focus_minutes) not in _balance.focus.minutes:
		cancel_focus()
	break_end = maxf(0.0, _number(d.get("break_end"))) if focus_end == 0 else 0.0
	series_index = _count(d.get("series_index"), _series.size() - 1)
	machine_series = _count(_number(d.get("machine_series"), series_index), series_index)
	crumbs = _count(d.get("crumbs"))
	var levels := _map(d.get("upgrades"))
	for key in upgrades:
		upgrades[key] = _count(levels.get(key), int(_balance.upgrades[key].get("max", 200)))
	golden_bought = _count(d.get("golden_bought"), _index.size())
	golden.clear()
	owned.clear()
	copies.clear()
	forms.clear()
	var collection := _map(d.get("owned"))
	var gold := _map(d.get("golden"))
	var amounts := _map(d.get("copies"))
	var stages := _map(d.get("forms"))
	for id in collection:
		if not _index.has(id) or not _flag(collection[id]):
			continue
		owned[id] = true
		if _flag(gold.get(id)):
			golden[id] = true
		copies[id] = maxi(1, _count(amounts.get(id)))
		forms[id] = 1
		if _rarity(id) != "secret":
			forms[id] = _count(stages.get(id), _balance.form_income.size(), 1)
	var choice: Variant = d.get("walkers")
	if choice is Array and not choice.all(func(id): return id is String):
		choice = null
	_set_walkers(choice)
	team.update(walker_ids(), forms, golden)
	crumb_fraction = _number(d.get("crumb_fraction"))
	if crumb_fraction < 0 or crumb_fraction >= 1:
		crumb_fraction = 0.0
	found_recipes.clear()
	var recipes := _map(d.get("found_recipes"))
	for recipe in Team.recipes:
		if _flag(recipes.get(recipe.id)):
			found_recipes[recipe.id] = true
	_new_recipes.clear()
	_check_loaded_team = true
	guest = _load_guest(_map(d.get("guest")))
	guest_left = clampf(_number(d.get("guest_left")), 0, team.rules.guest_wait)
	guests_served = _count(d.get("guests_served"))
	hopper = _count(d.get("hopper"), capacity())
	timer = interval() if hopper == capacity() else clampf(_number(d.get("timer"), interval()), 0, interval())
	_load_decor(_map(d.get("decor_owned")), _map(d.get("decor_active")))
	level_seen = _count(d.get("level_seen"), collector_level(), 1)
	dry_streak = _count(d.get("dry_streak"))
	starter_given = _flag(d.get("starter_given"))
	_cooldown = clampf(_number(d.get("cooldown")), 0, _balance.crank_cooldown)
	_opener_left = opener_interval()
	if upgrades.opener > 0:
		_opener_left = clampf(_number(d.get("opener_left"), _opener_left), 0, _opener_left)
	_rng.seed = _rng_value(d.get("seed"), _rng.seed)
	_rng.state = _rng_value(d.get("rng_state"), _rng.state)
