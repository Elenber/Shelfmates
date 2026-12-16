# T-006: animations

Godot 4.7.2 desktop companion: a 480x160 borderless window that sits on the screen all day. Everything is drawn in `src/main.gd` with `_draw()`. Read it first. Edit only `src/main.gd` (a new helper script under `src/` is fine if it keeps main.gd readable).

## Hard constraints
- Idle cost matters. The window redraws only while something moves (see how `_process` decides `moving`). Keep that: idle animations are short and rare, with no redraw between them. Target: idle CPU stays around 1-2% of one core.
- On Windows the passthrough polygon also clips drawing (`_apply_shape`). Anything drawn outside `SHAPE` needs the larger shape while it is visible.
- Click areas (`hits`) must stay where they are now; animate only the drawing.
- Game rules, save format, economy and event log do not change. "Open all" and the merge queue keep working and do not get slower.
- Same code style as the file. No new textures or assets.

## Animations
1. **Shelf life.** Every 1.5-3.5 s one random owned figure on the shown shelf does a ~0.6 s move: a hop with squash and stretch, or a wiggle. Golden figures also get a short glint every few seconds.
2. **Capsule opening.** The capsule (rarity colour) shakes briefly, its two halves fly apart, the figure pops out with overshoot, then behaves as now. When capsules are being opened in a row ("open all"), skip the shake.
3. **Machine.** Capsules in the globe jostle while the crank turns and when a capsule drops; the machine body squashes a little on a drop.
4. **Hopper.** A newly arrived capsule bounces as it settles. When the hopper is full, its capsules wiggle now and then.
5. **Feedback.** A pressed button shrinks for ~0.12 s. Panels (upgrades, settings, shop, figure card) appear with a ~0.15 s pop or slide.
6. **Card.** The figure on the figure card (if the card shows one; add a small one if there is room) bobs while the card is open.

## Recording hook
Add a user argument `--anim-demo` (used together with the existing `--demo` and `--save=`): after start it plays a fixed script of about 10 seconds: a few shelf hops, one crank turn, a capsule opening, a merge, a golden reveal, then the shop panel opening. Random choices in it use a fixed seed. It must work with `--write-movie out.avi --fixed-fps 30`, and quit by itself at the end.

## Done
Godot: `godot`.
`--headless --check-only -s src/main.gd` is clean, `--headless -s tests/run_tests.gd` passes, the anim demo runs to the end without script errors (point `--save=` at a file under `reports/`, never the real save). Final answer: what moves and when, and the exact command you used for the demo.
