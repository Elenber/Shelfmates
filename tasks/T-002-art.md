# T-002: three figure series and their SVG art

A desktop idle game where capsules open into small weird figurines. All characters must be ORIGINAL: no existing brands, mascots, film, game or meme characters.

## Files you own (create only these)
`data/series_1.json`, `data/series_2.json`, `data/series_3.json`, `art/s<N>_<code>.svg` (39 files). Touch nothing else.

## Format
`{"id":"s1","name":"<series name in Russian>","figures":[{"id":"s1_c1","name":"<short Russian name, max 18 chars>","rarity":"common","sprite":"res://art/s1_c1.svg"}]}`
Per series, in this order: `c1..c6` common, `u1..u4` uncommon, `r1..r2` rare, `s1` secret (`rarity` = `common`/`uncommon`/`rare`/`secret`).

## Themes
1. «Офисные овощи»: vegetables with office jobs (e.g. баклажан-бухгалтер).
2. «Кухонные рыцари»: kitchen appliances as knights (e.g. тостер-рыцарь).
3. «Ночные пельмени»: dumplings with night-time hobbies.
Funny and cute. Rarer figures look fancier (gold details, sparkles, cape); the secret one is clearly special.

## Art rules (rendered by Godot 4 ThorVG and shown as small as 26x26 px)
- `viewBox="0 0 64 64"`, `width="64" height="64"`, transparent background.
- Flat 2D, thick dark outline (stroke `#2b2038`, width 3), bold saturated fills, big simple eyes.
- One clear silhouette per character, distinct from the others at 26 px.
- Only basic SVG: path, circle, ellipse, rect, polygon, line, g, transform. NO text, filters, masks, clipPath, CSS classes, `<style>`, external refs or gradients.

## Done
Every JSON parses, every sprite path exists, every SVG is well-formed XML. Check with a script (python is available). Final answer: a short list of series and names.
