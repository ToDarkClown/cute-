# 花园弹珠台 (play_pinball): art pieces and prompts

This is the screen that looks crude today. The fix is to replace the code-drawn table with painted art. The physics stays exactly as it is.

- **Target look:** `04-screens/arcade/pinball.png`.
- **Layer breakdown:** `04-screens/arcade/pinball-layers.png`.
- **Collision guide to paint over:** `05-asset-specs/pinball-layout-guide.png`. It is 480×400 logical, rendered at 1200×1000.

Every number below comes from `game/scripts/garden_guard/s5_pinball_layout.gd` and `s5_pinball_cabinet.gd`. The source is copied verbatim into `04-screens/arcade/pinball-geo.js`. **Nothing may move:** walls, slings, flipper pivots, bumpers, lamps, targets, bridge and lane stay where they are.

## Rules for the whole table

- **Logical canvas.** 480×400. Bake sizes are 480×400, 720×600, 960×800 and 1200×1000 (×1, ×1.5, ×2, ×2.5). Load the size that matches the window scale and draw it at logical size. Sprites follow the same scales.
- **Draw order.**
  1. Background bake (P-PIN-02 cabinet, then P-PIN-01 playfield).
  2. Seed lamps and cave.
  3. Water wheel and windmill.
  4. Flowers and slings.
  5. Ball, while it is under the bridge.
  6. Bridge (P-PIN-11).
  7. Ball, while it is on the bridge.
  8. Flippers.
  9. Cabinet panels and HUD text.
- **Text.** Every word and number is drawn by Godot: score, missions and keycap labels. The art never contains text.
- **Painted vs code.** The ball trail, glow pulses, score pop-ups and lamp blinking stay in code (modulate and tween). Paint only the static states listed as frames.
- **Acceptance.** Overlay each bake on `pinball-layout-guide.png` at the same scale. Painted wall edges must sit on the WALLS segments; a visible error of 1 logical pixel is allowed. Sprite centres must sit on their anchors.

## Shared style prompt (prefix every prompt with this)

> cozy hand-painted pastoral storybook illustration, warm cream paper texture, soft gouache with visible brush texture, light from the top-left, warm brown outlines (never black), low-saturation leaf greens, clay oranges and wheat yellows, gentle and tidy shapes, no text, no letters, no numbers, no logo

**Sprites.** Append this:

> single object, centred, isolated on a flat pure magenta #ff00ff background, no cast shadow on the background, no magenta inside the object, 1024×1024

Key them with the existing `tools/build_seed_art_v2.py` pipeline (magenta source, 1024 px, `min(R,B)-G` key), then downscale to the sizes below.

## Pieces

