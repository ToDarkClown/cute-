# 萝卜游乐园 (arcade) art prompts

These are the art slots in `04-screens/arcade/*.html`, except the pinball table, which has its own file (`pinball.md`). Each slot is tagged `ART <id>` in the mockups.

All sizes are logical pixels:
- **@1x** is the size on the canvas named in each section: lobby 1280×720, small cabinets 480×400, sky 400×610, fruit machine 760×590, slot machine 760×720, card pack 1280×720.
- **@2x** is the texture you ship. Mini-game windows scale up to ×2.5, so backgrounds can also ship an ×2.5 copy if you want them sharp at the largest scale.

Godot draws every word and number: names, scores, prices, odds and keycap labels. Panels, buttons, chips and toolbars come from the shared UI kit (`02-ui-kit`, 9-slice). The art never contains text.

## Shared style line ({shared style} below)

> cozy hand-painted pastoral storybook illustration, warm cream paper, soft gouache texture with visible brush grain, light from the top-left, warm brown outlines (never black), low-saturation leaf greens, clay oranges and wheat yellows, gentle rim light, no text, no letters, no numbers, no UI, no watermark

## Sprites

Every sprite id below uses the keying pipeline (`tools/build_seed_art_v2.py`):
- Generate on a flat magenta `#ff00ff`, 1024 px source.
- Centre the subject with an 8% margin.
- Key with `min(R,B)-G`.
- Slice the frames, then downscale to @2x and @1x.

Append this to every sprite prompt:

