# Courtyard (萝卜小院) and food art: generation prompts

Screens: `04-screens/garden/island.html`, `manage-*.html`.

**Scale note.** The courtyard window is a 480×300 logical canvas that the game scales by 2.0 by default (`garden_scale`; the slider allows up to 2.0). Treat @2x as the native size, and keep @1x only for small-scale users.

**Shared style line.** Append this to every prompt below:

> cozy hand-painted pastoral storybook illustration, warm cream paper, soft gouache texture, gentle light from the top-left, warm brown outlines (never black), low-saturation leaf greens and clay oranges, rounded friendly shapes, no text, no letters, no watermark

**Sprite rule.** Every transparent sprite is generated at 1024 px on a flat solid magenta `#ff00ff` background, with no cast shadow on the background, and then keyed with the existing pipeline (`tools/build_seed_art_v2.py`, key `min(R,B)-G`). Downsample to the sizes listed.

Character portraits come from fork A's `P-CHR-01..08` (main.md); they are not redefined here.

---

## P-GDN-01 浮空草岛 (floating grass island)
- **Used in:** `island.html` (whole courtyard window). It replaces the procedural island in `s6_garden_scene.gd`.
- **Export:** 460×200 @1x, 920×400 @2x. Placed with its top-left at about (20,94) on the 480×300 canvas.
- **Transparent:** yes. **Slicing:** none, single sprite. The click outline stays in code (`s6_garden_scene.gd:11-25` anchors).
- **Prompt:** A small floating grassy island seen from a 3/4 top-down view, wide oval top of soft spring grass with tiny clover and flower specks, a thick earthy soil skirt underneath with roots and small pebbles hanging off, a pale stepping-stone path curving from the upper left to the lower right. Leave four flat empty rectangular areas for garden beds on the left half and a flat clearing on the lower right for a cushion. Isolated on flat magenta #ff00ff.

## P-GDN-02 田垄 · 空田 (empty garden bed)
- **Used in:** `island.html` plot slot (empty state), `manage-planting.html` card icon.
- **Export:** 112×56 @1x, 224×112 @2x.
- **Transparent:** yes. **Slicing:** none.
- **Prompt:** A small raised wooden-framed garden bed filled with freshly tilled brown soil, neat furrows, a tiny cloth seed pouch leaning on the front edge, viewed from the same 3/4 top-down angle. Isolated on flat magenta #ff00ff.

## P-GDN-03 田垄 · 生长中 (growing bed, 2 stages)
- **Used in:** `island.html` plot (growing), `manage-planting.html`.
- **Export:** 112×56 @1x per frame, 224×112 @2x. Two frames: sprout (under 1/3 progress, 28 px plant) and young plant (40 px plant).
- **Transparent:** yes. **Slicing:** horizontal strip of 2 frames.
- **Prompt:** The same wooden garden bed with dark moist soil and a small green sprout in the centre (frame 1) / a taller leafy young plant (frame 2), a few water droplets glistening on the soil. Isolated on flat magenta #ff00ff.

## P-GDN-04 田垄 · 成熟 (ripe bed)
- **Used in:** `island.html` plot (ripe), `manage-planting.html`.
- **Export:** 112×56 @1x, 224×112 @2x. Three crop variants: 萝卜 / 叶菜 / 毛豆. Sparkles stay as code particles.
- **Transparent:** yes. **Slicing:** horizontal strip of 3 variants.
- **Prompt:** The same wooden garden bed with a plump ripe crop ready to harvest — a round pink-red radish with leafy top peeking out of the soil (variant 1), a bushy head of leafy greens (variant 2), a cluster of green edamame pods (variant 3). Isolated on flat magenta #ff00ff.

## P-GDN-05 小院木牌 (courtyard sign board with posts)
- **Used in:** `island.html` sign (Rect2(18,14,101,34) with posts to (38,126) and (95,106)). The title text 萝卜小院 stays as a Label.
- **Export:** 112×118 @1x, 224×236 @2x.
- **Transparent:** yes. **Slicing:** none. Leave the board face plain for the text.
- **Prompt:** A small hand-made wooden signboard on two uneven wooden posts of different lengths, plain warm wood plank face with brass nail heads at both ends, a tiny sprout carved on the left, three small hooks under the board for hanging charms. Isolated on flat magenta #ff00ff.

