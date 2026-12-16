extends RefCounted

static var recipes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/teams.json"))

var series_count: int
var rules: Dictionary
var figures: Dictionary = {}
var shelves: Dictionary = {}
var bonus := {"coins": 0.0, "speed": 0.0, "crumbs": 0.0, "gold": 0.0}
var combos: Array[String] = []

func _init(config: Dictionary, series: Array) -> void:
	rules = config
	series_count = series.size()
	for i in series.size():
		for figure in series[i].figures:
			figures[figure.id] = figure
			shelves[figure.id] = i

func power(id: String, stage: int, golden: bool) -> float:
	var value: float = rules.rarity_power[figures[id].rarity] * rules.stage_power[stage - 1]
	return value * rules.golden_power if golden else value

func update(ids: Array, forms: Dictionary, golden: Dictionary) -> void:
	combos.clear()
	for role in bonus:
		bonus[role] = 0.0
	var roles := {}
	for id in ids:
		var role: String = figures[id].role
		roles[role] = true
		bonus[role] += rules.per_power[role] * power(id, forms.get(id, 1), golden.has(id))
	if ids.size() == 3:
		if roles.size() == 1:
			combos.append("Бригада")
			bonus[figures[ids[0]].role] *= rules.brigade
		elif roles.size() == 3:
			combos.append("Мастера на все руки")
			for role in bonus:
				bonus[role] *= rules.variety
		if shelves[ids[0]] == shelves[ids[1]] and shelves[ids[1]] == shelves[ids[2]]:
			combos.append("Земляки")
			bonus.coins += rules.countrymen
	bonus.speed = minf(bonus.speed, rules.speed_cap)

# Return just the figures needed for a request, or none if it is impossible.
func matching(request: Dictionary, ids: Array, forms: Dictionary) -> Array:
	var needed := 3 if request.kind in ["series", "variety"] else 2
	var result := []
	var roles := {}
	for id in ids:
		var figure: Dictionary = figures[id]
		match request.kind:
			"figure":
				if id == request.id:
					return [id]
			"role":
				if figure.role == request.role:
					result.append(id)
			"series":
				if shelves[id] == request.series:
					result.append(id)
			"variety":
				if not roles.has(figure.role):
					roles[figure.role] = true
					result.append(id)
			"rare":
				if figure.rarity in ["rare", "secret"]:
					result.append(id)
			"stage":
				if forms.get(id, 1) >= 2:
					result.append(id)
		if result.size() == needed:
			return result
	return []

func choose_guest(owned: Array, ids: Array, forms: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var requests := [{"kind": "variety"}, {"kind": "rare"}, {"kind": "stage"}]
	for role in bonus:
		requests.append({"kind": "role", "role": role})
	for i in series_count:
		requests.append({"kind": "series", "series": i})
	var possible := []
	var preferred := []
	for request in requests:
		if matching(request, owned, forms).is_empty():
			continue
		possible.append(request)
		if matching(request, ids, forms).is_empty():
			preferred.append(request)
	var outside := owned.duplicate()
	for id in ids:
		outside.erase(id)
	var pool := owned if outside.is_empty() else outside
	var specific := {"kind": "figure", "id": pool[rng.randi_range(0, pool.size() - 1)]}
	possible.append(specific)
	if not outside.is_empty():
		preferred.append(specific)
	var choices := possible if preferred.is_empty() else preferred
	return choices[rng.randi_range(0, choices.size() - 1)]
