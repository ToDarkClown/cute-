# Desk pet, typing mode and 萝卜小铺: generation prompts

Screens:
- `04-screens/pet/*.html`
- `04-screens/garden/manage-shop.html`
- `04-screens/garden/shop-modal.html`

## Scale note
- **Pet.** The pet canvas is 236×200. `pet_scale` defaults to 1.0, "恢复默认大小" sets 2.0, and the slider runs up to 3.0. Ship pet sprites at @2x and @3x.
- **Typing.** The typing canvas is 268×282, and `typing_scale` follows the pet scale.

## Shared style line
Append this to every prompt:

> cozy hand-painted pastoral storybook illustration, warm cream paper, soft gouache texture, gentle light from the top-left, warm brown outlines (never black), low-saturation leaf greens and clay oranges, rounded friendly shapes, no text, no letters, no watermark

## Sprite rule
Generate each sprite at 1024 px on a flat solid magenta `#ff00ff` background, with no cast shadow on the background. Key it with `tools/build_seed_art_v2.py`, then downsample.

## Characters
- The 8 companions are 大嘴守卫, 叶帽医师, 长颈哨兵, 雾团守护, 蘑菇投手, 铃铛团子, 篮球鸡 and 萝卜猫.
- Their look must match the existing guardian art and fork A's `P-CHR-01..08` portraits.
- The bun placeholders in the mockups only mark position and tint.

---

## P-PET-01 桌宠精灵表 (desk-pet sprite sheets, 8 companions)
- **Used in.** `pet-window.html`, the island companion, the 试衣间 preview and the pet-menu header.
- **Export.**
  - Frame 128×128 @1x, 256×256 @2x, 384×384 @3x.
  - Feet at the bottom centre, 8 px above the frame edge.
- **Transparent.** Yes.
- **Slicing.** One strip per action. The `s6_pet_menu.gd` clip list names the actions:

| Action | Frames |
|---|---|
| 待机 idle | 4 |
| 小步 hop | 4 |
| 移动 walk | 6 |
| 庆祝 cheer | 6 |
| 陪玩 play | 6 |
| 摸摸 petted | 4 |
| 吃 eat | 4 |
| 睡觉 sleep | 2 |

- **Code, not art.** Cosmetics (hat, hair accessory, halo, outfit) are separate layered sprites aligned to the same frame (see P-SHOP-01). The status bubble and key bubbles are drawn in code.
- **Prompt (per companion, per action).** A sprite strip of `<companion>`, a small round chibi guardian, performing `<action>` across N evenly spaced frames, consistent size and baseline, side-facing 3/4 view, same character design as its portrait. Isolated on flat magenta #ff00ff.

## P-PET-02 桌面家具 (desk furniture, 9)
- **Used in.** `pet-furniture.html` row icons (34×34 shown), and the desktop furniture windows (`s6_desktop_furniture.gd:6`).
- **Export (@1x, in-world).**

| Item | Size |
|---|---|
| 软垫 | 105×49 |
| 食盆 | 43×34 |
| 盆栽 | 40×52 |
| 小铃球 | 24×24 |
| 音乐盒 | 40×36 |
| 小床 | 110×56 |
| 玩具篮 | 52×44 |
| 茶桌 | 80×52 |
| 摇椅 | 70×70 |

  - Ship @2x and @3x.
  - Each item also gets a 34×34 menu icon, either downscaled or from a separate tight crop.
- **Transparent.** Yes.
- **Slicing.** One file each. The music box has an open-lid frame; the bowl has an empty frame and a filled frame.
- **Prompt.** A small piece of cosy desk-top pet furniture: `<item>` (a plump floor cushion / a ceramic food bowl with kibble / a potted plant / a jingle ball / a wooden music box / a tiny bed / a wicker toy basket / a low tea table with a teapot / a little rocking chair), 3/4 view, sized for a tiny pet. Isolated on flat magenta #ff00ff.

## P-PET-03 玩具 (toys, 6)
- **Used in.** The 玩具 quick-bar menu, the companions page 玩具 tab, and the shop 玩具 scope (70-high icons).
- **Toys.** 小铃球, 泡泡, 羽毛棒, 纸风车, 毛线球, 音乐盒.
- **Export.** 70×70 @1x, 140×140 @2x.
- **Transparent.** Yes.
- **Slicing.** One file each.
- **Prompt.** A single pet toy as a chunky item icon: `<toy>` (a jingle bell ball / a cluster of soap bubbles / a feather wand / a paper pinwheel / a ball of yarn / a wind-up music box). Isolated on flat magenta #ff00ff.