## P-GDN-06 小院挂饰 (hanging charms, set)
- **Used in:** `island.html` charm slots (3 × 19×21 under the sign), `manage-wishes.html` 挂饰 tab.
- **Export:** 19×21 @1x, 38×42 @2x per charm, and 64×64 for the collection card.
- **Transparent:** yes. **Slicing:** grid, one charm per cell. There are 8 charms, one per companion wish reward.
- **Prompt:** A sheet of 8 tiny hanging charms on short strings, each themed for a companion: a little bell, a radish, a basketball, a leaf cap, a mushroom, a fog puff, a big-mouth bun face, a carrot cat face. Each is evenly spaced in its own cell. Isolated on flat magenta #ff00ff.

## P-GDN-07 大树 (courtyard tree)
- **Used in:** `island.html` (foot at (358,135), about 105–112 wide).
- **Export:** 112×104 @1x, 224×208 @2x.
- **Transparent:** yes. **Slicing:** none. Sway is done in code.
- **Prompt:** A round, fluffy deciduous tree with a short sturdy trunk and a soft layered green canopy, a few blossoms, light catching the upper-left leaves. Isolated on flat magenta #ff00ff.

## P-GDN-08 休息软垫 (rest cushion)
- **Used in:** `island.html` Rect2(346,202,92,44). The companion naps here.
- **Export:** 92×44 @1x, 184×88 @2x.
- **Transparent:** yes. **Slicing:** none.
- **Prompt:** A plump round floor cushion in soft clay-orange fabric with a stitched seam and a small tassel, slightly squashed in the middle as if someone napped on it, 3/4 top-down view. Isolated on flat magenta #ff00ff.

## P-GDN-09 小院道具组 (courtyard props)
- **Used in:** `island.html` (bushes, fern, stones, bucket, flower patches, grass tufts).
- **Export:** sheet. Cells: bush 34×24, fern 24×24, stones 20×12, bucket 18×20, flower patch 28×14, grass tuft 14×10 (@1x); double for @2x.
- **Transparent:** yes. **Slicing:** grid sheet, one prop per cell.
- **Prompt:** A sprite sheet of small garden props in matching style: two round leafy bushes, a curled fern, a pair of smooth grey-beige stones, a little wooden water bucket, two tiny wildflower patches, three grass tufts. Each is isolated in its own cell. Isolated on flat magenta #ff00ff.

## P-GDN-10 小院氛围粒子 (ambient particles)
- **Used in:** `island.html` ambience (butterflies, fireflies, falling leaf).
- **Export:** 12×12 @1x, 24×24 @2x per frame. Butterfly 2 wing frames, firefly 1 frame (glow is added in code), leaf 1 frame.
- **Transparent:** yes. **Slicing:** horizontal strip.
- **Prompt:** Tiny pastel particle sprites: a small cream butterfly with wings open and wings closed, a soft yellow firefly bug, a single falling green leaf. Isolated on flat magenta #ff00ff.

## P-GDN-11 小院配色主题 (companion theme variants, 8)
- **Used in:** `manage-wishes.html` 小院配色 tab. These are the courtyard theme rewards keyed by companion (`s6_garden_scene.gd:27-41` accent colours: bigmouth d98d86, healer 8fae6a, longneck d3a54a, fog 7e9aa6, mushroom a97a8f, bell c79040, deepseek e0955a, claude c2704a).
- **Export:** a recolour of P-GDN-01 + P-GDN-09 per theme (same sizes), plus a 160×100 preview thumbnail @1x (320×200 @2x).
- **Transparent:** yes for the island, no for the thumbnail. **Slicing:** none.
- **Prompt:** The same floating island, re-themed with a seasonal palette led by `<accent colour name>`: flowers, bush blossoms and small decorations take the accent colour, while the grass stays soft green. Keep the composition identical to the base island. Isolated on flat magenta #ff00ff.

## P-GDN-12 心愿照片 (wish photos)
- **Used in:** `manage-wishes.html` current wish preview and 照片 tab. These are the 照片 rewards, one per photo wish (8).
- **Export:** 160×120 @1x, 320×240 @2x.
- **Transparent:** no, it is a full scene. **Slicing:** none.
- **Prompt (example for 萝卜还是纸巾):** A warm snapshot-style little scene: the carrot cat companion sitting beside a tissue box with a big green leaf laid neatly next to it, a small watering can nearby, soft morning light, cosy courtyard background. Framed like a casual polaroid photo, with no border drawn. Repeat per wish using its request text.

