# T-007: collector level (cross-cutting progression)

Existing Godot 4.7.2 desktop game. Read `src/economy.gd`, `src/main.gd`, `data/balance.json`, `data/decor.json`, `tools/simulate.gd`, `tests/run_tests.gd`. You may edit all of them; do not touch `art/` or `data/series_*.json`. Same code style.

## Rules (economy.gd, numbers in balance.json)
- XP is **derived from the collection**, never stored, so old saves get full credit: owned figure 10, each evolution stage above the first 10, golden figure 40.
- Level 1..30. Cost from level L to L+1 = 30 + 6*L.
- Rewards are also derived from the level (nothing to claim). Every level from 2 to 30 gives exactly one:
  - income +5% (multiplies token income): levels 2, 7, 12, 17, 22, 27
  - hopper +1 slot: 3, 8, 13, 18, 23, 28
  - capsule interval -2% (additive between them): 4, 9, 14, 19, 24, 29
  - golden chance +0.0005 (absolute): 6, 11, 16, 21, 26
  - an exclusive decoration: 5, 10, 15, 20, 25, 30
- Exclusive decorations are entries in decor.json with a `level` field: never sold, owned once the level is reached, equipped by the player from the shop: machine «Розовый» (5), theme «Шоколад» (10), machine «Изумруд» (15), theme «Полночь» (20), a gold-bulb variant of the garland (25), a jewelled variant of the crown (30). Variants share the slot with the existing item and can be taken off the same way. Only colours and simple shapes, no new textures.
- Save one extra field, `level_seen`, so a level-up is announced once. Old saves lack it (treat as 1).

## UI (main.gd). The window is 480x160 and crowded
- A compact level badge with a thin progress bar in the hopper panel, between the "n/12" counter and the "open all" button. Clicking it opens a full-window level panel (like the shop): current level, XP to the next one, the next reward in plain Russian, a few rewards after it, and one line saying where XP comes from. A close button.
- When the level goes up: a message «Уровень N! <reward>» using the existing message mechanism (if several levels at once, announce the last one and how many gifts), a small particle burst, the existing buy sound, and an event `level_up` {level}. It must not cover or cancel a golden or evolution reveal.
- The shop now has 16 items: make the grid fit above the golden-capsule button without overlaps. Locked exclusive items show the level needed and do nothing when clicked.
- A button that changes the panel must not sit on top of a button in the panel it opens that spends something (double-click safety, the existing code already clears hits on panel change).
- `--panel=level` must work with `--demo`.

## Simulator and tests
- The simulated player equips nothing special; level perks apply automatically. Report per profile the median day of levels 10, 20 and 30, next to the existing columns.
- Add tests for XP, level thresholds, each reward type, exclusive decor (locked, unlocked, not buyable), save round trip and an old save without `level_seen`. Keep existing tests passing; tests that pin numbers may neutralise the perks in their fixed balance.

## Done
Godot: `godot`.
Script check clean, tests pass, simulator runs. Never touch the real save: use `--demo --save=<file under reports/>`. Do not tune numbers beyond this file. Final answer: changes, test result, simulator table.
