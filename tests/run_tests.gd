extends SceneTree

const Economy = preload("res://src/economy.gd")
const Store = preload("res://src/save_store.gd")
const Hints = preload("res://src/hints.gd")
const Log = preload("res://src/event_log.gd")
const Simulator = preload("res://tools/simulate.gd")
const Walkers = preload("res://src/walkers.gd")

var balance: Dictionary
var series: Array
var decor: Array
var failures: int = 0
var checks: int = 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func game() -> Economy:
	return Economy.new(balance, series, 12345)

func _initialize() -> void:
	balance = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	series = Simulator.load_series(balance)
	decor = JSON.parse_string(FileAccess.get_file_as_string("res://data/decor.json"))
	check(balance.golden_chance > 0.0 and decor.size() == 16, "gold and shop data")
	test_focus()
	test_hints()
	test_team()
	test_guests()
	test_coin_sinks()
	test_save_validation()
	for role in balance.team.per_power:
		balance.team.per_power[role] = 0.0
	balance.team.countrymen = 0.0
	balance.team.recipe_income = 0.0
	balance.team.recipe_crumbs = 0
	test_collector()
	test_walkers()
	test_walker_outline()
	test_time()
	for key in ["income", "hopper", "interval", "golden"]:
		balance.collector[key] = 0.0
	balance.golden_chance = 0.0
	balance.golden_capsule_cost = 3000
	balance.golden_capsule_growth = 1.15
	balance.golden_gild_factor = 10
	var fixed_prices := {"machine_mint": 2000, "machine_night": 20000, "machine_gold": 500000, "theme_forest": 5000,
		"theme_ocean": 40000, "theme_sunset": 150000, "garland": 10000, "crown": 80000}
	for item in decor:
		if not item.has("level"):
			item.price = fixed_prices.get(item.id, 0)
	# Rule tests use fixed values, so that balance tuning does not break them.
	balance.print_multipliers = [1, 2, 3, 4]
	balance.series_rare_factors = [1, 1, 1, 1]
	test_draws()
	test_print_and_series()
	test_merges()
	test_series_schedule()
	test_series_edges()
	test_starter()
	test_upgrades()
	test_files()
	test_gold()
	test_shop()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func test_focus() -> void:
	var e := game()
	e.from_dict({"tokens": 42})
	check(e.focus_end == 0 and e.focus_minutes == 0 and e.break_end == 0 and e.focus_today == 0, "legacy focus defaults")
	e.from_dict({"focus_end": 12, "focus_minutes": "25", "break_end": [], "focus_today": false})
	check(e.focus_end == 0 and e.break_end == 0 and e.focus_today == 0, "invalid timer fields")
	e.set_day("2026-12-17")
	e.start_focus(25, 100)
	check(e.finish_focus(1599).capsules == 0 and e.focus_end == 1600, "early focus check")
	check(e.finish_focus(1600).capsules == 1 and e.hopper == 1, "25 minute reward")
	e.start_focus(50, 2000)
	var loaded := game()
	loaded.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(loaded.focus_end == 5000 and loaded.focus_minutes == 50 and loaded.focus_today == 1, "saved focus")
	check(loaded.finish_focus(5100).capsules == 2 and loaded.hopper == 3, "offline 50 minute reward")
	e.from_dict(loaded.to_dict())
	check(e.finish_focus(5200).capsules == 0 and e.hopper == 3, "no duplicate on relaunch")
	e.start_focus(25, 5300)
	e.cancel_focus()
	check(e.finish_focus(7000).capsules == 0 and e.focus_today == 3, "cancelled focus")
	e.start_break(10, 7000)
	loaded.from_dict(e.to_dict())
	check(loaded.break_end == 7600 and loaded.focus_end == 0, "saved break")
	e.cancel_break()
	e.hopper = e.capacity()
	var full := e.hopper
	e.start_focus(25, 8000)
	var reward := e.finish_focus(9500)
	check(reward.opened.size() == 1 and e.hopper == full and not e.owned.is_empty(), "overflow opens immediately")
	e.focus_today = 15
	e.start_focus(50, 10000)
	check(e.finish_focus(13000).capsules == 1 and e.focus_today == 16, "partial focus reward")
	e.start_focus(25, 13000)
	check(e.finish_focus(14500).capsules == 0 and e.focus_end == 0, "daily focus cap")
	e.set_day("2026-12-16")
	check(e.focus_today == 16, "clock rollback keeps cap")
	e.set_day("2026-12-18")
	check(e.focus_today == 0, "new focus day")