## P-GDN-13 伙伴合照 (companion group photo)
- **Used in:** `manage-wishes.html` 照片 tab ("萝卜猫与团子兔" 伙伴合照), and companion max-affection 拍合照.
- **Export:** 160×120 @1x, 320×240 @2x. One per companion (8).
- **Transparent:** no. **Slicing:** none.
- **Prompt:** A cheerful group photo of the companion `<name>` hugging a round bun-shaped bunny (团子兔) in the courtyard, both smiling at the camera, flowers and the wooden sign behind them, golden afternoon light.

## P-GDN-14 访客立绘 (visitor portraits, 6)
- **Used in:** `manage-overview.html` visitor banner and 访客 card, `island.html` visitor chip.
- **Export:** 64×64 @1x, 128×128 @2x.
- **Transparent:** yes. **Slicing:** one file each.
- **Note:** the visitor names were not found in the inventory; take them from the visitor data before generating.
- **Prompt:** A head-and-shoulders portrait of a small woodland visitor animal `<visitor>`, friendly expression, holding a tiny basket, framed for a round avatar. Isolated on flat magenta #ff00ff.

## P-GDN-15 待开垦田 (unbuilt plot)
- **Used in:** `manage-planting.html` expansion card (第 3 块生产田), and the island's locked plot if shown.
- **Export:** 112×56 @1x, 224×112 @2x.
- **Transparent:** yes. **Slicing:** none.
- **Prompt:** An unworked patch of wild grass and a few small rocks marked out with four little wooden stakes and twine, ready to be dug into a garden bed. Isolated on flat magenta #ff00ff.

## P-GDN-16 生产设施图标 (production facility icons)
- **Used in:** `manage-planting.html` 生产设施 cards.
- **Export:** 48×48 @1x, 96×96 @2x per facility.
- **Transparent:** yes. **Slicing:** one file each.
- **Note:** facility names were not read; use the facility list in `s6_manage_pages.gd` around line 580.
- **Prompt:** A small icon of a courtyard production facility `<name>` (for example a compost bin, a rain barrel, a seed shelf), chunky and readable at small size. Isolated on flat magenta #ff00ff.

---

## P-FOOD-01..03 作物图标 (crop icons: 叶菜 / 萝卜 / 毛豆)
- **Used in:** `manage-storage.html` stock strip and 仓库 grid (50×44), the planting seed dropdowns, the pet quick bar.
- **Export:** 50×44 @1x, 100×88 @2x each.
- **Transparent:** yes. **Slicing:** one file each.
- **Prompt:** A single harvested `<crop>` — a bunch of crisp leafy greens / a plump pink-red radish with leaves / a cluster of three green edamame pods — as a chunky game item icon. Isolated on flat magenta #ff00ff.

## P-FOOD-04..07 料理 (dishes: 叶叶卷 / 萝卜小包 / 豆豆饼 / 小院拼盘)
- **Used in:** `manage-storage.html` recipe cards, companion feeding, 口味记录.
- **Export:** 64×56 @1x, 128×112 @2x each.
- **Transparent:** yes. **Slicing:** one file each.
- **Prompt:** A cute home-cooked dish on a small round plate: leafy green rolls tied with a chive / a steamed bun with a radish leaf on top / two golden edamame pancakes / a little platter with greens, radish slices and edamame. Isolated on flat magenta #ff00ff.

## P-FOOD-08 免费点心 (free snack)
- **Used in:** `pet-window.html` quick bar button 1 ("免费点心 · 拖给伙伴").
- **Export:** 32×32 @1x, 64×64 @2x (3x pet scale: 96×96).
- **Transparent:** yes.
- **Prompt:** A small round cookie with a heart-shaped jam centre, as a game item icon. Isolated on flat magenta #ff00ff.

## P-FOOD-09 种子袋 (seed pouches: 萝卜种子 / 叶菜种子 / 毛豆种子)
- **Used in:** the planting seed dropdown, the empty plot (P-GDN-02), and shop scene variants.
- **Export:** 48×48 @1x, 96×96 @2x each.
- **Transparent:** yes.
- **Prompt:** A tiny tied cloth seed pouch with a picture patch of a `<crop>` sewn on the front, a few seeds spilling out. Isolated on flat magenta #ff00ff.
