# T-003: merge ("3 identical evolve") and choosing the machine series

Existing Godot 4.7.2 project. Read `src/economy.gd`, `tools/simulate.gd`, `tests/run_tests.gd`, `data/balance.json` first.

## Files you own
`src/economy.gd`, `data/balance.json`, `tools/simulate.gd`, `tests/run_tests.gd`.
Do NOT touch `src/main.gd`, `data/series_*.json`, `art/`, `project.godot` (others edit them in parallel). Same code rules as before: preload, typed GDScript, no `:=` on Variant values, balance numbers only in balance.json.

## Rules
- There are now FOUR series (`data/series_4.json` may not exist yet: the simulator/tests must still build it in code, series count = length of `print_multipliers`). `balance.json`: per-series arrays get length 4: `series_interval_multipliers` [1,1,1,1], `series_pity_multipliers` [1,1,1,1], `series_rare_factors` [1,1,1,1], `print_multipliers` [1,2,3,4]. New keys: `"merge_costs": [3, 9]` (total copies needed to reach form 2 and form 3), `"form_income": [1, 2, 4]`.
- Every unit of a figure ever obtained is counted: `copies[id]`. Nothing is consumed by merging.
- Non-secret figures have forms 1..3; secrets only form 1. A new figure has form 1. Merging is an explicit player action.
- A duplicate from a capsule: copies += 1 AND it pays the rarity's crumbs, always. REMOVE the old rule "a finished series pays no crumbs" and the rule that `next_series` cuts the hopper to 12.
- The machine dispenses from `machine_series`, which the player may set to any unlocked series (0..series_index). `series_index` stays "highest unlocked". `next_series()` unlocks the next one and also points the machine at it. `interval()` and pity and odds follow `machine_series`.
- Income of an owned figure = rarity income * form_income[form-1]; series bonus as before.

## API additions / changes in economy.gd
- public vars `copies: Dictionary`, `forms: Dictionary` (id -> int), `machine_series: int`
- `form_of(id) -> int` (0 if not owned), `copies_of(id) -> int`
- `merge_target(id) -> int` — total copies required for the next form, -1 if secret or already at form 3 (for an unowned non-secret: merge_costs[0])
- `can_merge(id) -> bool`, `merge(id) -> bool` (one form step per call), `mergeable(series_i: int) -> Array` of ids that can merge now
- `set_machine_series(i: int) -> bool` (timer keeps its fraction if interval changes)
- `series_stars(i: int) -> Array` — `[gained, total]`, total = 2 * non-secret count, gained = sum of (form-1)
- `is_series_maxed(i: int) -> bool` — all non-secret figures at form 3
- printing: `can_print(id)` is true for an unlocked series if the figure is missing, OR it is a non-secret with copies < merge_costs[1] (print one more copy to help merging). Secret only while missing and only after the 12 others of its series are owned. `print_figure` adds one copy.
- `to_dict/from_dict` persist the new fields. Old saves lack them: owned figures get copies 1 and form 1, machine_series = series_index.

## Simulator
Same three profiles. Player at each visit: opens all, buys upgrades as now, merges everything mergeable, then prints (first missing figures of the machine series, then copies for the not-maxed figure of the machine series that is cheapest to print), unlocks the next series only when the current one is maxed (all form 3), machine stays on the frontier series. Report per series: median and p90 day when all 12 are collected, and when the series is maxed; share of runs completed. Also allow the flag `--no-print` to run without printing. Print the table and write `reports/balance.txt`.

## Tests
Update obsolete checks, add: copies and crumbs on duplicates, merge thresholds 3 and 9, secrets never merge, form income, machine series switching (draws come from it, cannot exceed series_index), print-a-copy rules, old-save migration, save round trip of copies/forms/machine_series.

## Done
Godot: `godot`. Run tests and the simulator. Do not tune balance beyond the numbers above. Final answer: what changed, test result, simulator table (with and without printing).