func test_hints() -> void:
	check(Hints.crumbs(1) == "1 крошка" and Hints.crumbs(3) == "3 крошки"
		and Hints.crumbs(5) == "5 крошек" and Hints.crumbs(11) == "11 крошек", "crumb endings")
	check(Hints.counted(2, "редкая", "редкие", "редких") == "2 редкие"
		and Hints.counted(1, "секретная", "секретные", "секретных") == "1 секретная", "rarity endings")
	check(Hints.shown_inserts({}, true, 2) == [0, 1, 2], "old save skips unlocked inserts")
	check(0 in Hints.shown_inserts(JSON.parse_string('{"inserts":[0]}'), true, 0), "insert survives JSON reload")
	check(Hints.shown_inserts({}, false, 0) == [] and Hints.shown_inserts({"inserts": [0]}, true, 2) == [0],
		"new save and explicit insert progress")
	var g := game()
	var h := Hints.new({}, false)
	check(h.current(g, 0) == "crank", "empty tray skips unavailable steps")
	g.hopper = 2
	check(h.current(g, 0) == "open", "manual opening comes first")
	check(h.finish("team") and not h.finish("team"), "early action counts once")
	check(h.finish("open") and h.current(g, 0) == "open_all", "two capsules allow batch")
	g.hopper = 1
	check(h.current(g, 0) == "crank" and not h.empty_after_open(1), "one left hides batch")
	check(h.empty_after_open(0) and h.finish("open_all"), "empty after manual opening")
	check(h.finish("crank") and h.current(g, 0) == "away", "away requires three actions")
	check(h.finish("away", true) and h.current(g, 0) == "", "dismiss only current hint")
	check(Hints.new({}, true).current(g, 0) == "", "old save")
	g.hopper = 3
	check(Hints.new({"hints": ["open"]}, true).current(g, 0) == "open_all", "resume progress")
	check(Hints.new({}, false, true).current(g, 0) == "", "demo hides hints")
	check(Hints.new({}, true, true, "merge").current(g, 0) == "merge", "forced demo hint")
	var progress := {"hints": ["team"]}
	var preview := Hints.new(progress, true, false, "away")
	check(preview.current(g, 0) == "away", "forced hint")
	preview.finish("away", true)
	check(preview.current(g, 0) == "" and progress.hints == ["team"], "preview leaves progress alone")
	h = Hints.new({"hints": ["crank"]}, false)
	check(not h.empty_after_open(0), "auto opener alone does not complete batch")
	g.from_dict({"owned": {"s1_c1": true, "s1_c2": true, "s1_c3": true}, "copies": {"s1_c1": 3}})
	g.hopper = 0
	g.tokens = g.upgrade_cost("motor")
	check(h.current(g, 0) == "team", "team before upgrades")
	var cards := Hints.new({}, false)
	cards.finish("open")
	check(cards.current(g, 0) == "crank", "crank before card")
	cards.finish("crank")
	check(cards.current(g, 0) == "card" and cards.finish("card") and cards.current(g, 0) == "team",
		"card before team")
	var shelf := game()
	shelf.owned.s1_c1 = true
	cards = Hints.new({"hints": ["crank", "open"]}, false)
	check(cards.current(shelf, 0) != "card", "one figure is too early")
	shelf.owned.s1_c2 = true
	check(cards.current(shelf, 0) == "card" and h.current(shelf, 0) != "card", "two figures after open")
	h.finish("team")
	check(h.current(g, 0) == "upgrade", "affordable upgrade before merge")
	h.finish("upgrade")
	check(h.current(g, 0) == "merge" and h.current(g, 1) == "", "only shown shelf")
	var boxes: Array[Rect2] = [Rect2(122, 2, 166, 28), Rect2(292, 0, 36, 62)]
	var polygon := Walkers.outline(boxes)
	check(Geometry2D.is_point_in_polygon(Vector2(277, 14), polygon)
		and Geometry2D.is_point_in_polygon(Vector2(310, 5), polygon), "hint close and walker in outline")

func test_walkers() -> void:
	var g := game()
	check(g.walker_ids().is_empty(), "no figures outside at start")
	g.from_dict({"owned": {"s1_c1": true, "s1_c2": true, "s1_r1": true, "s1_u1": true},
		"golden": {"s1_c1": true}, "forms": {"s1_c2": 3}})
	check(g.walker_ids() == ["s1_c1", "s1_c2", "s1_r1"], "old save ranks gold, stage, rarity")
	var copy := game()
	copy.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	copy.golden.s1_u1 = true
	check(copy.walker_ids() == ["s1_u1", "s1_c1", "s1_c2"], "auto remains live after load")
	g.toggle_walker("s1_u1")
	check(g.walker_ids() == ["s1_c2", "s1_r1", "s1_u1"], "fourth sends oldest home")
	copy.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(copy.walker_ids() == g.walker_ids(), "manual order saved")
	copy.toggle_walker("s1_c1")
	check(copy.walker_ids() == ["s1_r1", "s1_u1", "s1_c1"], "oldest preserved after load")
	for id in copy.walker_ids():
		copy.toggle_walker(id)
	g.from_dict(JSON.parse_string(JSON.stringify(copy.to_dict())))
	g.toggle_walker("s1_s1")
	check(g.walker_ids().is_empty(), "empty choice persists, cannot select unowned")
	g.from_dict({"owned": {"s1_c1": true}})
	check(g.walker_ids() == ["s1_c1"], "old save resets manual selection")

func test_walker_outline() -> void:
	for layout in [[137, 271, 307], [307, 461], [140, 176, 460], [308, 344, 380], [272, 308]]:
		var boxes: Array[Rect2] = []
		for x in layout:
			boxes.append(Walkers.capture_box(Rect2(x - 15, 32 if x < 290 else 2, 30, 30)))
		var polygon := Walkers.outline(boxes)
		check(not Geometry2D.triangulate_polygon(polygon).is_empty(), "simple outline " + str(layout))
		for x in layout:
			check(Geometry2D.is_point_in_polygon(Vector2(x, 47 if x < 290 else 17), polygon), "walker inside")
		check(not Geometry2D.is_point_in_polygon(Vector2(220, 45), polygon), "hopper gap passes clicks")
		check(not Geometry2D.is_point_in_polygon(Vector2(420, 15), polygon), "shelf gap passes clicks")
	var w := Walkers.new()
	var rng := RandomNumberGenerator.new()
	w.sync(["a", "b", "c"])
	w.stroll(0, 1, 0.0, 1.5)
	for frame in 31:
		w.advance(frame / 20.0, rng, true)
		var polygon := Walkers.outline(w.boxes)
		check(not Geometry2D.triangulate_polygon(polygon).is_empty(), "simple crossing")
		check(Geometry2D.is_point_in_polygon(w.art[0].get_center(), polygon), "crossing covered")
	check(w.art[0].end.y == 32 and w.strolling == -1, "lands on shelf")
	w.click(0, 2.0)
	w.advance(2.24, rng, true)
	check(w.art[0].end.y < 32 and w.art[0].position.y >= 0 and w.caption == "a", "visible upper hop")
	w.advance(3.5, rng, true)
	check(w.caption == "" and not w.advance(3.6, rng, true), "caption clears and redraws stop")