> single object, centred, isolated on a flat pure magenta (#ff00ff) background, no cast shadow on the background, no magenta inside the object

**Frame sheets.** For multi-frame sprites, generate one frame per call with the same seed and reference image, then assemble the sheet in a row. Glow, blinking, shake, score pop-ups and particle trails stay in code (modulate, tween, `GPUParticles2D`).

**Characters.** They already exist as P-CHR (guardians) and P-ENM (visitors) in `main.md`. Use those portraits as image references so card art and cameo poses stay on-model.

---

## Lobby · 萝卜游乐园大厅 (`lobby.html`, 1280×720)

### P-ARC-01 · 游乐园天空背景
- **Used in:** lobby backdrop behind everything; also shows through the header.
- **Size:** 1280×720 @1x / 2560×1440 @2x.
- **Transparency and slicing:** opaque, no slicing.
- **Composition:**
  - The top 70 px holds the header strip, so keep it simple: sky and a few clouds.
  - Distant hills and fair tents sit around y 40–200, behind the featured cards.
  - The lower half is mostly covered by tiles, so keep it a calm, low-contrast meadow.
- **Prompt:**
  > wide pastoral fairground backdrop for a cozy game lobby, soft morning sky with a few round clouds, gentle rolling hills far away, small striped festival tents, a wooden ferris wheel and bunting poles in the distance, calm meadow foreground with low contrast, plenty of quiet space, {shared style}

### P-ARC-02 · 挂牌招牌
- **Used in:** the hanging title sign (萝卜游乐园 / 守住萝卜田 · 田园集市). Godot draws the text.
- **Size:** 256×72 @1x / 512×144 @2x. Hanging ropes add 18 px above the board.
- **Transparency and slicing:** transparent. 9-slice horizontally (left and right margins 40, top 26, bottom 16) so the board fits longer titles.
- **Prompt:**
  > a wide wooden hanging shop sign on two short ropes, warm honey planks with a carved border, a tiny radish and two leaves carved into the left end, blank face for text, {shared style}, [sprite suffix]

### P-ARC-03 · 彩旗串
- **Used in:** the divider above 更多游乐项目 (strip 1042×36 at (212,372)).
- **Size:** one 260×36 segment @1x / 520×72 @2x.
- **Transparency and slicing:** transparent. Tiles horizontally; the string must meet the segment edges at the same height (y 4).
- **Prompt:**
  > a sagging string of small triangular cloth bunting flags in coral, butter yellow, leaf green, sea-glass blue and peach, soft fabric texture, stitched edges, seamless left-right repeat, {shared style}, [sprite suffix]

### P-ARC-04 · 未解锁封面罩
- **Used in:** locked game tiles (摇杆老虎机 in the mockup), drawn over the cover art.
- **Size:** 400×142 @1x / 800×284 @2x.
- **Transparency and slicing:** transparent. The centre stays mostly see-through. Godot also desaturates the cover underneath.
- **Prompt:**
  > a thin wooden lattice gate overlay with a small brass padlock hanging on a ribbon at the upper right, soft vines on the corners, mostly empty transparent middle, {shared style}, [sprite suffix]

### P-ARC-05 · 游乐园伙伴姿态
- **Used in:**
  - peek: 76 px, behind the hero card's top edge at (528,24)
  - greeter: 80 px, on the divider at (540,300)
- **Size:** 2 frames of 96×96 @1x / 192×192 @2x.
- **Transparency and slicing:** transparent. Frames: peek (only the head and paws show over an edge) and greeter (waving, holding a tiny ticket).
- **Composition:** reuse the active companion's portrait as the reference (P-CHR). One sheet per companion.
- **Prompt:**
  > [companion description], chibi pose [peeking over a ledge with both paws on the edge | waving hello holding a small paper ticket], big friendly eyes, soft blush, {shared style}, [sprite suffix]

### P-ARC-11..19 · 游戏封面
- **Used in:**
  - hero 620×294 (P-ARC-11)
  - side cards 396×141, art starts at x 204 (P-ARC-12, P-ARC-13)
  - grid tiles 400×142 (P-ARC-14..19)
- **Sizes @1x / @2x:**
  - P-ARC-11: 620×294 / 1240×588
  - P-ARC-12 and 13: 396×141 / 792×282
  - P-ARC-14..19: 400×142 / 800×284
- **Transparency and slicing:** opaque, no slicing. Corners are clipped by the card.
- **Composition:**
  - Hero and side cards: Godot draws a dark gradient over the left 35–60% for the title. Put the subject in the right half.
  - Grid tiles: the name plate covers the bottom 58 px. Keep the subject in the upper-right area.
- **Base prompt:**
  > cover illustration for a cozy fairground mini-game, [subject], subject placed in the right half, calm darker left side for a title, soft vignette, rich but low-saturation colour, {shared style}

| id | 中文名 | accent (a / b) | [subject] |
|---|---|---|---|
| P-ARC-11 | 泡泡龙封面 | #4ea3b8 / #0f3d4c | a little radish cannon shooting glossy crystal bubbles toward a cluster of pastel bubbles hanging from a leafy vine, under-pond teal light |
| P-ARC-12 | 跑灯水果机封面 | #3f8b68 / #12382a | a ring of warm glowing bulbs around a wooden fruit-lamp board at dusk, a few lit fruit icons |
| P-ARC-13 | 萝卜空战封面 | #86c3e6 / #2a5f7e | a tiny radish-shaped propeller plane flying between puffy clouds over patchwork fields |
| P-ARC-14 | 摇杆老虎机封面 | #c08a52 / #3a1c18 | a wooden slot cabinet under a striped awning, three reels showing a radish, a bell and a star, a red-ball lever |
| P-ARC-15 | 萝卜卡包封面 | #a98ad6 / #33234a | a fan of four collectible cards bursting from a torn foil pack with soft sparkles, woodland vault at night |
| P-ARC-16 | 接种子封面 | #9dc45f / #2b431f | red and green seeds raining from an orchard tree into a woven basket |
| P-ARC-17 | 连珠小径封面 | #7fae7a / #213a2a | a winding garden path carrying a chain of coloured marbles toward a hollow tree stump |
| P-ARC-18 | 弹球消砖封面 | #e08a4e / #4a2415 | rows of vegetable bricks on green felt, a wooden paddle and a bouncing ball |
| P-ARC-19 | 花园弹珠台封面 | #63b3a6 / #1d3f3c | a top view of the garden pinball table with three flower bumpers, a little windmill and carrot flippers |

---

## 丰收果园 · 接种子 (`seed.html`, 480×400)

The P-SEED art is **approved and already in the game**. Do not repaint it. Only check that outlines and palette match the shared style. Re-key it if needed.

| id | 中文名 | @1x / @2x | Transparent | Frames | Notes |
|---|---|---|---|---|---|
| P-SEED-01 | 丰收果园背景 | 480×400 / 960×800 | no | 1 | sky, tree row, grass; the bottom 50 px sits under the HUD panel |
| P-SEED-02 | 红色种子 | 24×28 / 48×56 | yes | 1 | left click picks red |
| P-SEED-03 | 绿色种子 | 24×28 / 48×56 | yes | 1 | |
| P-SEED-04 | 金色种子 | 24×28 / 48×56 | yes | 1 | glow is code |
| P-SEED-05 | 草编篮子 | 72×44 / 144×88 | yes | 2: empty, full | anchor bottom-centre |

If a source is ever lost, regenerate it with:

> [a plump red seed | a plump green seed | a shiny golden seed | a small woven straw basket with a cloth lining], {shared style}, [sprite suffix]

---

## 田园泡泡龙 (`bubble.html`, 480×400)

### P-BUB-01 · 场地底图
- **Used in:** the play field recess (404×262 at (38,52)).
- **Size:** 404×262 @1x / 808×524 @2x.
- **Transparency and slicing:** opaque.
- **Composition:** calm sky-and-pond garden scene. The top 26 px sits under the vine (P-BUB-04). The bubble grid covers the upper 60%, and the 警戒线 (code) runs near y 230. Keep it low-contrast so five bubble colours read clearly.
- **Prompt:**
  > a soft pastel garden pond scene seen from the front, pale sky fading into water reeds, lily pads near the bottom edge, very low contrast, quiet open middle, {shared style}

### P-BUB-02 · 泡泡
- **Used in:** grid bubbles; cells are 23 px wide, rows 20 px apart.
- **Size:** 24×24 @1x / 48×48 @2x.
- **Transparency and slicing:** transparent. 10 frames:
  - 5 colours: coral red, leaf green, sea-glass blue, butter yellow, lilac
  - each colour with a matching 12×12 colour-blind glyph for the 色弱符号 setting: radish, leaf, droplet, star, flower
- **Prompt:**
  > a round glossy crystal bubble in [colour], soft inner highlight at the top-left, thin warm brown outline, {shared style}, [sprite suffix]

### P-BUB-03 · 萝卜发射器
- **Used in:** the launcher at the bottom centre (around (240,330)). Code rotates the barrel to aim.
- **Size:**
  - base: 64×40 @1x / 128×80 @2x
  - barrel: 22×46 @1x / 44×92 @2x, pivot at the bottom-centre
- **Transparency and slicing:** transparent, 2 parts.
- **Prompt:**
  > a small wooden bubble launcher shaped like a radish, leafy tuft on the back, short brass barrel, {shared style}, [sprite suffix]

### P-BUB-04 · 顶部藤蔓
- **Used in:** the ceiling bar the bubbles hang from. It moves down when the field presses down (下压).
- **Size:** 128×18 @1x / 256×36 @2x.
- **Transparency and slicing:** transparent. Tiles horizontally.
- **Prompt:**
  > a horizontal twisted green vine with small peach blossoms at regular intervals, seamless left-right repeat, {shared style}, [sprite suffix]

### P-BUB-05 · 泡泡破裂
- **Used in:** matched and dropped bubbles.
- **Size:** 4 frames of 40×40 @1x / 80×80 @2x.
- **Transparency and slicing:** transparent. Generate it white so code can tint it per colour.
- **Prompt:**
  > a soft bubble pop burst, ring of tiny droplets and sparkles, [frame: forming | bursting | spreading | fading], pale white so it can be tinted, {shared style}, [sprite suffix]

### P-BUB-06 · 浅木机框
- **Used in:** the cabinet frame around the whole window, behind the header text and toolbar.
- **Size:** 480×400 @1x / 960×800 @2x.
- **Transparency and slicing:** transparent hole where the recess is (38,52,404,262), cut with the same 12 px corner radius. Window corners are rounded.
- **Prompt:**
  > a light honey-wood arcade cabinet front, smooth planks, rounded rim, small carved leaves at the corners, empty rectangular recess in the middle, flat front view, {shared style}

---

## 连珠小径 (`marble.html`, 480×400)

### P-MAR-01 · 花园小径底图
- **Used in:** the field (454×283 at (13,56)).
- **Size:** 454×283 @1x / 908×566 @2x.
- **Transparency and slicing:** opaque.
- **Composition:** the bead track is the game's path. The mockup uses `M13 84C150 58 400 54 438 128S420 318 260 318S48 300 52 214S130 112 236 116S372 160 344 224S240 262 196 222`, which is field-local, so replace it with the real path curve from the game before painting.
  - Paint a pebble groove about 20 px wide along it.
  - The tree hole (P-MAR-03) sits at the inner end; the shooter sits in the middle.
  - Export a debug image with the curve stroked on top to check alignment.
- **Prompt:**
  > top-down view of a meadow garden with a winding sunken pebble path spiralling inward, mossy edges, clover and tiny flowers between the loops, open clearing in the centre, {shared style}

### P-MAR-02 · 珠子
- **Used in:** beads on the chain and the shooter's loaded bead. They are spaced 17.2 px along the path.
- **Size:** 18×18 @1x / 36×36 @2x.
- **Transparency and slicing:** transparent. 4 frames: coral, sea-glass blue, butter yellow, leaf green.
- **Prompt:**
  > a glossy painted wooden marble in [colour], bright highlight at the top-left, thin brown outline, {shared style}, [sprite suffix]

### P-MAR-03 · 树洞终点
- **Used in:** the end of the path. Beads that reach it lose the round.
- **Size:** 52×52 @1x / 104×104 @2x.
- **Transparency and slicing:** transparent. 2 frames: idle, danger (glowing eyes inside the hole).
- **Prompt:**
  > a mossy tree stump with a round dark hollow, [frame: calm | two small glowing eyes inside the hollow], {shared style}, [sprite suffix]

### P-MAR-04 · 萝卜发射器
- **Used in:** the centre shooter. Code rotates it around its centre toward the mouse.
- **Size:** 48×48 @1x / 96×96 @2x.
- **Transparency and slicing:** transparent, 1 frame. It points up (0°).
- **Prompt:**
  > top-down view of a round radish-shaped marble shooter, green leafy tuft as the tail, little wooden nozzle pointing up, {shared style}, [sprite suffix]

### P-MAR-05 · 连锁消除
- **Used in:** chains of three or more cleared.
- **Size:** 4 frames of 36×36 @1x / 72×72 @2x.
- **Transparency and slicing:** transparent, white so code can tint it.
- **Prompt:**
  > a small sparkle burst with leaf-shaped particles, [frame: spark | burst | scatter | fade], pale white for tinting, {shared style}, [sprite suffix]

---

## 田园弹球 · 消砖 (`breakout.html`, 480×400)

### P-BRK-01 · 菜园毛毡场地
- **Used in:** the felt (436×268 at (22,69)).
- **Size:** 436×268 @1x / 872×536 @2x.
- **Transparency and slicing:** opaque.
- **Prompt:**
  > top-down view of soft green billiard felt with a faint garden-bed pattern of furrows, subtle stitched border, gentle vignette, very low contrast, {shared style}

### P-BRK-02 · 菜砖
- **Used in:** 10 × 5 brick grid (38×18 bricks, 4 px gap).
- **Size:** 38×18 @1x / 76×36 @2x.
- **Transparency and slicing:** transparent. 5 kinds × 2 frames (intact, cracked):
  - radish, on peach clay
  - leaf, on honey wood
  - seed, on pale green
  - coin, on wheat
  - heart, on rose
- **Prompt:**
  > a small rounded clay garden tile in [colour] with a raised [radish | leaf | seed | coin | heart] emblem, [frame: intact | cracked], {shared style}, [sprite suffix]

### P-BRK-03 · 木挡板
- **Used in:** the paddle. Power-ups change its width.
- **Size:** 72×14 @1x / 144×28 @2x.
- **Transparency and slicing:** transparent. 3-slice horizontally (caps 12 px), stretch the middle.
- **Prompt:**
  > a short rounded wooden paddle bar with brass end caps and a thin leaf inlay, side view, {shared style}, [sprite suffix]

### P-BRK-04 · 弹球
- **Used in:** the ball.
- **Size:** 12×12 @1x / 24×24 @2x.
- **Transparency and slicing:** transparent, 1 frame.
- **Prompt:**
  > a small cream wooden ball with a tiny radish leaf painted on it, {shared style}, [sprite suffix]

### P-BRK-05 · 道具胶囊
- **Used in:** falling power-ups.
- **Size:** 28×14 @1x / 56×28 @2x.
- **Transparency and slicing:** transparent. 4 frames:
  - wide (paddle grows)
  - multi (extra balls)
  - slow (slower ball)
  - life (extra life)
- **Prompt:**
  > a small seed-pod capsule with a [two arrows | three dots | snail | heart] symbol, [colour], {shared style}, [sprite suffix]

### P-BRK-06 · 胡桃木外壳
- **Used in:** the walnut shell with brass bevel and side rails around the felt.
- **Size:** 480×400 @1x / 960×800 @2x.
- **Transparency and slicing:** transparent hole for the felt (22,69,436,268), 6 px radius.
- **Prompt:**
  > a dark walnut wood tabletop arcade frame with a polished brass bevel around a rectangular opening, rounded outer corners, flat front view, {shared style}

---

## 萝卜空战 (`sky.html`, 400×610)

### P-SKY-01 · 田园航线天空
- **Used in:** the scrolling playfield (400×540 at (0,70)).
- **Size:** 400×540 @1x / 800×1080 @2x.
- **Transparency and slicing:** opaque. Tiles vertically: the top and bottom edges must join seamlessly. Ship the clouds as a separate transparent layer (same size) so they can scroll faster for parallax.
- **Prompt:**
  > top-down view high above patchwork farm fields, small hedges, streams and red-roofed barns, soft sky haze, seamless vertical repeat, {shared style}
- **Cloud layer:** the same prompt with "only a few soft white clouds" plus the sprite suffix.

### P-SKY-02 · 萝卜战机
- **Used in:** the player plane.
- **Size:** 40×44 @1x / 80×88 @2x.
- **Transparency and slicing:** transparent. 3 frames: level, bank left, bank right. The propeller blur is code.
- **Prompt:**
  > top-down view of a tiny radish-shaped propeller plane, leafy tail fins, cream wings, [frame: level | banking left | banking right], {shared style}, [sprite suffix]

### P-SKY-03 · 敌机
- **Used in:** regular enemies.
- **Size:** 32×32 @1x / 64×64 @2x.
- **Transparency and slicing:** transparent. 3 kinds × 2 wing frames:
  - beetle flyer
  - crow glider
  - dandelion drone
- **Prompt:**
  > top-down view of a cute harmless [beetle with tiny propeller | small crow with goggles | dandelion-seed drone], [frame: wings up | wings down], never scary, {shared style}, [sprite suffix]

### P-SKY-04 · 航线首领
- **Used in:** the boss at the top of the field.
- **Size:** 120×80 @1x / 240×160 @2x.
- **Transparency and slicing:** transparent. 2 frames: normal, damaged (patched, smoking).
- **Prompt:**
  > top-down view of a chubby airship shaped like a walnut with leaf sails and a grumpy face, [frame: intact | patched and puffing smoke], {shared style}, [sprite suffix]

### P-SKY-05 · 子弹
- **Used in:**
  - player seed shot, 6×12
  - enemy pellet, 8×8
  - 脉冲 ring, 64×64
- **Size:** the sizes above are @1x; @2x is double.
- **Transparency and slicing:** transparent, 3 frames in one sheet.
- **Prompt:**
  > [a glowing seed shot | a round berry pellet | a soft green pulse ring], {shared style}, [sprite suffix]

### P-SKY-06 · 爆炸烟团
- **Used in:** enemy and boss hits.
- **Size:** 4 frames of 48×48 @1x / 96×96 @2x.
- **Transparency and slicing:** transparent.
- **Prompt:**
  > a cute cartoon puff of smoke with a few leaves and sparks, [frame: flash | puff | spread | fade], {shared style}, [sprite suffix]

---

## 跑灯水果机 (`fruit.html`, 760×590)

The game already has `s5_fruit_kit` slices. P-FRT **restyles** them at the same sizes and slicing. Keep the file names so the scene does not change.

| id | 中文名 | @1x / @2x | Transparent | Slicing / frames | Notes |
|---|---|---|---|---|---|
| P-FRT-01 | 灯盘中央底图 | 400×200 / 800×400 | no | none | centre of the lamp board; RESULT and plates draw on top |
| P-FRT-02 | 灯格 | 78×38 / 156×76 | yes | 9-slice 10 px; 3 frames: off, lit, chosen | 24 cells around the centre |
| P-FRT-03 | 灯格图标 ×8 | 22×22 / 44×44 | yes | 8 frames | radish, leaf, bell, star, coin, heart, seed, water drop |
| P-FRT-04 | 押注键 | 66×88 / 132×176 | yes | 3 frames: idle, pressed, lit | the dial window and guardian cameo are separate (dial = UI kit, cameo = P-CHR portrait at 36 px) |

Prompts:
- **P-FRT-01:**
  > dark green felt panel with a faint gold filigree border and a soft spotlight in the middle, {shared style}
- **P-FRT-02:**
  > a small rounded glass lamp tile set in brass, [frame: unlit dim cream | warmly lit | brightly lit with a gold rim], front view, {shared style}, [sprite suffix]
- **P-FRT-03:**
  > a small flat [radish | leaf | brass bell | star | gold coin | heart | seed | water drop] icon, bold readable silhouette, {shared style}, [sprite suffix]
- **P-FRT-04:**
  > a chunky ivory arcade push key with a brass bezel, [frame: raised | pressed down | glowing gold], front view, {shared style}, [sprite suffix]

---

## 摇杆老虎机 (`slots.html`, 760×720)

### P-SLT-01 · 遮阳棚与招牌
- **Used in:** the top of the machine: striped awning and the wooden sign for 田园 · 摇杆老虎机 (Godot draws the text).
- **Size:** 760×150 @1x / 1520×300 @2x.
- **Transparency and slicing:** transparent below the scalloped edge. Leave the sign face blank.
- **Prompt:**
  > a scalloped striped market awning in cream and clay red over a carved wooden sign board with a blank face, small bulbs along the awning edge, front view, {shared style}, [sprite suffix]

### P-SLT-02 · 卷轴符号
- **Used in:** reel symbols (50×50 in 124×84 cells).
- **Size:** 50×50 @1x / 100×100 @2x.
- **Transparency and slicing:** transparent. 7 frames: radish, bell, star, leaf, coin, heart, seed. Match P-FRT-03 so both machines feel related.
- **Prompt:**
  > a glossy slot machine symbol of a [radish | brass bell | star | leaf | gold coin | heart | seed], thick soft outline, {shared style}, [sprite suffix]

### P-SLT-03 · 摇杆
- **Used in:** the lever on the right side of the machine.
- **Size:** 60×200 @1x / 120×400 @2x.
- **Transparency and slicing:** transparent. 3 frames: up, halfway, pulled. Pivot at the bottom bracket.
- **Prompt:**
  > a brass slot machine lever with a red wooden ball on top mounted in a small bracket, [frame: upright | tilted halfway | pulled down], side view, {shared style}, [sprite suffix]

### P-SLT-04 · 机身
- **Used in:** the machine face behind the reels, panels and plinth (738×518 at (11,172)).
- **Size:** 760×720 @1x / 1520×1440 @2x.
- **Transparency and slicing:** transparent. Leave holes for the reel glass (58,206,404,276) and the side panels. Text panels are UI kit.
- **Prompt:**
  > a warm wooden slot machine cabinet front with rounded edges, brass trims and a carved plinth, an empty rectangular window for reels, flat front view, {shared style}

---

## 萝卜卡包 (`card-pack.html`, `card-pack-reveal.html`, 1280×720)

The game shows card faces at 280×392. The mockup fan shows them at 0.72 scale.

### P-CARD-01..03 · 卡包
- **Used in:** the pack shelf (shown 197×279).
- **Size:** 280×392 @1x / 560×784 @2x.
- **Transparency and slicing:** transparent outside the pack. 2 frames: sealed, torn open (top strip peeled). The emblem medallion and name are drawn by Godot.
- **Prompt:**
  > a crinkled foil card pack with crimped top and bottom edges, [tier], an empty round medallion in the middle, [frame: sealed | top strip torn open], front view, {shared style}, [sprite suffix]
- **Tiers:**
  - P-CARD-01 普通: warm wheat and clay foil (#e8c08a / #a96d3e)
  - P-CARD-02 高级: sea-glass blue foil (#8fb6bf / #3f6670)
  - P-CARD-03 豪华: lilac foil with soft gold sparkles (#c3abe0 / #5e477f)

### P-CARD-04 · 卡背
- **Used in:** cards before they flip.
- **Size:** 280×392 @1x / 560×784 @2x.
- **Transparency and slicing:** transparent corners (16 px radius).
- **Prompt:**
  > a collectible card back, deep green cloth pattern with a gold radish crest in the middle and a thin gold border, {shared style}, [sprite suffix]

### P-CARD-05..09 · 稀有度卡框
- **Used in:** the frame around each face.
- **Size:** 280×392 @1x / 560×784 @2x.
- **Transparency and slicing:**
  - transparent window for the illustration (246×172 at (17,46))
  - name strip below; Godot draws the text, stars and role
- **Frames:**
  - P-CARD-05 1★ 普通: cream paper, plain brown edge
  - P-CARD-06 2★ 精良: leaf green
  - P-CARD-07 3★ 稀有: sea-glass blue
  - P-CARD-08 4★ 史诗: lilac
  - P-CARD-09 5★ 传说: gold, rainbow foil edge; the glow is code
- **Prompt:**
  > a collectible card frame, [rarity colour] painted border with small corner ornaments, empty window in the upper half and a blank name strip below, front view, {shared style}, [sprite suffix]

### P-CARD-10 · 林中宝库背景
- **Used in:** both card screens.
- **Size:** 1280×720 @1x / 2560×1440 @2x.
- **Transparency and slicing:** opaque.
- **Composition:** a warm lamp hangs at the top centre over a wooden shelf where the packs sit (y 150–430). Keep the bottom 160 px dark and calm for buttons.
- **Prompt:**
  > a cosy woodland treasure vault at night, a warm hanging lantern lighting a long wooden shelf, dark wood walls with roots and small jars, deep shadows at the edges, {shared style}

### P-CARD-11..18 · 守卫卡面
- **Used in:** card illustration window.
- **Size:** 246×172 @1x / 492×344 @2x.
- **Transparency and slicing:** opaque (clipped by the frame window).
- **Composition:** one per guardian, same order as P-CHR-01..08 in `main.md`. Use the P-CHR portrait as the reference.
- **Prompt:**
  > collectible card illustration of [guardian description], dynamic heroic but cute pose, simple garden background in [accent colour] tones, {shared style}

| id | 守卫 |
|---|---|
| P-CARD-11 | 大嘴守卫 |
| P-CARD-12 | 叶帽医师 |
| P-CARD-13 | 长颈哨兵 |
| P-CARD-14 | 雾团守护 |
| P-CARD-15 | 蘑菇投手 |
| P-CARD-16 | 铃铛团子 |
| P-CARD-17 | 篮球鸡 |
| P-CARD-18 | 萝卜猫 |

### P-CARD-21..27 · 来客卡面
- **Used in:** visitor card illustrations.
- **Size:** 246×172 @1x / 492×344 @2x.
- **Transparency and slicing:** opaque.
- **Composition:** use the P-ENM portraits as references. The mockup names 21 果壳投篮怪 (the shell-thrower, P-ENM-09).
- **Prompt:**
  > collectible card illustration of [visitor description], playful mischievous pose, soft garden background, never scary, {shared style}

| id | 来客 |
|---|---|
| P-CARD-21 | 果壳投篮怪 (P-ENM-09) |
| P-CARD-22 | 慢悠悠史莱姆 (P-ENM-01) |
| P-CARD-23 | 犰狳侦察员 (P-ENM-02) |
| P-CARD-24 | 硬壳史莱姆 (P-ENM-03) |
| P-CARD-25 | 花苞史莱姆 (P-ENM-04) |
| P-CARD-26 | 药篓蜗牛 (P-ENM-06) |
| P-CARD-27 | 掘地小鼹鼠 (P-ENM-07) |

---

## Open points
- **Card roster.** P-CARD-22..27 follow the visitor list in `main.md`. If the game's card table uses other visitors, keep the ids and swap the subjects.
- **Placeholder numbers.** Odds text, the 高级 and 豪华 pity progress, and the slot pay table in the mockups are placeholders. Godot fills them in from data.
- **Fruit machine.** P-FRT-02..04 must keep the existing `s5_fruit_kit` slice sizes. If those differ from the table above, the kit wins.
- **Overlaps resolved in the mockups, not in art:**
  - The breakout power bar is 146 px wide so it clears the toolbar.
  - In 萝卜空战 the pause button moves into the toolbar as its extra button.
