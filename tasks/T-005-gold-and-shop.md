# T-005: golden figures and a token shop (rules only)

Existing Godot 4.7.2 project. Read `src/economy.gd`, `tools/simulate.gd`, `tests/run_tests.gd`, `data/balance.json`.

## Files you own
`src/economy.gd`, `data/balance.json`, `data/decor.json` (new), `tools/simulate.gd`, `tests/run_tests.gd`.
Do NOT touch `src/main.gd`, `data/series_*.json`, `art/` (edited in parallel). Same code rules as before.

## Golden figures
A second collection: any figure (secrets too) can be golden. `golden: Dictionary` (id -> true).
- Each capsule: after the figure is drawn, chance `golden_chance` (0.02) that it is golden. A golden roll on an already golden figure changes nothing. `open_capsule` result gets `"golden": bool` = the figure BECAME golden now.
- A golden figure's income is multiplied by `golden_income` (2), on top of form income.
- `is_golden(id)`, `golden_count(series_i) -> [got, total]` (total = all 13).
- Golden capsule bought with tokens: `golden_capsule_cost() -> int` = round(golden_capsule_cost * golden_capsule_growth ^ bought), `golden_bought: int`. `buy_golden_capsule() -> Dictionary`: gilds a random owned, not yet golden figure of `machine_series`; returns `{"id","rarity"}`, or `{}` (and takes nothing) if no candidate or not enough tokens. `can_buy_golden() -> bool`.
- Gilding for crumbs: `gild_cost(id) -> int` = print_cost(id) * `golden_gild_factor`; `can_gild(id)`: owned, not golden, secret or copies >= merge_costs[1], enough crumbs; `gild(id) -> bool`.
- balance.json: `golden_chance` 0.02, `golden_income` 2, `golden_capsule_cost` 3000, `golden_capsule_growth` 1.15, `golden_gild_factor` 10.

## Shop decorations (cosmetic only, no income effect)
`data/decor.json`: array of `{"id","slot","name","price"}`:
- slot `machine`: `machine_red` «Красный» 0, `machine_mint` «Мятный» 2000, `machine_night` «Ночной» 20000, `machine_gold` «Золотой» 500000
- slot `theme`: `theme_violet` «Фиолет» 0, `theme_forest` «Лес» 5000, `theme_ocean` «Океан» 40000, `theme_sunset` «Закат» 150000
- slot `garland`: `garland` «Гирлянда» 10000
- slot `crown`: `crown` «Корона» 80000
The economy receives this array as an optional 4th `_init` argument (`decor: Array = []`).
- `decor_owned: Dictionary`, `decor_active: Dictionary` (slot -> id). Items with price 0 count as owned and are active by default in their slot.
- `is_decor_owned(id)`, `is_decor_active(id)`, `buy_decor(id) -> bool` (spends tokens, equips it), `toggle_decor(id) -> bool`: equips an owned item; for slots `garland` and `crown` pressing the active one takes it off.

## Saves
Persist golden, golden_bought, decor_owned, decor_active. Old saves lack them: defaults. Unknown ids in a save are ignored.

## Simulator
The player also: gilds with crumbs when nothing else to print, buys golden capsules and decorations when affordable (after upgrades; decorations cheapest first, then golden capsules). After all four series are maxed, the player sets the machine to the series with the most non-golden figures. Keep the existing columns and add per profile: median day all decorations are owned, and median day all 52 figures are golden (MAX_DAYS raise to 120), with completed share. Keep runtime reasonable (runs default 300).

## Tests
Add checks for all of the above, including old-save defaults and save round trip. Keep existing checks passing (set golden_chance to 0 in the fixed test balance where randomness would disturb them).

## Done
Godot: `godot`. Run tests and simulator. Do not tune numbers. Final answer: changes, test result, simulator table.
