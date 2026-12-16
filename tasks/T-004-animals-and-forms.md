# T-004: an animal series and evolved forms for every figure

Existing desktop idle game: capsules give small figurines; three identical ones can evolve into a new character. Look at `data/series_1.json` and a few files in `art/` to match the style. Art rules are in `tasks/T-002-art.md` (same palette outline, viewBox, allowed SVG elements). All characters ORIGINAL: no existing brands, mascots, film, game or meme characters.

## Files you own
`data/series_1.json` ... `data/series_4.json`, `art/*.svg` (new files; do not redraw the existing 39). Touch nothing else.

## 1. New series 4: animals
`data/series_4.json`, id `s4`, a Russian series name about cosy animals with jobs or hobbies. 13 figures `s4_c1..c6`, `s4_u1..u4`, `s4_r1..r2`, `s4_s1`, SVGs `art/s4_<code>.svg`. Each a DIFFERENT species with a clearly different silhouette (ears, tail, beak, shell, trunk, wings...), recognisable at 26x26 px. Not a row of identical round faces.

## 2. Two evolved forms for each of the 48 non-secret figures (series 1-4)
Add to each non-secret figure: `"forms":[{"name":"...","sprite":"res://art/s1_c1_f2.svg"},{"name":"...","sprite":"res://art/s1_c1_f3.svg"}]` (Russian names, max 18 chars). Secrets get no `forms`. Do not change existing ids, names, rarities or sprites.
- The evolution is a NEW character that is still recognisably the same creature (keep its main colour and shape cue).
- f2: a promotion: bigger pose, new outfit or prop that changes the silhouette.
- f3: spectacular final form: e.g. wings, crown, cape, mount or vehicle, aura shapes. Clearly different from f2 even at 26 px.
- Draw each individually. A shared helper script is fine, but two figures must not differ only by colour, and f2/f3 must not be the base picture with a sticker on it.

96 + 13 = 109 new SVG files.

## Done
Validate with a script (python is available): all JSON parse, every sprite path exists, every SVG is well-formed and uses only allowed elements. Final answer: series 4 names and a few example evolution chains.
