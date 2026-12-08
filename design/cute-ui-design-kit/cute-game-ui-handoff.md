# Handoff: UI/visual polish for the "cute-" Godot game

Context carried over from an earlier Claude session. Read this first, then ask the user what to do next.

## The project
- Public repo: https://github.com/ToDarkClown/cute- (Godot 4). Read it by streaming (web/API), do not clone it unless the user says so.
- A cozy game with four parts: tower defense "守住萝卜田", courtyard "萝卜小院", desktop pets "桌边团子兔", and 9 arcade mini-games (pinball, seed catching, bubble, marble, breakout, sky shooter, fruit, slots, card packs).
- The user develops it with Codex. Everything works functionally, but nothing looks polished: the settings page feels empty, the pinball looks crude, the seed-catching game is the best-looking part.

## What was decided
- Assemble generated art in the engine instead of drawing UI with code (StyleBoxFlat / `_draw`).
- Work target-image-first: mockup screens -> UI kit (9-slice textures) -> Theme resource -> replace per screen.
- Settings page: row layout (icon, label, hint, control), grouped sections, footer with actions.
- Pinball: keep every collision coordinate; redo only the art as layers over the unchanged physics layout.
- Art pipeline in the repo: ImageGen at 1024 px on magenta #ff00ff, keyed with `min(R,B)-G` (tools/build_seed_art_v2.py). Asset IDs `P-<MODULE>-NN`.

## The design kit (the user has it as cute-ui-design-kit.zip, 123 MB)
The local working copy was deleted; ask the user where they unpacked the zip.
- `01-design-system/` style "小院手账": warm paper with grain, wooden plaques with brass nails, leaf-green primary, clay accent, light from top-left, warm brown outlines; enamel/brass only on arcade cabinets. tokens.json holds the colours.
- `02-ui-kit/` 98 transparent PNG parts at @1x/@2x/@3x + `ui-kit-manifest.json` (file, size_1x, visible_1x, pad, slice, content, stretch, note). Godot mapping: texture_margin = slice, expand_margin = pad, content_margin = content, axis stretch tile_fit for grain textures else stretch.
- `03-icons/` 68 icons, colour and mono, SVG + PNG 24/48/72.
- `04-screens/` 48 mockups (HTML + 2x PNG) at the game's logical resolution; `index.html` is the gallery. Groups: main (15), garden (10), pet (7), arcade (16).
- `05-asset-specs/` 167-item asset list (P0 40, P1 75, P2 52) with English image prompts and a style bible; pinball collision guide.
- `godot-integration.md` and `06-codex-handoff.md` (phased Codex task list with acceptance checks).

## Editing and re-rendering the kit
Every PNG is rendered from the HTML/CSS in the zip, so tweaks mean: edit the HTML/CSS, then re-render.
- Sources in `src/`: kit.css (tokens, surfaces, buttons, controls), screens.css, icons.js (68 icons as SVG data), ui.js (art tags, bunny), kit-export.html (the 98 UI parts), icon-export.html, render.js, build-manifest.js, gen-icon-svgs.js, merge-assets.js, gen-gallery.js. Each screen group has its own css/js next to its HTML.
- render.js needs Node, Playwright and Chrome at `C:/Program Files/Google/Chrome/Application/chrome.exe` (no browser download). It loads Playwright from `PLAYWRIGHT_PATH` if set, else from an old absolute path; in a new folder run `npm i playwright` there (or set PLAYWRIGHT_PATH). It needs network for Google Fonts (Noto Sans SC, ZCOOL KuaiLe).
- Commands, run from the kit root:
  - one screen: `node src/render.js page <html> <png> <w> <h> <dpr>`; check at dpr 1, ship at dpr 2 (e.g. `node src/render.js page 04-screens/main/settings.html 04-screens/main/settings.png 1280 720 2`). Use the PNG's current size / 2 as w and h.
  - many screens: `node src/render.js pages <list.json>` with `[{html, out, w, h, dpr}]`.
  - UI parts: `node src/render.js elements src/kit-export.html 02-ui-kit/png 1,2,3`, then `node src/build-manifest.js 02-ui-kit/png`.
  - icons: `node src/gen-icon-svgs.js 03-icons/svg`, then `node src/render.js elements src/icon-export.html 03-icons/png 1,2,3`, then delete `03-icons/png/manifest.raw.json`.
  - asset list and gallery: `node src/merge-assets.js .` and `node src/gen-gallery.js .`.
- After every render, open the PNG and check for overlaps, clipping and wrapped text.

## Known caveats
- Godot API names in godot-integration.md were not checked against Godot docs.
- @2x art with the 1600x900 window at 1.25 scale doubles 9-slice corners; use @1x with linear filtering, or a custom StyleBox.
- Mockups use placeholder content (visitor names, achievements, cosmetic prices, some talent/reward/card names).
- Two real overlaps exist in the game code (fixed only in mockups): breakout bottom toolbar vs item bar; sky shooter pause button vs toolbar.

## User constraints
- Reply in Chinese.
- This machine and its Claude account belong to the user's company: never upload anything to this account (artifacts, docs, company git). Anonymous temp hosts (temp.sh) were OK when the user chose them.
- The user wanted no trace of this work in the company repo's Docs/CLAUDE_LOG.md (a hook logs every prompt there).