func test_collector() -> void:
	var g := Economy.new(balance, series, 123, decor)
	check(g.collector_xp() == 0 and g.collector_level() == 1, "empty collection")
	g.crumbs = 100000
	for i in 9:
		g.print_figure("s1_c1")
	check(g.collector_xp() == 10, "copies grant no XP")
	check(g.merge("s1_c1") and g.collector_xp() == 20, "first evolution")
	check(g.merge("s1_c1") and g.collector_xp() == 30 and g.collector_level() == 1, "second evolution")
	check(g.gild("s1_c1") and g.collector_xp() == 70 and g.collector_level() == 2, "gold XP stacks")
	check(is_equal_approx(g.income_per_minute(), 8.4), "income perk")
	g.print_figure("s1_c2")
	check(g.collector_level() == 3 and g.capacity() == 13, "hopper perk")
	var threshold := 0
	for level in range(2, 31):
		threshold += 30 + 6 * (level - 1)
		check(g.xp_for_level(level) == threshold, "threshold %d" % level)
		check(g.level_reward(level) == ["decor", "golden", "income", "hopper", "interval"][level % 5],
			"reward %d" % level)
	g.tokens = 1000000
	for item in decor:
		if item.has("level"):
			check(not g.is_decor_owned(item.id) and not g.toggle_decor(item.id) and not g.buy_decor(item.id),
				"locked " + item.id)
	g.from_dict({"owned": {"s1_c1": true, "s1_c2": true, "s1_c3": true, "s1_c4": true},
		"golden": {"s1_c1": true, "s1_c2": true}, "forms": {"s1_c1": 2}, "hopper": 13,
		"decor_owned": {"machine_pink": true}, "decor_active": {"machine": "machine_pink"}})
	check(g.level_seen == 1 and g.collector_level() == 4 and g.hopper == 13 and g.interval() == 294,
		"old save earns perks before hopper and timer restore")
	check(not g.is_decor_owned("machine_pink") and g.is_decor_active("machine_red"), "reject premature unlock")
	g.crumbs = 10000
	for i in range(4, 9):
		g.print_figure(series[0].figures[i].id)
	check(g.collector_xp() == 180 and g.collector_level() == 5 and g.is_decor_owned("machine_pink")
		and not g.is_decor_active("machine_pink"), "exact threshold grants optional decor")
	for shelf in series:
		for f in shelf.figures:
			g.owned[f.id] = true
			g.copies[f.id] = 1 if f.rarity == "secret" else 9
			g.forms[f.id] = 1 if f.rarity == "secret" else 3
			g.golden[f.id] = true
	check(g.collector_xp() == 3560 and g.collector_level() == 30 and g.level_reward(31) == "", "level cap")
	check(g.capacity() == 18 and is_equal_approx(g.interval(), 264) and is_equal_approx(g.golden_chance(), 0.0075),
		"stacked capacity, interval and absolute golden chance")
	check(is_equal_approx(g.income_per_minute(), 4 * (24 * 4 + 15) * 2 * 3 * 1.3), "all income bonuses")
	g.tokens = 1000000
	for item in decor:
		if item.has("level"):
			check(g.is_decor_owned(item.id) and not g.buy_decor(item.id) and g.toggle_decor(item.id)
				and g.is_decor_active(item.id), "equip exclusive " + item.id)
			if item.slot in ["garland", "crown"]:
				check(g.toggle_decor(item.id) and not g.is_decor_active(item.id), "remove variant " + item.id)
				g.toggle_decor(item.id)
	g.level_seen = 30
	g.hopper = 18
	g.timer = g.interval()
	var state := g.to_dict()
	check(not state.has("xp") and not state.has("level") and state.decor_owned.size() == 2, "derived fields omitted")
	var restored := Economy.new(balance, series, 456, decor)
	restored.from_dict(JSON.parse_string(JSON.stringify(state)))
	check(restored.to_dict() == state and restored.level_seen == 30, "collector save round trip")

func test_draws() -> void:
	var g := game()
	check(g.open_capsule().is_empty(), "empty hopper")
	for f in series[0].figures:
		g.owned[f.id] = true
	var samples: int = 50000
	for level in [0, 5]:
		g.upgrades.luck = level
		var expected: Array = [0.70, 0.24, 0.05, 0.01] if level == 0 else [0.555, 0.36, 0.075, 0.01]
		var counts: Dictionary = {}
		var rewards: int = 0
		var start: int = g.crumbs
		var duplicates_ok: bool = true
		for i in samples:
			g.hopper = 1
			var result := g.open_capsule()
			counts[result.rarity] = counts.get(result.rarity, 0) + 1
			var reward: int = int(balance.rarities[result.rarity].crumbs)
			duplicates_ok = duplicates_ok and not result.is_new and result.crumbs == reward
			rewards += reward
		check(duplicates_ok and g.crumbs == start + rewards, "duplicate rewards level %d" % level)
		var k: int = 0
		for rarity in ["common", "uncommon", "rare", "secret"]:
			check(is_equal_approx(g.odds()[rarity], expected[k]), "odds %s level %d" % [rarity, level])
			check(absf(float(counts.get(rarity, 0)) / samples - expected[k]) < 0.007,
				"sampled %s level %d" % [rarity, level])
			k += 1
	g.dry_streak = 0
	for i in 30:
		g.hopper = 1
		g.open_capsule()
	check(g.dry_streak == 30, "30 consecutive duplicates")
	g.owned.erase("s1_r2")
	g.owned.erase("s1_s1")
	g.hopper = 1
	var pity := g.open_capsule()
	check(pity.id == "s1_r2" and pity.is_new and pity.crumbs == 0 and g.dry_streak == 0, "pity on draw 31")