| id | 中文名 | Kind | @1x (logical) | @2x | Transparent | Frames / slicing | Anchor (480×400 coords) |
|---|---|---|---|---|---|---|---|
| P-PIN-01 | 花园台面底图 | background bake | 284×289 (FIELD 94,55) | 568×578 | no | none; also ×1.5 / ×2.5 | top-left (94,55) |
| P-PIN-02 | 胡桃木机柜外壳 | background bake | 480×400 | 960×800 | rounded corners only | none; windows and panels left empty | (0,0) |
| P-PIN-03 | 杏桃花弹跳器 | sprite | 34×34 | 68×68 | yes | 2: idle, hit (petals open, brighter) | FLOWERS[0] (184,139) |
| P-PIN-04 | 紫藤花弹跳器 | sprite | 34×34 | 68×68 | yes | 2: idle, hit | FLOWERS[1] (263,145) |
| P-PIN-05 | 金盏花弹跳器 | sprite | 34×34 | 68×68 | yes | 2: idle, hit | FLOWERS[2] (222,191) |
| P-PIN-06 | 种灯 | sprite | 16×16 | 32×32 | yes | 2: off, on (plus a separate 28×28 soft glow) | SEEDS[0..3] |
| P-PIN-07 | 萝卜菜靶 | sprite | 16×24 | 32×48 | yes | 2: standing, knocked down | CROPS[0..2], bottom-centre at y+8 |
| P-PIN-08 | 风车叶轮 | sprite | 36×36 | 72×72 | yes | 1; code rotates it | WIND (222,118) |
| P-PIN-09 | 水车 | sprite | 30×30 | 60×60 | yes | 1; code rotates it | WATER (135,157) |
| P-PIN-10 | 山洞 | sprite | 32×28 | 64×56 | yes | 2: idle, eyes glowing (ball captured) | CAVE (290,205) |
| P-PIN-11 | 木栈桥 | overlay sprite | 206×132 | 412×264 | yes | 1 | top-left (109,87), covers the BRIDGE polyline ±7 |
| P-PIN-12 | 叶片弹弓 | sprite | 48×58 | 96×116 | yes | 2: idle, kick (rubber flash); right one is mirrored | SLINGS[0] centroid (130,248); SLINGS[1] mirrored (315,249) |
| P-PIN-13 | 胡萝卜挡板 | sprite | 72×24 | 144×48 | yes | 1; code rotates; right one is mirrored | pivot at texture (10,12) → PIVOTS (157,306) / (289,306) |
| P-PIN-14 | 弹珠 | sprite | 12×12 | 24×24 | yes | 1 (+ 14×8 soft shadow) | ball centre, r 5.8 |
| P-PIN-15 | 发射杆 | sprite | 18×28 | 36×56 | yes | 4: compression 0 / 33 / 66 / 100 % | SHOOTER (359,322), top-centre |
| P-PIN-16 | 任务奖章图标 | icon set | 52×52 ×6 | 104×104 | yes | 6: 播种, 灌溉, 开花, 丰收, 风车挑战, 轨道挑战 | left panel medallion (44,112) |
| P-PIN-17 | 发射道箭头灯 | sprite | 12×10 | 24×20 | yes | 2: off, on | lane inserts (359,250/230/210) |
| P-PIN-18 | 陪看伙伴 | sprite | 40×40 | 80×80 | yes | 2: idle, cheer | right panel bottom; reuse the current companion portrait if one exists |

### What goes into the background bake

**P-PIN-01 (FIELD 284×289)** holds:
- the trimmed hedge border outside the walls
- the mown lawn inside the play area, with faint stripes
- the round soil flower bed under the three bumpers
- the small pond and stream at the water wheel
- the grassy hill behind the cave
- stepping stones from the drain to the bed
- the soil apron and drain below the flippers
- veggie rows outside the inlanes
- the wooden shooter lane with its plank lines
- every WALLS segment painted as a low wooden fence with a cream top edge
- the wooden crop shelf (CROP_SHELF 169,59,104,29)
- the contact shadows of the windmill, flowers and cave

**P-PIN-02 (480×400)** holds:
- the walnut cabinet body with its rounded corners
- the dark backglass band (9,4,462,44)
- the wood bed frame around FIELD (82,44,302,308)
- the deck rail (4,352,472,44) and the recessed DECK_TRAY and KEY_TRAY
- empty brass-rimmed recesses where the enamel windows and paper side panels sit

The windows and side panels themselves come from the UI kit:
- `plate_enamel` for NAME_PLATE, SCORE_WINDOW, BALLS_WINDOW and MULT_WINDOW
- `panel_paper` for LEFT_PANEL and RIGHT_PANEL
- `keycap` for the deck keys

## Prompts

**P-PIN-01 花园台面底图.** Paint it over the layout guide as an image-to-image base.
> top-down view of a small cottage garden bed shaped like a pinball playfield, mown lawn inside a low wooden picket border, round tilled soil flower bed in the centre, small pond with a water channel on the left, little grassy hill with a burrow on the right, pale stepping stones leading down to a soil drain at the bottom, wooden shooter lane on the right edge, trimmed hedge with tiny blossoms around the outside, portrait 284:289, flat even lighting from top-left, no objects on the bed (flowers, wheels and targets are separate sprites)

