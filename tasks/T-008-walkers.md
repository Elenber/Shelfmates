# T-008: favourite figures walk along the top of the window

Godot 4.7.2 desktop companion, borderless 480x160 window that sits on screen all day. Read `src/main.gd` and `src/economy.gd`. You may edit `src/`, `tests/run_tests.gd`. Do not touch `art/`, `data/`. Same code style. A separate `src/walkers.gd` is welcome if it keeps main.gd readable.

## Behaviour
- Up to 3 chosen figures are outside the shelf, drawn about 30x30 with their current look (stage, gold).
- They live above the panels: the free strip over the hopper panel (floor at its top edge, y=62, x about 122..286) and over the shelf (floor at y=32, x about 292..476). Crossing between the two is a small jump.
- Mostly they stand. Now and then ONE of them takes a short stroll (1-2 s) to a new spot, turning to face the way it goes, with a little step bounce; sometimes it just hops. Roughly one action every 3-6 s in total, never two walkers on the same spot.
- Clicking a walker makes it jump and shows its name for ~1.5 s.
- The figure card (opened from the shelf) gets a button: «Гулять» / «Домой». When three are already out, «Гулять» sends the oldest one home.
- Choice is saved. A player who never chose gets up to 3 of the best owned figures automatically (gold first, then higher stage, then rarer); once the player presses a card button, the list is theirs, including empty.
- While a reveal, a message, the figure card or a full-window panel is on screen, walkers must not cover it or clutter it (hide or draw behind).

## Hard constraints
- **Click-through.** On Windows `mouse_passthrough_polygon` both captures clicks and clips drawing. Do NOT make the whole strip part of the polygon. Extend `_apply_shape` so that the outline gets a tight box only around each walker (merge boxes that touch), for both floors, and stays a single simple polygon without self-intersections. Update it only when a walker's box actually changes (a margin of a few px avoids updating every frame).
- **Idle cost.** Redraw only while something moves, use the lower idle frame rate the file already has for small gestures. Target: idle CPU stays near 3% of one core.
- Existing click areas do not move. Rules, economy numbers and event log do not change.

## Demo and tests
- `--demo` sends three figures out, so `--shot` shows them; `--anim-demo` includes a stroll and a jump.
- Tests: walker choice (auto, manual, limit of 3, empty list kept, save round trip, old save), and a test that builds the passthrough polygon for several walker positions (ends of both floors, touching boxes) and checks it is simple (e.g. `Geometry2D.triangulate_polygon` is not empty) and contains each walker's centre but not an empty point between walkers.

## Done
Godot: `godot`.
Script check clean, tests pass, `--demo --shot` and `--anim-demo --write-movie` run without script errors (always `--save=<file under reports/>`, never the real save; delete what you record). Final answer: behaviour, test result, anything you could not do.