func test_print_and_series() -> void:
	var g := game()
	g.set_day("1")
	g.set_day("7")
	check(not g.next_series() and not g.print_figure("s1_c1"), "locked progression and insufficient crumbs")
	g.crumbs = 10000
	check(not g.can_print("s2_c1") and not g.can_print("s1_s1") and not g.can_print("bad"), "print gates")
	check(g.print_cost("s1_c1") == 10 and g.print_cost("s1_u1") == 30 and g.print_cost("s1_r1") == 100
		and g.print_cost("s1_s1") == 200 and g.print_cost("s2_r1") == 200 and g.print_cost("s3_r1") == 300
		and g.print_cost("s4_r1") == 400, "print prices")
	check(g.print_figure("s1_c1") and g.print_figure("s1_c1") and g.crumbs == 9980, "charge per copy")
	for i in series.size():
		for f in series[i].figures:
			if f.rarity != "secret":
				g.print_figure(f.id)
		check(g.is_series_complete(i), "non-secret completion %d" % i)
		check(g.income_per_minute() == 24.0 * (i + 1) * (1.0 + 0.5 * (i + 1)), "stacked income %d" % i)
		check(g.next_series() == (i + 1 < series.size()), "switch %d" % i)
	check(g.print_figure("s1_s1") and g.income_per_minute() == 333.0, "old shelf secret")
	g.hopper = 1
	check(g.open_capsule().id.begins_with("s4_"), "current series only")

func test_time() -> void:
	var g := game()
	check(g.advance_offline(650) == 2 and g.timer == 250, "offline remainder")
	check(g.advance_offline(100000) == 10 and g.timer == 300, "offline cap")
	check(g.advance(400).capsules_added == 0 and g.timer == 300 and not g.click_crank(), "full hopper freeze")
	g.open_capsule()
	check(g.advance(299).capsules_added == 0 and g.click_crank() and g.hopper == 12 and g.timer == 300, "instant crank arrival")
	g.open_capsule()
	check(not g.click_crank(), "cooldown begins")
	g.advance(1.99)
	check(not g.click_crank(), "cooldown still active")
	g.advance(0.01)
	check(g.click_crank() and is_equal_approx(g.timer, 296), "cooldown expires")
	g = game()
	g.tokens = 40
	g.buy_upgrade("opener")
	g.advance_offline(300)
	check(g.hopper == 1 and g.tokens == 0 and g.owned.is_empty(), "offline skips opener and income")
	var first := g.advance(915)
	check(first.opened.size() == 1 and is_equal_approx(g.tokens, g.income_per_minute() * 0.25), "income starts at opening")
	var factors: Array = balance.upgrades.opener.arrival_factors
	var slowest: float = factors[0]
	factors[0] = 1.0 # arrival and opening fall on the same instant
	var a := game()
	var b := game()
	for model in [a, b]:
		model.tokens = 10000
		model.buy_upgrade("opener")
		check(model.advance(300).opened.size() == 1, "arrival precedes simultaneous opening")
		model.buy_upgrade("motor")
		model.buy_upgrade("opener")
		model.advance_offline(5000)
	var bulk := a.advance(18000)
	var count: int = 0
	var opened: Array = []
	for i in 18000:
		var step := b.advance(1)
		count += step.capsules_added
		opened.append_array(step.opened)
	check(count == bulk.capsules_added and a.hopper == b.hopper and is_equal_approx(a.timer, b.timer), "bulk capsule count")
	check(opened == bulk.opened and is_equal_approx(a.tokens, b.tokens), "bulk opener and changing income")
	factors[0] = slowest
	# The opener never keeps up with the machine, so a longer run fills the hopper.
	for level in factors.size():
		var open_game := game()
		open_game.upgrades.opener = level + 1
		open_game.upgrades.motor = int(balance.upgrades.motor.max)
		check(open_game.opener_interval() > open_game.interval(), "opener slower than machine, level %d" % (level + 1))
		var run := open_game.advance(open_game.interval() * 100.0)
		check(open_game.hopper >= open_game.capacity() - 1 and not run.opened.is_empty(), "hopper fills with opener %d" % (level + 1))

func test_coin_sinks() -> void:
	var g := game()
	g.set_day("day1")
	g.hopper = 2
	g.timer = 73.5
	var price := roundi(balance.shop_capsule.cost)
	check(g.capsule_cost() == price, "initial shop price")
	g.tokens = price - 1
	var before := g.to_dict()
	check(g.buy_capsule().is_empty() and g.to_dict() == before, "failed purchase changes nothing")
	g.tokens = price
	var manual := game()
	manual.hopper = 1
	check(g.buy_capsule() == manual.open_capsule(), "same draw as manual opening")
	check(g.tokens == 0 and g.hopper == 2 and g.timer == 73.5, "shop preserves pending arrivals")
	g.set_day("day1")
	check(g.capsules_today == 1 and g.capsule_cost() == roundi(price * balance.shop_capsule.growth), "same day price")
	g.hopper = 0
	g.tokens = g.capsule_cost()
	check(not g.buy_capsule().is_empty() and g.hopper == 0, "buy with empty tray")
	g.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(g.shop_day == "day1" and g.capsules_today == 2 and g.capsule_cost() == roundi(price * pow(balance.shop_capsule.growth, 2)), "shop save")
	g.set_day("day2")
	check(g.capsules_today == 0 and g.capsule_cost() == price, "daily reset")
	var income := g.income_per_minute()
	for level in 7:
		g.tokens = g.upgrade_cost("sign")
		check(g.buy_upgrade("sign") and g.tokens == 0, "buy sign")
	check(income > 0 and is_equal_approx(g.income_per_minute(), income * (1 + 7 * balance.upgrades.sign.income)), "sign income")
	g.from_dict({"capsules_today": 999, "upgrades": {"sign": 999}})
	check(g.capsules_today == 40 and g.upgrades.sign == 200, "save upper bounds")
	check(g.capsule_cost() == mini(1000000000000000, roundi(price * pow(balance.shop_capsule.growth, 40))), "price at 40")
	g.capsules_today = 100
	check(g.capsule_cost() == 1000000000000000, "price capped before conversion")
	var original: float = balance.shop_capsule.cost
	balance.shop_capsule.cost = 0
	check(g.buy_capsule().is_empty(), "reject free capsule")
	balance.shop_capsule.cost = original
	g.tokens = g.upgrade_cost("sign")
	check(g.tokens > 0 and g.buy_upgrade("sign") and g.upgrades.sign == 201, "sign has no level cap")
	g.from_dict({"capsules_today": -1, "upgrades": {"sign": -1}})
	check(g.capsules_today == 0 and g.upgrades.sign == 0, "save lower bounds")
	g.from_dict(before)
	g.from_dict({})
	check(g.shop_day == "" and g.capsules_today == 0 and g.upgrades.sign == 0, "legacy save")

