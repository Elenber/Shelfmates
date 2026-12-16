# T-001: economy model, save, event log, simulator, tests

Godot 4.7.2 project, GDScript, no addons. Read `tasks/BRIEF.md` (Russian) sections 3, 5, 8, 11: they define the rules and numbers. This file fixes the API.

## Files you own (create only these)
`data/balance.json`, `src/economy.gd`, `src/save_store.gd`, `src/event_log.gd`, `tools/simulate.gd`, `tests/run_tests.gd`.
Do NOT touch `data/series_*.json`, `art/`, `project.godot`, `src/main*.gd`, `main.tscn` (others write them in parallel).

## Rules for code
- Use `preload("res://...")`, never rely on `class_name` registration (scripts run headless with `-s`).
- Typed GDScript. Avoid `:=` when the right side is a Variant (it is a parse error).
- `economy.gd` is pure: no nodes, no OS clock, no global RNG (own `RandomNumberGenerator`).
- All balance numbers live in `data/balance.json`, none hard-coded.

## Series data format (written by another task)
`data/series_1.json`, `series_2.json`, `series_3.json`:
`{"id":"s1","name":"...","figures":[{"id":"s1_c1","name":"...","rarity":"common","sprite":"res://art/s1_c1.svg"}]}`
Each series: `s<N>_c1..c6` common, `s<N>_u1..u4` uncommon, `s<N>_r1..r2` rare, `s<N>_s1` secret.
If the files do not exist yet, tests and simulator must build the same structure in code.

## `src/economy.gd` (extends RefCounted)
`_init(balance: Dictionary, series: Array, rng_seed: int = 0)` (seed 0 = randomize).
Public state vars: `tokens: float`, `crumbs: int`, `hopper: int`, `timer: float` (seconds until next capsule), `series_index: int`, `owned: Dictionary` (figure id -> true), `upgrades: Dictionary` (keys `motor`, `hopper`, `opener`, `luck` -> level), `dry_streak: int`.

- `advance(seconds: float) -> Dictionary` — game is running. Returns `{"capsules_added": int, "opened": Array}` (opened = results of the auto-opener). Handle large `seconds` correctly: process capsule arrivals and auto-openings in time order, accrue tokens piecewise (income changes when a figure appears).
- `advance_offline(seconds: float) -> int` — game closed: only capsules, up to capacity, keeps timer remainder. No tokens, no opener. Returns capsules added.
- Full hopper stops the timer (timer waits at a full interval).
- `click_crank() -> bool` — timer -= 2 s, cooldown 2 s (cooldown counts down inside advance); false if on cooldown or hopper full. If timer reaches 0 the capsule arrives at once.
- `open_capsule() -> Dictionary` — `{}` if hopper empty, else `{"id", "rarity", "is_new": bool, "crumbs": int}`. Figures come from the current series. Pity: after 30 openings with no new figure, the next gives a new non-secret one (only while any non-secret is missing).
- `print_cost(id) -> int`, `can_print(id) -> bool`, `print_figure(id) -> bool` — only missing figures of series with index <= current; secret only after the 12 others of that series are owned; cost x1/x2/x4 by series.
- `upgrade_cost(key) -> int` (-1 when maxed), `buy_upgrade(key) -> bool`
- `interval() -> float`, `capacity() -> int`, `opener_interval() -> float` (INF at level 0), `odds() -> Dictionary` (rarity -> probability), `income_per_minute() -> float` (includes +50% per completed series; a series is completed when its 12 non-secret figures are owned)
- `is_series_complete(index: int) -> bool`, `can_advance_series() -> bool`, `next_series() -> bool` (false on the last series)
- `to_dict() -> Dictionary`, `from_dict(d: Dictionary) -> void` — survives a JSON round trip (numbers come back as floats; cast them), tolerates missing keys.

## `src/save_store.gd` (static funcs)
`save_game(path: String, state: Dictionary, now_unix: float) -> bool` (write to temp file then rename over), `load_game(path: String) -> Dictionary` returning `{"state": Dictionary, "saved_at": float}` or `{}` if missing/corrupt.

## `src/event_log.gd` (extends RefCounted)
`_init(path: String = "user://events.jsonl")`, `event(name: String, data: Dictionary = {}) -> void` appends one JSON line with `t` (unix time), `event`, and the data.

## `tools/simulate.gd` (extends SceneTree)
`godot --headless --path . -s tools/simulate.gd -- --runs 1000`
Profiles: hours open per day / visits: (2,2), (6,4), (10,8). Each day the game runs for one contiguous block of H hours, the rest is offline (`advance_offline`). Visits are spread evenly over the block including its start. At each visit the player: opens every capsule, buys upgrades (opener first, then cheapest affordable, repeat), prints missing figures when affordable, moves to the next series when complete. No crank clicks. Max 60 days per run.
Print a table: profile, series, median day, 90th percentile day, share of runs completed (day is 1-based). Also write it to `reports/balance.txt`.
It must be fast: 1000 runs x 3 profiles in a couple of minutes at most (do not step second by second).

## `tests/run_tests.gd` (extends SceneTree)
`godot --headless --path . -s tests/run_tests.gd` — exit code 1 on failure, print each failed check. Cover: odds (sampled), luck upgrade, duplicates -> crumbs, pity, print rules and costs, capacity stops timer, offline accumulation and remainder, large `advance` equals many small ones (capsule count), crank cooldown, series switching and multiplier, upgrade costs/max, save round trip.

## Done
Godot console binary: `godot`. Run tests and the simulator if your sandbox allows it, otherwise say you could not. Do not tune balance numbers to hit targets: put the numbers from the brief. Final answer: files written, test result, simulator table, any rule you had to interpret.
