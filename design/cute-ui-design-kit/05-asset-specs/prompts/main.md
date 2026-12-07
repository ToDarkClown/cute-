# Main window (tower defense) art prompts

These are the art slots in `04-screens/main/*.html`. Every slot is tagged `ART <id>` in the mockups. All sizes are logical pixels: @1x matches the 1280×720 canvas, and @2x is the texture you actually ship.

## Shared style line ({shared style} in the prompts below)

> cozy hand-painted pastoral storybook illustration, warm cream paper, soft gouache texture with visible brush grain, light from the top-left, warm brown outlines (never black), low-saturation leaf greens and clay oranges, gentle rim light, no text, no letters, no UI, no watermark

**Sprites and props** use the keying pipeline (`tools/build_seed_art_v2.py`):
- Generate on a flat magenta background `#ff00ff`, 1024 px source, subject centred with 8% margin.
- No magenta inside the subject and no cast shadow on the background.
- Key with `min(R,B)-G`, then slice and downscale to @2x and @1x.

Add this to sprite prompts:

> isolated on a flat pure magenta (#ff00ff) background, no shadow on the background, no magenta in the subject

**Characters** already exist in the game (actor portraits). Use the existing portrait as an image reference so new renders stay on-model; the prompts only fix pose, framing and finish. The mockups use tinted "bun" placeholders. Their colours are the companion theme accents from `s6_garden_scene.gd`.

---

## P-BTL-01 · 战场底图 (battle backdrop)
- **Used in:** battle-prep, battle-wave, result-win; also blurred behind every main modal (Board 12,90,960,540).
- **Size:** 960×540 @1x / 1920×1080 @2x.
- **Transparency and slicing:** opaque, no slicing. One image per region, six in total.
- **Composition notes:** roads, pads, granary and units are drawn by code on top, so keep the middle 70% calm: low-contrast grass with soft value changes only. Put decor (trees, fences, flowers, stones) on the outer 15% border. Lanes enter from the right edge; the granary sits around x 40–170, y 190–350.
- **Prompt:**
  > top-down three-quarter view of a gentle meadow battlefield for a cozy tower-defense game, soft grass with subtle mowing stripes, calm open centre, decorative border of bamboo fence, wildflowers, small stones and a leafy tree in the top-left corner, faint dirt patches where paths could go, spring morning light, [region variant], {shared style}
- **Region variants:**
  - 春芽萝卜田: fresh spring sprouts and pale blossoms.
  - 盛夏溪谷: a creek along the bottom edge, deep summer greens.
  - 金秋丰收镇: golden stubble, hay bales, orange leaves.
  - 萤火幽林: dusk teal forest edge with tiny fireflies.
  - 冬雪山谷: light snow cover, frosted grass, pale blue shadows.
  - 远古萝卜之森: giant mossy radish-root arches, ancient stones.

## P-BTL-02 · 道路 (road strip)
- **Used in:** battle-prep and battle-wave. It replaces the SVG road placeholder (40 px wide, 48 px with the edge).
- **Size:** 128×48 @1x / 256×96 @2x.
- **Transparency and slicing:** transparent edges; tiles horizontally. Use it as a `Line2D` texture with tile mode along each lane polyline.
- **Prompt:**
  > seamless horizontal strip of a packed dirt garden path seen from above, sandy beige centre with a few pebbles and tiny footprints, soft grassy torn edges on both long sides, tileable left to right, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-BTL-03 · 萝卜仓 (granary / base)
- **Used in:** board left side, 130×150 slot, plus the briefing goal 守住仓库.
- **Size:** 128×150 @1x / 256×300 @2x.
- **Transparency and slicing:** transparent; 3 frames (完好 / 受损 / 损坏).
- **Prompt:**
  > small round wooden radish storehouse with a thatched dome roof shaped like a radish top, little door, baskets of radishes by the entrance, three-quarter top-down view, three versions side by side: intact, slightly damaged with a few loose planks, badly damaged with a torn roof, {shared style}, isolated on a flat pure magenta (#ff00ff) background
- **Related assets:** the twin baskets (双筐) and the escort cart (运菜车) use the same treatment; they are listed as P-BTL-08 and P-BTL-09.

## P-BTL-04 · 草垫 (guard pad)
- **Used in:** dashed-ellipse placeholders on the board, 60×36 visible area.
- **Size:** 72×44 @1x / 144×88 @2x.
- **Transparency and slicing:** transparent; 3 states (空 / 悬停可放置 / 已占用).
- **Prompt:**
  > small oval woven straw mat lying on grass seen from above, soft rim of clover, three versions: plain, glowing with a warm golden outline for hover, slightly pressed down for occupied, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-BTL-05 · 入口标记 (lane entry marker)
- **Used in:** the clay pills with a flag and lane number at the right board edge.
- **Size:** 48×48 @1x / 96×96 @2x.
- **Transparency and slicing:** transparent; the lane number is drawn by code on the blank plate.
- **Prompt:**
  > tiny wooden arrow signpost stuck in the grass pointing left, with a blank round plate for a number and a little red cloth flag, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-BTL-06 · 路线设施 (route facilities)
- **Used in:** the empty socket (dashed clay ring with a wrench) and 缠脚草环 built on lane 1 (battle-wave).
- **Size:** socket 40×40; each facility 64×48 @1x (×2 for @2x).
- **Transparency and slicing:** transparent; 3 sprites (空槽 / 缠脚草环 / 豆荚陷阱).
- **Prompt:**
  > three small garden trap props seen from above: an empty round dirt socket ringed with tiny stakes; a coiled ring of tangled vine grass; a cluster of fat green bean pods half-buried and ready to pop, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-BTL-07 · 菜畦与作物 (sidebar plot and crops)
- **Used in:** the 菜地 panel plots (108×36 soil bed) in battle-prep and battle-wave.
- **Size:** soil bed 108×40; crop icons 40×40 @1x (×2 for @2x).
- **Transparency and slicing:** transparent. Crops come in 3 stages each: 萝卜 / 叶菜 / 毛豆 × 发芽 / 生长 / 成熟.
- **Garden overlap:** the garden fork uses the same crops; share one sheet.
- **Prompt:**
  > a small rectangular raised soil bed with a wooden edge seen from slight top-down, plus a sprite sheet of crops in three growth stages each: radish, leafy greens, edamame; sprout, young plant, ripe with a soft sparkle, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-BTL-08 · 双粮筐 (twin baskets, goal 守住两只粮筐)
- **Used in:** the twin-basket levels, which use the same slot as P-BTL-03.
- **Size:** 72×64 @1x each.
- **Transparency and slicing:** transparent; 2 states (满 / 受损).
- **Prompt:**
  > two round woven grain baskets full of radishes and greens, one slightly tipped, plus a damaged version with spilled vegetables, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-BTL-09 · 运菜车 (escort cart, goal 护送运菜车)
- **Used in:** the escort levels; the HUD is s7_2_objective_hud.gd.
- **Size:** 72×56 @1x.
- **Transparency and slicing:** transparent; 4 frames (move ×2, damaged, arrived).
- **Prompt:**
  > tiny wooden vegetable cart with two wheels loaded with radishes and cabbages, small cloth canopy, side view slightly from above, two wheel-rotation frames, a damaged version with a cracked wheel, and an arrived version with a little flag, {shared style}, isolated on a flat pure magenta (#ff00ff) background

---

## P-CHR-01..08 · 守卫 (guardians)
- **Used in:**
  - recruit cards: 42×42 portrait
  - board units: 56 px tall
  - guardian-info: 116×116
  - codex: 74×74
  - reward cards: 150×120
- **Size per character:**
  - portrait bust: 128×128 @1x / 256×256 @2x
  - battle sprite frames: 96×96 @1x / 192×192 @2x (idle ×4, attack ×4, hurt ×2, cheer ×2)
- **Transparency and slicing:** transparent; sprite sheet in rows.
- **Base prompt:**
  > chibi round-bodied guardian character for a cozy tower-defense game, [description], big friendly eyes, soft blush, chunky readable silhouette that stays clear at 48 px, consistent with the reference portrait, {shared style}, isolated on a flat pure magenta (#ff00ff) background
- **Characters:**

| id | name | role | accent | [description] |
|---|---|---|---|---|
| P-CHR-01 | 大嘴守卫 (bigmouth) | 近战拦截 | #d98d86 | a sturdy pink blob guard with a huge wide mouth and tiny arms, standing firm with a little wooden shield |
| P-CHR-02 | 叶帽医师 (healer) | 单体治疗 | #8fae6a | a small green medic wearing a big leaf as a hat, carrying a dewdrop satchel |
| P-CHR-03 | 长颈哨兵 (longneck) | 远程单体 | #d3a54a | a tall-necked golden sentinel with a lookout scarf, holding a seed slingshot |
| P-CHR-04 | 雾团守护 (fog) | 范围减速 | #7e9aa6 | a soft blue-grey puff of fog with a sleepy face, trailing mist wisps |
| P-CHR-05 | 蘑菇投手 (mushroom) | 范围伤害 | #a97a8f | a mauve mushroom-cap thrower juggling spore balls |
| P-CHR-06 | 铃铛团子 (bell) | 群体辅助 | #c79040 | a round amber dumpling with a brass bell on a ribbon, cheerful pose |
| P-CHR-07 | 篮球鸡 (deepseek) | 远程控场 | #e0955a | a plump orange chick spinning a small basketball on one wing |
| P-CHR-08 | 萝卜猫 (claude) | 结界控场 | #c2704a | a clay-orange cat with a radish-leaf tuft on its head, casting a soft leafy barrier |

## P-ENM-01..09 · 来客 (enemies)
- **Used in:**
  - board: 40×34
  - wave details: 40×40 mini, 110×110 feature
  - codex: 74×74
  - briefing boss: 80×80
- **Size per enemy:**
  - sprite frames: 64×64 @1x / 128×128 @2x (walk ×4, hit ×2)
  - portrait: 96×96 @1x / 192×192 @2x
- **Transparency:** transparent.
- **Base prompt:**
  > cute harmless garden pest monster for a cozy tower-defense game, [description], round readable silhouette, small dot eyes, never scary, {shared style}, isolated on a flat pure magenta (#ff00ff) background
- **Enemies:**

| id | name | [description] |
|---|---|---|
| P-ENM-01 | 慢悠悠史莱姆 | a mint-green jelly slime with a lazy smile, splits into two small ones |
| P-ENM-02 | 犰狳侦察员 | a tan armadillo scout with banded shell plates and a tiny satchel of pebbles to throw |
| P-ENM-03 | 硬壳史莱姆 (boss in briefing) | a large slime wearing a walnut-shell helmet and shell armour plates, second-phase cracked version |
| P-ENM-04 | 花苞史莱姆 | a pink flower-bud slime with a green leaf cap that heals friends with petals |
| P-ENM-05 | 卷球来客 | a pill-bug visitor that rolls into a ball to rush forward |
| P-ENM-06 | 药篓蜗牛 | a snail carrying a woven herb basket on its shell |
| P-ENM-07 | 掘地小鼹鼠 | a little mole with a miner's scarf popping out of soil |
| P-ENM-08 | 小花苞团子 | a tiny bud dumpling, a minion spawned by the bud slime |
| P-ENM-09 | 投壳怪 (shell-thrower, G011 / G032) | a hermit-crab-like creature lobbing nut shells |

---

## P-MAIN-01 · 关卡缩略图 (level thumbnails)
- **Used in:** chapter-select cards (186×134; in the game 185×112).
- **Pipeline:** code. Draw it from level data, as the game already does; only the style changes:
  - fill #e6edcf with two soft light blobs
  - roads: #997357 7 px under #d9c095 3 px
  - pads: #507559 dots
  - granary: a small clay rounded rect on the left
  - locked: 55% opacity with a 38 px lock disc
- **Prompt:** none (code-drawn).

## P-MAIN-02 · 结算横幅与徽章 (result banner and emblem)
- **Used in:** result-win (stage A). Banner 470×132, ribbon tails 40 px each side; emblem 76×76.
- **Size:** banner 560×140 @1x including the tails; emblem 80×80 @1x (×2 for @2x).
- **Transparency and slicing:** transparent. Win and lose versions:
  - win: dark leaf green #304739, brass rim, gold emblem with a check
  - lose: plum #49343a, dusty brass, a muted emblem with a cross
- **Pipeline:** the banner body can be rendered from `result-win.html` (HTML-render). The emblems are ImageGen.
- **Prompt (emblems):**
  > round gold medallion badge with a carved check mark and a laurel of wheat ears around the rim, soft shine; and a matching dusty pewter medallion with a gentle cross mark and wilted leaves, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-MAIN-03 · 彩纸 (confetti)
- **Used in:** result-win.
- **Pipeline:** keep it code-drawn, with colours #ffd376 #fcf0b4 #bde194 #fff6dc #f1aa84 from s5_battle_result_effect.gd.
- **Optional sprite sheet:** 8 shapes, 16×24 @1x, of tiny paper petals, leaves and ribbon curls.
- **Optional prompt:**
  > sprite sheet of eight tiny paper confetti pieces: petals, round leaves, ribbon curls, in butter yellow, cream, soft green and peach, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-MAIN-04 · 稀有度卡框 ×5 (rarity frames)
- **Used in:** reward-cards (cards ≥292 tall; mockup 300×372) and the legend chips.
- **Size:** 300×372 @1x per frame (×2 for @2x).
- **Transparency and slicing:** transparent; 9-slice with corners 28 and the top band 50.
- **Pipeline:** HTML-render. The CSS in `reward-cards.html` (`.rc.white/.green/.blue/.purple/.rainbow`) is the source. The rainbow frame keeps the game's animated border shader; export only its inner panel.
- **Colours (fill / border):**
  - 普通 · 白: #fffdf4 / #9b8877
  - 精良 · 绿: #e5efd4 / #64804c
  - 稀有 · 蓝: #deedf7 / #487797
  - 史诗 · 紫: #eee2f8 / #8060a1
  - 传说 · 彩: #f5d889 / #ae7638, conic rainbow rim

## P-MAIN-05 · 天赋节点图标 (talent node icons)
- **Used in:** talents (52×52 discs with a 28 px icon; root 62×58).
- **Size:** icons 56×56 @1x / 112×112 @2x; about 20 icons, one per node.
- **Transparency and slicing:** transparent, on one sheet. The disc frames (锁定 / 可激活 / 已激活 / 满级) stay code-drawn or come from the UI kit.
- **Prompt:**
  > sprite sheet of small round-edged emblem icons for a cozy skill tree: wooden shield, sharp tooth, healing leaf, paw print, satchel of grain, coin pouch, whistle target, popping bean pod, grass hedge, vine snare, bean trap, radish heart, each centred in its own cell with even spacing, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-MAIN-06 · 天赋树底图 (talent map backdrop)
- **Used in:** talents. The virtual canvas is 1910×1070 (pan and zoom); the mockup viewport is 1136×482.
- **Size:** 1910×1070 @1x / 3820×2140 @2x (or 2865×1605 if memory is tight).
- **Transparency and slicing:** opaque, no slicing.
- **Layout:** four soft regions for the group labels:
  - 守卫强化: around (608,353)
  - 战前补给: (1372,351)
  - 主动技能: (1267,555)
  - 路线设施: (1710,688)
- **Prompt:**
  > soft parchment map of a garden valley seen from above for a skill tree background, very low contrast pale sage and cream, faint dotted footpaths, four gentle clearings each with a subtle motif (shields and grass, sacks of grain, wind chimes, little fences), wide calm empty areas for nodes and labels, {shared style}

## P-MAIN-07 · 资源大图标 (resource icons)
- **Used in:**
  - top bar chips: 筹备粮 34 px ring, 金币 34 px ring
  - 高级出征 supply crates
  - result reward: 54 px coin
- **Size:** 48×48 @1x / 96×96 @2x; 4 icons (筹备粮袋, 金币, 出征补给箱, 基地护盾).
- **Transparency:** transparent.
- **Prompt:**
  > four chunky game resource icons: a cloth grain satchel tied with string, a shiny gold coin with a radish emblem, a small wooden supply crate with a leaf stamp, a round wooden base shield, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-MAIN-08 · 主动技能图标 ×5 (active skill icons)
- **Used in:**
  - Q/W skill slots: 36×36 tile, 22 px icon
  - reward card art: 150×120
  - 主动技能 page
- **Size:** 64×64 @1x / 128×128 @2x; 5 icons.
- **Transparency:** transparent.
- **Prompt:**
  > five round skill icons for a cozy tower-defense game: 哨声集火 a wooden whistle with sound rings over a target; 救急萝卜 a glowing radish with a small heart; 爆豆荚 a bursting bean pod with flying beans; 萝卜诱饵 a radish on a string lure; 临时草篱 a quick-growing grass hedge, {shared style}, isolated on a flat pure magenta (#ff00ff) background

## P-MAIN-09 · 区域章节插画 ×6 (region banners)
- **Used in:** chapter-select header strip (150×48 slot); it can also head the 成长旅程 page.
- **Size:** 300×96 @1x / 600×192 @2x; 6 regions.
- **Transparency and slicing:** opaque, rounded by the UI.
- **Prompt:**
  > wide panoramic vignette of [region] for a chapter banner, gentle horizon, small radish-field details in the foreground, {shared style}
- **Regions:**
  - 春芽萝卜田: spring radish field with sprouts.
  - 盛夏溪谷: summer creek valley with a wooden bridge.
  - 金秋丰收镇: autumn harvest market town with hay.
  - 萤火幽林: firefly forest at dusk with lanterns.
  - 冬雪山谷: snowy mountain valley with a small barn.
  - 远古萝卜之森: ancient forest of giant radish roots.

## P-MAIN-10 · 关卡预览插画 (briefing preview)
- **Used in:** briefing hero panel, 250×150.
- **Size:** 250×150 @1x / 500×300 @2x.
- **Transparency:** opaque.
- **Pipeline:** code. Crop P-BTL-01 of the level's region and overlay the code-drawn level thumbnail (P-MAIN-01) at 40% opacity. No new ImageGen is needed.