func test_save_validation() -> void:
	var state := game().to_dict()
	state.seed = "87654"
	state.rng_state = "987654321"
	state.owned = {"s1_c1": true}
	state.guest = {"kind": "figure", "id": "s1_c1"}
	for field in state:
		for value in [null, "x", [], {}, -1, 1e300, INF, NAN]:
			var damaged := state.duplicate(true)
			damaged[field] = value
			var g := Economy.new(balance, series, 12345, decor)
			g.from_dict(damaged)
			var loaded := g.to_dict()
			var finished: bool = loaded.seed == state.seed if field == "rng_state" else loaded.rng_state == state.rng_state
			check(finished and is_finite(g.tokens) and g.tokens >= 0 and g.crumbs >= 0
				and g.capsules_today >= 0 and g.capsules_today <= 40 and g.hopper >= 0 and g.hopper <= g.capacity()
				and g.timer >= 0 and g.timer <= g.interval() and is_finite(g.guest_left)
				and (g.guest.is_empty() or g.guest == state.guest)
				and (loaded.walkers == null or loaded.walkers is Array), "damaged %s: %s" % [field, value])
	var restored := Economy.new(balance, series, 12345, decor)
	restored.from_dict({"owned": {"s1_c1": true, "s1_c2": []}, "forms": {"s1_c1": {}},
		"copies": {"s1_c1": null}, "upgrades": {"motor": []}, "guest": {"kind": "series", "series": []},
		"decor_active": {"machine": []}, "walkers": ["s1_c1", null], "rng_state": "789"})
	check(restored.to_dict().rng_state == "789" and restored.guest.is_empty() and restored.owned.size() == 1
		and restored.to_dict().walkers == null and restored.copies_of("s1_c1") == 1, "malformed nested fields")
	restored.from_dict({"tokens": 123, "owned": {"s1_c1": true}})
	check(restored.tokens == 123 and restored.form_of("s1_c1") == 1 and restored.capsules_today == 0
		and restored.guest.is_empty() and restored.first_day.is_empty(), "old save without new fields")

func test_upgrades() -> void:
	var g := game()
	check(is_inf(g.opener_interval()) and not g.buy_upgrade("motor"), "initial upgrades")
	g.tokens = 100000
	for key in g.upgrades:
		var config: Dictionary = balance.upgrades[key]
		if not config.has("max"):
			continue
		for level in int(config.max):
			var cost: int = roundi(config.cost * pow(config.growth, level))
			var before: float = g.tokens
			check(g.upgrade_cost(key) == cost and g.buy_upgrade(key) and g.tokens == before - cost, "%s level %d" % [key, level + 1])
		check(g.upgrade_cost(key) == -1 and not g.buy_upgrade(key), "max " + key)
	check(g.capacity() == 96 and is_equal_approx(g.interval(), 300 * pow(0.9, 8)), "capacity and motor")
	check(is_equal_approx(g.opener_interval(), g.interval() * balance.upgrades.opener.arrival_factors[4]), "opener speed")

func test_files() -> void:
	var path: String = OS.get_temp_dir().path_join("capsule-test-%d.json" % OS.get_process_id())
	var g := game()
	g.from_dict({"tokens": 500.0})
	check(g.timer == 300 and g.capacity() == 12, "missing keys")
	g.buy_upgrade("opener")
	g.advance_offline(1000)
	g.advance(15)
	g.click_crank()
	check(Store.load_game(path).is_empty(), "missing save")
	check(Store.save_game(path, {}, 1) and Store.save_game(path, g.to_dict(), 123.5), "replace save")
	var saved := Store.load_game(path)
	var copy := game()
	copy.from_dict(saved.get("state", {}))
	check(saved.get("saved_at") == 123.5 and copy.to_dict() == g.to_dict(), "JSON round trip")
	check(not copy.click_crank() and copy.advance(6000) == g.advance(6000), "restored cooldown, opener and RNG")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "temporary file access")
		return
	file.store_string("{broken")
	file.close()
	check(Store.load_game(path).is_empty(), "corrupt save")
	DirAccess.remove_absolute(path)
	var log := Log.new(path)
	check(log.active(100.0) and not log.active(699.99) and log.active(700.0), "active every ten minutes")
	var clicks := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	check(clicks.size() == 2 and JSON.parse_string(clicks[1]).t == 700.0, "only accepted clicks logged")
	var midnight: int = 86400 - Time.get_time_zone_from_system().bias * 60
	check(log.active(midnight - 120) and log.active(midnight + 180), "local midnight resets active interval")
	DirAccess.remove_absolute(path)
	log.event("session_start")
	log.event("offline_return", {"capsules": 2})
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	check(lines.size() == 2 and JSON.parse_string(lines[0]).event == "session_start"
		and JSON.parse_string(lines[1]).capsules == 2 and JSON.parse_string(lines[1]).t > 0, "JSONL append")
	log.event("figure_merged", {}, 1797504432.201)
	log.event("figure_merged", {}, 1797504432.202)
	lines = FileAccess.get_file_as_string(path).strip_edges().split("\n")
	check(JSON.parse_string(lines[2]).t < JSON.parse_string(lines[3]).t, "distinct rapid event timestamps")
	DirAccess.remove_absolute(path)