## P-PET-04 打字书桌 (typing desk: desk edge, keyboard, mouse)
- **Used in.** `typing-mode.html`, replacing the procedural desk in `s5_typing_view.gd`.
- **Layout.** Desk edge y=150; keyboard Rect2(71,156,116,34); mouse at (204,172); floor y=238.
- **Export.**
  - Desk 256×88 @1x.
  - Keyboard 116×34.
  - Mouse 18×24.
  - Ship @2x and @3x.
- **Transparent.** Yes.
- **Slicing.** Three separate pieces.
- **Key highlights stay in code.** Key flashes come from the key grid (7.1×5.5 units from (76,159)), so keep the keycaps evenly spaced and flat-lit.
- **Prompt.** A warm wooden desk-top edge seen from the front at a slight top-down angle, a small cream mechanical keyboard with evenly spaced round keycaps, and a cream computer mouse, all in matching storybook style, as three separate objects. Isolated on flat magenta #ff00ff.

## P-PET-05 打字猫 (typing companion behind the desk)
- **Used in.** `typing-mode.html`. This replaces the procedural cat (fur f3a464, outline 633720) whose paws strike keys.
- **Export.** Body frame 140×120 @1x, plus paw sprites 18×13. Ship @2x and @3x.
- **Frames.**

| Clip | Frames |
|---|---|
| idle | 2 |
| left-paw strike | 2 |
| right-paw strike | 2 |
| drowsy | 2 (after 21 s) |
| asleep | 2 (after 26 s) |

- **Transparent.** Yes.
- **Slicing.** Horizontal strips, with paws as separate sprites for code placement.
- **Roster.** `typing_companions` JSON defines more typing companions: claude (default), fog and deepseek. Make the same set for each.
- **Prompt.** An orange tabby-coloured round cat companion seen from the front, sitting behind a desk edge with only its upper body visible, paws raised to type, `<pose>`. Isolated on flat magenta #ff00ff.

---

## P-SHOP-01 装扮缩略图 (cosmetic thumbnails)
- **Used in.** Product tiles in `manage-shop.html`, `shop-modal.html` and `pet-outfit.html` (58×58 preview).
- **Categories.** 帽子 / 发饰 / 光环 / 配色 / 服装 for 守卫 and 怪物 targets.
- **Export.**
  - Thumbnail 100×96 @1x, 200×192 @2x.
  - The matching wearable layer is aligned to the P-PET-01 frame (128×128 per frame).
- **Transparent.** Yes.
- **Slicing.** One file per cosmetic, plus its wearable layer.
- **Note.** The cosmetic catalogue and prices were not read, so the names in the mockups (草帽, 小花冠, 萤火光环…) are samples.
- **Prompt (thumbnail).** `<target character>` wearing `<cosmetic>`, head and shoulders, centred, clean readable silhouette for a shop tile. Isolated on flat magenta #ff00ff.
- **Prompt (wearable layer).** Only the `<cosmetic>` item, drawn to fit on top of `<target character>`'s idle frame 1, same scale and angle, nothing else. Isolated on flat magenta #ff00ff.

## P-SHOP-02 试衣台背景 (fitting-room preview backdrop)
- **Used in.** The 试衣间 preview in `manage-shop.html` (196×175) and `shop-modal.html` (310 dock, 280-high preview).
- **Export.** 280×280 @1x, 560×560 @2x. It is cropped (cover) into the smaller embedded preview.
- **Transparent.** No.
- **Slicing.** None.
- **Prompt.** A soft, simple stage backdrop for trying on outfits: a small round wooden platform on a meadow-green painted backdrop with a hanging fabric curtain edge at the top, gentle vignette, the centre left clear for a character.

## P-SHOP-03 场景装扮缩略图 (scene-object cosmetic thumbnails)
- **Used in.** The 场景装扮 scope tiles; the 试衣间 variant dropdown (萝卜种子 / 叶菜种子 / 毛豆种子, 完好 / 受损 / 损坏).
- **Export.** 100×96 @1x, 200×192 @2x per object per variant.
- **Transparent.** Yes.
- **Slicing.** One file per variant.
- **Prompt.** The battlefield scene object `<object>` in its `<variant>` state (intact / slightly damaged / broken), drawn with the cosmetic `<skin>` applied, as a shop thumbnail. Isolated on flat magenta #ff00ff.