**P-PIN-02 胡桃木机柜外壳.**
> front view of a small wooden tabletop pinball cabinet made of warm walnut with soft wood grain, rounded corners, a darker wooden header band at the top, a raised light wood frame around an empty central playfield opening, a wooden rail along the bottom with two recessed trays, small brass trims, empty recessed slots left blank for panels, 6:5 aspect, orthographic, no glass reflections

**P-PIN-03 / 04 / 05 花朵弹跳器.**
> top-down round garden flower bumper, six soft petals around a creamy domed centre with a thin cream rubber ring at the edge, [peach apricot blossom | lavender wisteria | golden marigold] colours

For the hit frame:
> same flower with petals slightly opened and brighter, small sparkle dots

**P-PIN-06 种灯.**
> tiny round glass garden lamp set into soil, seen from above, a seed shape inside

- Off frame: "cream glass, unlit".
- On frame: "glowing warm yellow".

**P-PIN-07 萝卜菜靶.**
> small round pink radish standing upright on a wooden stake target, three green leaves, front view

For the knocked-down frame:
> the same radish tipped flat into the soil, only leaves and the stake top showing

**P-PIN-08 风车叶轮.**
> top-down four-blade paper windmill rotor with cream sails and clay-orange spars, round clay hub, perfectly radially centred

**P-PIN-09 水车.**
> top-down small wooden water wheel with eight paddles and a brass axle cap, perfectly centred

**P-PIN-10 山洞.**
> small rabbit burrow in a grassy mound with an arch of pale stones, dark inside

For the glow frame:
> two tiny glowing yellow eyes inside

**P-PIN-11 木栈桥.**
> curved narrow wooden plank footbridge seen from above following an arch path, plank boards with nail dots, light rope rails, soft drop shadow kept inside the sprite

Generate it at 1024 wide, then mask it to the BRIDGE polyline from the guide, with a width of 14 logical px.

**P-PIN-12 叶片弹弓.**
> triangular garden slingshot bumper made of light wood with a green leaf rubber band stretched along its long inner edge, top-down

For the kick frame:
> the rubber band flashing pale green

**P-PIN-13 胡萝卜挡板.**
> horizontal carrot-shaped pinball flipper, thick rounded root end on the left with a green leaf tuft and a brass pivot screw, tapering rounded tip to the right, glossy clay-orange, 3:1 aspect

**P-PIN-14 弹珠.**
> small glossy pearl-white marble with a soft cool grey shade and a bright highlight at top-left

**P-PIN-15 发射杆.**
> small wooden plunger knob with a clay cap on a short steel spring, front view

Make four frames with the spring compressed by 0%, 33%, 66% and 100%.

**P-PIN-16 任务奖章图标.**
> round enamel medal badge with a brass rim, deep green enamel, a simple cream icon in the centre: [seed | water drop | flower | radish | windmill | wooden bridge]

Make one per mission: 播种, 灌溉, 开花, 丰收, 风车挑战, 轨道挑战.

**P-PIN-17 发射道箭头灯.**
> small triangular arrow lamp inlaid in wood pointing up

- Off frame: "cream glass".
- On frame: "warm yellow glow".

**P-PIN-18 陪看伙伴.** Reuse the companion portrait that is current in the game. Only add a small cheer pose if none exists.

## Codex checklist

1. Keep `s5_pinball_layout.gd` unchanged. Draw sprites at the anchors listed above. Pinball physics and the click rect `Rect2(90,54,300,294)` stay exactly as they are.
2. In `s5_pinball_cabinet.gd`, replace the procedural drawing with three things:
   - one TextureRect for the P-PIN-02 bake
   - one for the P-PIN-01 bake
   - the UI kit panels for the windows and side panels
3. In `s5_pinball_view.gd`, replace each `draw_*` piece with Sprite2D nodes or `draw_texture_rect` calls that use the sprite textures. Keep the existing state logic: lit seeds, crops down, flower hit timers, flipper angle and cave capture.
4. Draw the ball twice in the z order, below and above the bridge, depending on whether it is riding the bridge.
5. Delete the old procedural drawing code once the textures are in. Leave no dead code.