func test_merges() -> void:
	var g := game()
	var id: String = "s1_c1"
	g.crumbs = 10000
	check(g.form_of(id) == 0 and g.copies_of(id) == 0 and g.merge_target(id) == 3, "missing figure")
	check(g.series_stars(0) == [0, 24] and not g.is_series_maxed(0), "empty shelf")
	for count in range(1, 10):
		check(g.print_figure(id) and g.copies_of(id) == count, "print copy %d" % count)
		if count == 3 or count == 9:
			check(g.mergeable(0) == [id] and g.merge(id) and g.copies_of(id) == count, "merge keeps copies")
		else:
			check(not g.merge(id), "below threshold %d" % count)
		var form: int = 1 if count < 3 else (2 if count < 9 else 3)
		check(g.form_of(id) == form and g.income_per_minute() == balance.form_income[form - 1], "form income")
		check(g.merge_target(id) == [3, 9, -1][form - 1], "next threshold")
	check(not g.print_figure(id) and not g.merge(id) and g.series_stars(0) == [2, 24], "max figure")
	for f in series[0].figures:
		if f.rarity == "secret" or f.id == id:
			continue
		for n in 9:
			g.print_figure(f.id)
		check(not g.can_print(f.id) and g.form_of(f.id) == 1, "no automatic merge")
		check(g.merge(f.id) and g.form_of(f.id) == 2 and g.merge(f.id), "one step per merge")
	check(g.is_series_maxed(0) and g.series_stars(0) == [24, 24], "max without secret")
	check(g.print_figure("s1_s1") and not g.can_print("s1_s1"), "secret prints once")
	g.copies["s1_s1"] = 10
	check(g.merge_target("s1_s1") == -1 and not g.merge("s1_s1") and g.form_of("s1_s1") == 1, "secret stays base")
	check(g.income_per_minute() == (24 * 4 + 15) * 1.5, "forms stack with series bonus")

func test_series_schedule() -> void:
	var g := game()
	check(g.play_day() == 1, "empty dates")
	g.set_day("2026-12-31")
	for i in series.size():
		for f in series[i].figures:
			if f.rarity != "secret":
				g.owned[f.id] = true
		if i == 3:
			break
		var opening: int = [2, 4, 7][i]
		check(g.is_series_complete(i) and g.series_wait() == opening - g.play_day(), "wait for series %d" % (i + 2))
		if i > 0:
			g.set_day("2027-01-0%d" % (opening - 2))
		check(g.series_wait() == 1 and not g.next_series(), "locked until day %d" % opening)
		g.set_day("2027-01-0%d" % (opening - 1))
		check(g.play_day() == opening and g.series_wait() == 0 and g.next_series(), "opens day %d" % opening)
	check(g.series_wait() == 0 and not g.next_series(), "last series has no wait")
	var restored := game()
	restored.from_dict(g.to_dict())
	check(restored.first_day == "2026-12-31" and restored.play_day() == 7, "saved calendar")
	restored.capsules_today = 3
	var cost := restored.capsule_cost()
	restored.set_day("2026-12-30")
	check(restored.play_day() == 1 and restored.series_index == 3 and restored.set_machine_series(3), "clock rollback keeps shelves")
	check(restored.shop_day == "2027-01-06" and restored.capsule_cost() == cost, "rollback keeps price")
	restored.set_day("2027-01-06")
	check(restored.capsule_cost() == cost, "return to same day keeps price")
	restored.set_day("2027-01-07")
	check(restored.capsules_today == 0, "later day resets price")
	restored.from_dict({"shop_day": "42", "capsules_today": 2})
	check(restored.first_day.is_empty() and restored.play_day() == 1, "legacy calendar")
	restored.set_day("42")
	check(restored.capsules_today == 2, "legacy calendar keeps same-day purchases")
	restored.set_day("45")
	check(restored.first_day == "42" and restored.play_day() == 4, "legacy same-day start and numeric dates")
	g = game()
	g.set_day("day1")
	g.set_day("2027-02-29")
	check(g.play_day() == 1, "invalid dates are harmless")

func test_series_edges() -> void:
	var config: Dictionary = balance.duplicate(true)
	config.series_interval_multipliers[1] = 2
	config.series_rare_factors[1] = 0.5
	config.series_pity_multipliers[1] = 0
	var g := Economy.new(config, series, 12345)
	g.crumbs = 10000
	for f in series[0].figures:
		g.print_figure(f.id)
	g.hopper = 1
	var before: int = g.crumbs
	var dupe: Dictionary = g.open_capsule()
	check(not dupe.is_new and g.copies_of(dupe.id) == 2 and dupe.crumbs == balance.rarities[dupe.rarity].crumbs
		and g.crumbs == before + dupe.crumbs, "finished series pays crumbs and copies")
	g.upgrades.hopper = 7
	g.hopper = 90
	g.timer = g.interval() * 0.75
	g.set_day("1")
	g.set_day("2")
	check(g.next_series() and g.hopper == 90 and g.machine_series == 1, "unlock keeps hopper")
	check(g.timer == 450 and is_equal_approx(g.odds().rare, 0.025), "new interval and odds")
	var restored := Economy.new(config, series)
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(restored.timer == 450 and restored.machine_series == 1, "long timer survives reload")
	for f in series[1].figures:
		if f.rarity != "secret" and f.id != "s2_r2":
			g.print_figure(f.id)
	check(g.open_capsule().id == "s2_r2", "machine pity threshold")
	check(g.set_machine_series(0) and g.series_index == 1 and g.timer == 225 and is_equal_approx(g.odds().rare, 0.05), "switch back")
	check(not g.set_machine_series(-1) and not g.set_machine_series(2) and g.machine_series == 0, "reject locked machine")
	check(g.open_capsule().id.begins_with("s1_"), "draw from selected series")
	check(g.print_figure("s2_r2"), "print unlocked off-machine copy")
	while g.copies_of("s1_c1") < 3:
		g.print_figure("s1_c1")
	g.merge("s1_c1")
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(restored.machine_series == 0 and restored.series_index == 1 and restored.forms == g.forms
		and restored.copies == g.copies and restored.form_of("s1_c1") == 2, "merge and machine round trip")
	restored.from_dict({"series_index": 1, "owned": {"s1_c1": true}})
	check(restored.machine_series == 1 and restored.copies == {"s1_c1": 1} and restored.forms == {"s1_c1": 1}, "legacy save")

