# 丰收果园 / 接种子（play_pea）界面皮肤

- 文件：`png/@1x`、`png/@2x`，画框 `seed_frame` 另有 `png/@2.5x`。共 13 张。
- `manifest.json`：尺寸、pad、切边、放置坐标、锚点与替换的程序绘制；`sheet.png` 为一览图。
- 只换外壳与 HUD：插画背景、篮子、内衬布、种子、特效贴图都保持原样。
- 所有坐标都是 @1x 逻辑像素（480×400 窗口）。图里没有文字，文字仍由引擎绘制。
- 风格：细蜂蜜色原木画框 + 奶油纸 HUD；暖棕描边 `#5b3d27`、奶油内线、左上受光；装饰只有小花、小叶、萌芽、星光。

## 素材表

| 编号 | 文件 | @1x 尺寸 | 放置（可见框左上角）/ 锚点 | 替换的程序绘制（`s5_seed_view.gd` / `s5_seed_paint.gd`） |
|---|---|---|---|---|
| SEED-UI-01 | `seed_frame` | 480×400 | (0,0)；木条 7 px，开口 (7,7,466,386) r10 透明，外缘 r16；四角由叶绿相角盖住 | `game_frame()`：`_corner_crescents`、五层 `_frame_box`、内阴影条、外暗线、木纹线、拼接缝、`_sprig` |
| SEED-UI-02 | `seed_card_stage` | 136×44（可见 132×38），切边 16/16/16/18 | (10,8) | `_stage_card()` 的 `Paint.card` |
| | `seed_card_score` | 136×44（可见 132×38） | (338,8)；凹槽对准目标条 (392,38.5,66,3) | `_score_card()` 的 `Paint.card` + 目标条底色 |
| | `seed_timer_badge` / `_harvest` | 56×56 | 锚点 (28,27) = 中心 (240,29)；凹槽环对准进度弧 r19.6 | `_timer_dial()` 的阴影、底盘与外描边 |
| SEED-UI-03 | `seed_bar` | 462×53（可见 456×44） | (12,348)；含色块凹座、两条点线分隔（x 140 / 340）、能量藤 | `_draw_bar()` 的 `Paint.card` + `_energy_meter()` 的藤枝折线 |
| | `seed_chip_frame` | 38×35（可见 34×30） | (24,355)；中心透明 | 色块描边、gloss 小卡与柔光 |
| | `seed_bead_empty` | 14×14 | 锚点 (7,7)；第 i 颗中心 (150 + 22.5i, 374 + 0.9·sin(2πi/8)) | 每格的底座三层圆 |
| | `seed_bead_filled` | 16×16 | 锚点 (8,10)，同上 | 金色芽苞与高光 |
| | `seed_bead_glow` | 26×26 | 锚点 (13,13)，满格时放在末格 (330,374) | 满格光带与末格花瓣 |
| SEED-UI-04 | `seed_ribbon_gold` / `_leaf` / `_rose` | 200×44，切边 40/0/40/0 | (140,57)；带身 (164..316, 61..89)，标题中心 (240,75) | `_draw_banner()` 的两层奶油柔光 |

彩带用法：`harvest` / `finale` / `reward` 用金色，`stage` / `combo` 用叶绿，`warn` 用玫瑰色。

## 图层（由下到上）

1. 背景、篮子、种子（原画）
2. `seed_frame`（放在原 `Paint.game_frame()` 的位置）；`_frame_harvest()` 金光仍画在画框之上
3. 连击文字 → 彩带 → 横幅标题 / 副标题
4. 阶段卡、计时圆章、得分卡 → 文字、阶段点、计时弧、目标进度填充
5. `seed_bar` → 代码填色块 → `seed_chip_frame` → 种子图标 → 文字 → 芽苞

## Godot 接线

- 画框：`game_frame()` 只保留 `_frame_harvest()`，前面改为 `draw_texture_rect(frame_tex, Rect2(0, 0, 480, 400), false)`。按窗口倍率选 @1x / @2x / @2.5x（1.5 倍用 @2x 并开 mipmaps）。同时把 `FRAME_W` 改为 7、`FRAME_INNER_R` 改为 10，让 `frame_point()` 的金光贴着新开口走。
- 阶段卡、得分卡：`draw_texture_rect(tex, Rect2(place − (2,2), 136×44))`，文字与阶段点坐标不变。得分卡不再画目标条底色，只画金色填充。
- 计时圆章：去掉 `soft_shadow`、底盘 `draw_circle` 和外描边 `draw_arc`，改贴图（丰收中用 `_harvest`）。进度弧、≤12 秒红色脉冲环和文字保留。
- 底部状态条：去掉 `Paint.card` 和两条藤枝 `draw_polyline`，改贴 `seed_bar`（左上角 (9,345)）。色块仍用 `Paint.card(chip, 11, tint)` 填色，但不画描边、gloss 和柔光，之后叠 `seed_chip_frame`。
- 芽苞：每格先画 `empty`；`fill > 0.02` 时叠 `filled`，按 `0.75 + 0.25·fill` 缩放；满格时末格叠 `glow`，透明度跟随原 pulse。
- 横幅：标题下先画彩带（`StyleBoxTexture`，texture_margin 左右 40，横向 TILE_FIT），去掉两层奶油柔光。标题文字 18 / 21 px 正好落在带身里；彩带盖住 y 57–101，正好压在种子出生线 y 76 上，建议把彩带和横幅文字挪到 `_draw_seeds()` 之前画，让下落的种子留在前面。
- 留空：工具栏 x 348–468、y 350–382 与缩放手柄 (446,370,24,22) 区域只有素纸，没有装饰。
- 注意：按现有代码，默认缩放手柄与工具栏最后一个按钮重叠约 22×12 px。只改皮肤时可以保持原样；如需避开，可让工具栏右缘取 438（与其他游戏的 `TOOLBAR_RIGHT_WITH_RESIZE_GAP` 一致）。