func test_starter() -> void:
	var g := game()
	check(g.grant_starter() == 10 and g.hopper == 10, "starter pack fills the hopper")
	check(g.grant_starter() == 0 and g.hopper == 10, "starter pack only once")
	var restored := game()
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(restored.grant_starter() == 0, "starter pack stays spent after reload")
	var busy := game()
	busy.hopper = 7
	check(busy.grant_starter() == 5 and busy.hopper == 12, "starter pack respects capacity")

func test_gold() -> void:
	var config: Dictionary = balance.duplicate(true)
	for rarity in config.rarities:
		config.rarities[rarity].chance = 1.0 if rarity == "secret" else 0.0
	var g := Economy.new(config, series, 123)
	g.hopper = 3
	var first := g.open_capsule()
	check(first.is_new and not first.golden and g.golden_count(0) == [0, 13], "ordinary secret")
	config.golden_chance = 1.0
	g.tokens = 40
	g.buy_upgrade("opener")
	var opened: Array = g.advance(1800).opened
	check(opened.size() == 2 and opened[0].golden and not opened[1].golden
		and not opened[0].is_new and g.crumbs == 80, "secret turns gold only once and still pays crumbs")
	check(g.golden_count(0) == [1, 13] and is_equal_approx(g.tokens, 675), "gold income starts on duplicate")
	g = Economy.new(config, series, 123)
	g.hopper = 1
	check(g.open_capsule().golden and g.is_golden("s1_s1"), "gold on first draw")
	g = game()
	var id: String = "s1_c1"
	g.crumbs = 10000
	check(not g.gild(id) and not g.gild("bad") and g.gild_cost("bad") == -1, "reject invalid gild")
	for n in 8:
		g.print_figure(id)
	check(not g.gild(id) and g.gild_cost(id) == 100 and g.gild_cost("s2_r1") == 2000, "gild threshold and price")
	g.print_figure(id)
	g.crumbs = 99
	check(not g.gild(id) and g.crumbs == 99, "insufficient crumbs")
	g.crumbs = 100
	check(g.can_gild(id) and g.gild(id) and g.crumbs == 0 and g.copies_of(id) == 9, "gild before merging")
	g.crumbs = 2000
	check(not g.gild(id) and g.merge(id) and g.merge(id) and g.income_per_minute() == 8, "gold stacks with forms")
	g.owned.s1_s1 = true
	check(g.gild("s1_s1") and g.crumbs == 0 and g.income_per_minute() == 38, "single secret gild")
	g.tokens = 10000
	g.owned.s2_c1 = true
	g.series_index = 1
	check(not g.can_buy_golden() and g.buy_golden_capsule().is_empty() and g.tokens == 10000, "no machine candidate")
	g.set_machine_series(1)
	g.tokens = 2999
	check(not g.can_buy_golden() and g.buy_golden_capsule().is_empty() and g.tokens == 2999, "insufficient tokens")
	g.tokens = 3000
	check(g.can_buy_golden() and g.buy_golden_capsule() == {"id":"s2_c1", "rarity":"common"}
		and g.tokens == 0 and g.golden_bought == 1 and g.golden_capsule_cost() == 3450, "gold purchase and growth")
	check(g.golden_count(1) == [1, 13] and g.golden_count(0) == [2, 13], "gold counts by series")

func test_shop() -> void:
	var g := Economy.new(balance, series, 123, decor)
	check(g.decor_owned.size() == 2 and g.is_decor_active("machine_red") and g.is_decor_active("theme_violet"), "free defaults")
	check(not g.buy_decor("bad") and not g.toggle_decor("crown") and not g.buy_decor("machine_mint"), "shop gates")
	g.from_dict({"owned":{"s1_s1":true}, "tokens":100000})
	check(g.buy_decor("machine_mint") and g.is_decor_active("machine_mint") and not g.is_decor_active("machine_red")
		and not g.buy_decor("machine_mint") and g.tokens == 98000, "purchase equips once")
	check(g.toggle_decor("machine_red") and g.toggle_decor("machine_red") and g.is_decor_active("machine_red"), "machine stays equipped")
	for id in ["garland", "crown"]:
		check(g.buy_decor(id) and g.is_decor_active(id) and g.toggle_decor(id) and not g.is_decor_active(id), "remove " + id)
	check(g.toggle_decor("crown") and g.buy_decor("theme_forest") and g.income_per_minute() == 15, "cosmetic only")
	check(g.buy_golden_capsule().id == "s1_s1" and g.tokens == 0, "shop and secret capsule prices")
	var restored := Economy.new(balance, series, 456, decor)
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(restored.to_dict() == g.to_dict(), "gold and decor JSON round trip")
	var state := g.to_dict()
	state.owned.bad = true
	state.golden.bad = true
	state.decor_owned.bad = true
	state.decor_active.theme = "bad"
	state.decor_active.machine = "machine_gold"
	restored.from_dict(state)
	check(not restored.owned.has("bad") and not restored.is_golden("bad") and not restored.is_decor_owned("bad")
		and restored.is_decor_active("theme_violet") and restored.is_decor_active("machine_red"), "ignore unknown and unowned items")
	restored.from_dict({"owned":{"s1_s1":true}})
	check(restored.golden.is_empty() and restored.golden_bought == 0 and restored.decor_owned.size() == 2
		and restored.decor_active == {"machine":"machine_red", "theme":"theme_violet"}, "legacy shop defaults")

func test_team() -> void:
	var g := game()
	check(g.team.power("s1_r1", 2, true) == 5.625 and g.team.power("s1_s1", 1, false) == 3.5, "figure power")
	g.from_dict({"owned": {"s1_c1": true, "s1_c3": true, "s1_u1": true}, "walkers": [], "timer": 150})
	var legacy := game()
	legacy.from_dict({"owned": g.owned.duplicate()})
	check(legacy.found_recipes.is_empty() and legacy.check_recipes().size() == 1, "recognize old team on first check")
	var base := g.income_per_minute()
	var chance := g.golden_chance()
	g.toggle_walker("s1_c3")
	check(is_equal_approx(g.timer, 148.2) and is_equal_approx(g.timer / g.interval(), 0.5), "manual speed timer")
	g.toggle_walker("s1_u1")
	check(g.team.combos.is_empty(), "no combo for two")
	g.toggle_walker("s1_c1")
	check(g.team.combos == ["Мастера на все руки", "Земляки"], "stacked combos")
	check(is_equal_approx(g.income_per_minute(), base * 1.15 * 1.03), "coins then recipe income")
	check(is_equal_approx(g.golden_chance(), chance + 0.0003 * 1.5 * 1.25), "gold skill")
	check(is_equal_approx(g.interval(), 300 * 0.985), "speed skill")
	check(g.check_recipes()[0].id == "salad" and g.crumbs == 30, "unordered recipe")
	g.toggle_walker("s1_c3")
	g.toggle_walker("s1_c3")
	check(g.check_recipes().is_empty() and g.crumbs == 30, "recipe paid once")
	var restored := game()
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(restored.found_recipes == g.found_recipes and restored.check_recipes().is_empty(), "recipe survives load")
	g.from_dict({"owned": {"s1_c2": true, "s1_c3": true, "s1_r2": true}, "copies": {"s1_r2": 9}, "crumbs": 100000})
	check(g.team.combos == ["Бригада", "Земляки"] and is_equal_approx(g.team.bonus.speed, 4.5 * 0.012 * 1.5), "brigade")
	g.timer = g.interval() * 0.3
	check(g.merge("s1_r2") and is_equal_approx(g.timer / g.interval(), 0.3), "merge timer")
	check(g.gild("s1_r2") and is_equal_approx(g.timer / g.interval(), 0.3), "gild timer")
	g.from_dict({"crumbs": 1000, "timer": 75})
	check(g.print_figure("s1_c2") and is_equal_approx(g.timer, 75 * 0.988), "printed auto team timer")
	var fixed := balance.duplicate(true)
	fixed.team.speed_cap = 0.01
	var capped := Economy.new(fixed, series, 42)
	capped.from_dict({"owned": {"s1_c2": true}})
	check(is_equal_approx(capped.interval(), 297), "speed cap")
	fixed.golden_chance = 0
	fixed.rarities.common.chance = 1
	var one := Economy.new(fixed, [{"figures": [series[0].figures[3]]}], 42)
	one.hopper = 11
	one.open_capsule()
	for i in 9:
		check(one.open_capsule().crumbs == 1, "fraction waits")
	one.from_dict(JSON.parse_string(JSON.stringify(one.to_dict())))
	check(one.open_capsule().crumbs == 2 and one.crumbs == 11, "fraction saved and paid")

func test_guests() -> void:
	var g := game()
	var state := {"owned": {"s1_c1": true, "s1_c2": true, "s1_c3": true, "s1_s1": true, "s1_r1": true},
		"forms": {"s1_c1": 2, "s1_c2": 3}, "walkers": []}
	g.from_dict(state)
	check(g.guest.is_empty() and g.found_recipes.is_empty() and g.guests_served == 0, "legacy save")
	var seen := {}
	var rng_state: String = g.to_dict().rng_state
	for i in 200:
		g.guests_served = i
		g.guest = {}
		g.advance(0)
		if seen.has(g.guest.kind):
			continue
		seen[g.guest.kind] = true
		var match_ids := g.team.matching(g.guest, g.owned.keys(), g.forms)
		check(not match_ids.is_empty() and not g.can_serve(), "possible request, needs a change")
		g.load_walkers(match_ids)
		check(g.can_serve(), "matching team")
		g.toggle_walker(match_ids[0])
		check(g.serve_guest().is_empty(), "missing member")
		g.load_walkers([])
	check(seen.size() == 6 and g.to_dict().rng_state == rng_state, "six requests, independent RNG")
	g.from_dict(state)
	g.advance_offline(1)
	var restored := game()
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	check(not g.guest.is_empty() and restored.guest == g.guest, "first guest saved")
	g.load_walkers(g.team.matching(g.guest, g.owned.keys(), g.forms))
	var income := g.income_per_minute()
	var before := g.copies.duplicate()
	var reward := g.serve_guest()
	check(g.tokens == maxf(100, income * 10) and reward.crumbs == 10 and g.crumbs == 10, "guest reward")
	check(g.serve_guest().is_empty() and g.copies == before, "one guest, keeps copies")
	g.advance(600)
	restored.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	restored.advance_offline(599)
	check(restored.guest.is_empty() and restored.guest_left == 1, "saved wait")
	restored.advance_offline(1)
	check(not restored.guest.is_empty() and not restored.can_serve(), "offline arrival prefers change")
	g.guests_served = 24
	g.advance(600)
	g.load_walkers(g.team.matching(g.guest, g.owned.keys(), g.forms))
	reward = g.serve_guest()
	check(g.is_golden(reward.golden) and reward.crumbs == 50 and g.to_dict().rng_state == rng_state, "25th guest gold")
	g.guests_served = 25
	check(g.guest_reward().crumbs == 50, "guest crumbs cap")
	g.from_dict({"owned": {"s1_c1": true, "s1_c2": true}})
	g.advance_offline(5000)
	check(g.guest.is_empty(), "wait for third figure")
	g.crumbs = 500
	g.print_figure("s1_c3")
	check(g.can_serve() and g.serve_guest().tokens == 100, "immediate first guest and minimum reward")
