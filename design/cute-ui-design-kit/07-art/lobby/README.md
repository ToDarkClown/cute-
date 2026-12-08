# 萝卜游乐园大厅 · 田园游园会（v2）

把大厅从「通用卡片网格」改成一座小小的田园游园会：

- 顶部：暖木挂牌招牌 + 木箭头路牌「返回主线」+ 门票存根「最近游玩」+ 小钱袋「金币」，背景远处有风车、帐篷和摩天轮剪影。
- 精选区：三个集市摊位。主卡撑着粉白条纹遮阳篷，小猫趴在篷杆上探头；封面装进暖木相框，文字全部写在贴了和纸胶带的奶油便签上。
- 分隔带：彩旗花环 + 「更多游乐项目」木牌，小鸡迎宾员旁边加一个对话气泡。
- 下方 3×2：纸质入场门票，封面在上，名字写在带打孔虚线的存根上；状态用价签，未解锁的卡片在封面上围一圈小白栅栏，挂一把打瞌睡的小锁。

**不改的东西**：所有布局常量和点击区域（见下表）、9 张封面原图（`game/assets/garden_guard_s7_lobby/play_*.png`）、`greeter.png` / `peek.png`、卡片悬停动画和封面 motif 动效。所有素材都不含文字，文字由 Label 绘制。

效果图：`04-screens/arcade/lobby.png`（1280×720 @2x）。源文件 `lobby.html` 直接引用仓库里的封面图（在仓库内 `design/cute-ui-design-kit/` 下打开走相对路径，否则走公开的 raw 地址）。

## 文件

| 路径 | 内容 |
| --- | --- |
| `png/@1x`、`@2x`、`@3x` | 35 个零件；整页背景 `lobby_bg` 只有 @1x、@2x |
| `manifest.json` | 每个零件的贴图尺寸、可见尺寸、pad、九宫格 slice、content、拉伸方式、建议坐标与说明 |
| `src/games/lobby.js` | 生成器（SVG）；`lobby-export.html`、`lobby-bg-export.html` 是导出页 |

导出命令（在套件根目录）：`node src/render.js elements src/games/lobby-export.html 07-art/lobby/png 1,2,3`，背景用 `lobby-bg-export.html` 和 `1,2`。只重出某几个零件：在页面路径后加 `#only=name1,name2`。

## 布局常量（保持不变）

| 常量 | 值 |
| --- | --- |
| STAGE | 1280×720，MARGIN 24 |
| 主卡 HERO | (24,78) 620×294 |
| 侧卡 SIDE | (664,78) 和 (664,231)，600×141 |
| 分隔带 DIVIDER | y 372，高 36 |
| 网格 GRID | y 408，TILE 400×142，间距 12 / 10 |
| 返回 / 招牌 / 最近 / 金币 | (24,12) 98×36 · (132,0) 248×60 · (884,12) 186×46 · (1088,12) 168×46 |

## 九宫格约定（与 `02-ui-kit` 相同）

- `slice` → `StyleBoxTexture.texture_margin_*`（或 `NinePatchRect.patch_margin_*`），**已含 pad**。
- `pad` → `expand_margin_*`：可见框和 Control 一样大，阴影 / 光晕溢出到外面。
- `content` → `content_margin_*`，相对可见框。
- `stretch`：`stretch` = 两向 STRETCH；`tile` = 两向 `AXIS_STRETCH_MODE_TILE_FIT`；`tile-x` = 横向 TILE_FIT、纵向 STRETCH；`fixed` = 原尺寸贴图。
- 游戏里与 UI kit 一样加载 @1x；数值都是 @1x 像素。

## 逐个接线

### 1. 背景 `lobby_bg`（s5_arcade_hub.gd `_draw` / 背景绘制函数）

用 `draw_texture(bg, stage_origin)` 替换天空、纸面、草地的 `draw_rect` / `draw_polygon`。窗口比 1280×720 大时：左右填 `#f2f0dc`，上方填 `#d5eaee`，下方填 `#b8d48e`。`PAGE`、`PAGE_FEATURE`、`PAGE_TILE` 统一改成 `#f2f0dc`。

背景里已经画了分隔草带（y 372–408）和底部花边（y 700–720），原来那两条 `draw_rect` 删掉。

### 2. 招牌 `lobby_sign` 248×64（`_paint_sign`）

`_paint_sign` 里只保留 `node.draw_texture(sign_tex, Vector2.ZERO)`；绳子、木板、纸面、钉子、萌芽都在贴图里。文字在奶油纸面 `Rect2(13,15,222,41)` 内水平居中：标题 22px 展示字体 `#4a3221`，副标题 9.5px `#8b7457`，字间距 1。副标题可改成「守住萝卜田 · 田园游园会」。摆动动画照旧（pivot (124,2)）。

### 3. 返回 `lobby_back_normal / hover / pressed` 98×36

返回按钮的 normal / hover / pressed StyleBox 换成这三张，`texture_margin` L18 T16 R14 B18，`content_margin` L20 T4 R16 B7。去掉原来的返回小图标（箭头形状本身就是图标）。文字「返回主线」13px 粗体 `#4a3221`。

### 4. 最近游玩 `lobby_chip_recent`（+ `_hover`）186×46

`recent_chip` 的面板 StyleBox：`texture_margin` 25/23/45/27，`expand_margin` 3/3/3/3，鼠标悬停换 `_hover`。右侧 33px 是撕口存根（淡绿），chevron 放在存根中央：`recent_chevron` (162,12) 16×22。`recent_bar` (9,11,3,24) 保留，颜色 `#93b46a`。

### 5. 金币 `lobby_chip_wallet` 168×46

钱包面板 StyleBox：`texture_margin` 47/23/27/27，`expand_margin` 3。金币图标 (10,8) 26×26 正好落在圆形凹槽里（槽心 23,21.5）。数字用展示字体 21px `#896007`。

### 6. 精选主卡（s7_lobby_cards.gd，hero）

绘制顺序（`_draw`）：

1. 封面画在 `Rect2(6, 6, size.x - 12, size.y - 12)`，焦点不变；四角会被木框盖住，`_round_corners` 半径 12 即可。
2. **删掉主卡左侧的深色 scrim**（文字改到便签上了）。
3. 便签：`draw_style_box(note_box, Rect2(16, 26, 244, 248))`，`note_box` = StyleBoxTexture(`lobby_note`)，`texture_margin` 76/28/30/30，`expand_margin` 4/8/4/6，两向 TILE_FIT。
4. 木框：`draw_style_box(frame_box, Rect2(Vector2.ZERO, size))`，StyleBoxTexture(`lobby_frame_wood`，悬停用 `lobby_frame_wood_hover`)，`texture_margin` 41/40/41/43，`expand_margin` 5/4/5/7，`draw_center = false`。

文字（相对主卡）：

| 节点 | 位置 / 尺寸 | 样式 |
| --- | --- | --- |
| 「游乐园精选」 | 丝带 `lobby_ribbon_s` (28,40) 128×28，文字区 (42,41) 100×19 | 11.5px 粗体 `#fffaf2`，字间距 2 |
| 标题 | (32,76) | 40px 展示字体 `#4a3221` |
| 简介 | (34,128) | 13px `#6b5038` |
| 战绩 | (32,152) | kit `pill_wheat` + `color/trophy` 13px，12px 粗体 `#7a5a14` |
| 小字（可选） | (32,182) | 11.5px `#8b7457` |
| CTA「进入泡泡龙」 | (32,212) 176×44 | kit `btn_primary`（JournalPrimaryAction），16px + `mono/next` |

### 7. 遮阳篷和探头小猫（hub 层，不在卡片里）

- `HeroAwning`：NinePatchRect，位置 (12,56)，尺寸 644×34，贴图 `lobby_awning_rose`，`patch_margin` L18 R18 T0 B0，`axis_stretch_horizontal = TILE_FIT`，`mouse_filter = IGNORE`，层级在主卡之上。
- 探头小猫 `peek`：放到遮阳篷之上，矩形约 (550,8) 62×68，爪子搭在篷杆上（篷杆 y 57–64）。也就是比现在上移约 22px。
- 另有 leaf / sky / wheat / lilac 四色篷布，以后给其他摊位或活动用。

### 8. 侧卡 ×2

1. 左侧底板保留原面板色：跑灯水果机 `accent_deep` `#12382a`，萝卜空战（light）`#d6e9f2`；整块圆角 11 画在 `Rect2(6,6,588,129)`。
2. 封面从 x=200 开始：`Rect2(200, 6, size.x - 206, size.y - 12)`，左侧 110px 用面板色渐隐（沿用现有渐变）。
3. 便签 `Rect2(12, 12, 190, 117)`：水果机用 `lobby_note_wheat`，空战用 `lobby_note_rose`（参数同 `lobby_note`）。
4. 木框同主卡（`lobby_frame_wood` / `_hover`）。

文字（相对侧卡）：

| 节点 | 位置 | 样式 |
| --- | --- | --- |
| kicker | (26,24) | 10.5px 粗体，字间距 2；水果机 `#c2704a`，空战 `#5d8792` |
| 标题 | (25,39) | 25px 展示字体 `#4a3221` |
| 简介 | (26,74) | 12px `#6b5038` |
| 动作 | (26,98) | 12.5px 粗体 `#4f6b39` + `mono/next` 14px |

### 9. 分隔带（`_paint_bunting`，节点在 (0,372) 1280×36）

- 木牌：`draw_texture(section_sign, Vector2(24, 4))`（绝对坐标 24,376）。文字「更多游乐项目」在 (56,376) 高 27 内垂直居中，13.5px 粗体 `#4a3221`；`pill_muted`「6 项」在 (150,380)，高 19。
- 花环：`draw_texture_rect(garland, Rect2(212, 2, 1040, 34), true)`，1040 = 8 段 × 130，正好整数段。两端盖花钉：`lobby_garland_pin` 画在 (205,-0.5) 和 (1245,-0.5)。
- 小鸡迎宾员位置不变（脚底 580,383）。可选对话气泡：`lobby_speech` (404,296) 132×40，文字区 (418,304) 106×24 居中，12px 粗体，例如「今天玩点什么呀？」。

### 10. 门票卡 ×6（Tile）

绘制顺序：

1. 封面画在 `Rect2(4, 4, size.x - 8, size.y - 50)`（392×92），上两角半径 12；下边缘被存根盖住。
2. **删掉底部 58px 的深色 scrim / 渐变**；`PLATE` 改为 46，文字写在纸存根上。
3. 未解锁时：封面去色（沿用）+ 28% `#f2f0dc` 白纱 + 栅栏 `draw_texture_rect(lobby_lock_fence, Rect2(4, 64, 392, 32), true)`（392 = 28 × 14）+ 小锁 `draw_texture(lobby_lock_badge, Vector2(180, 26))`。
4. 卡壳：`draw_style_box(ticket_box, Rect2(Vector2.ZERO, size))`，StyleBoxTexture(`lobby_ticket` / `_hover` / `_locked`)，`texture_margin` 28/22/60/63，`expand_margin` 4/4/4/7，`axis_stretch_horizontal = TILE_FIT`，纵向 STRETCH。
5. 存根左侧色签：圆角矩形 (12,105) 4×28，游戏 `accent` 色（未解锁 `#c9bba3`）。
6. 悬停：卡壳换 `_hover`（不带印章），并画 `lobby_go_hover` 于 `(size.x - 48, size.y - 39)`（含 pad，可见框 (w-46,h-37) 30×30）。

文字：

| 节点 | 位置 / 尺寸 | 样式 |
| --- | --- | --- |
| `title_label` | (24,100)，宽 w-90，高 24 | 19px 展示字体 `#4a3221`（未解锁 `#8b7457`） |
| `meta_label` | (25,124)，宽 w-90，高 16 | 12px `#8b7457` |
| 状态价签 | `draw_style_box(tag_box, Rect2(w-100, 10, 88, 22))`，`texture_margin` 30/18/12/14，`expand_margin` 8/7/2/3 | — |
| `state_label` | (w-76,10) 56×22 居中 | 11px 粗体，颜色见下 |

价签配色：未解锁 → `lobby_tag_muted` `#8b7457`（文字前加 `mono/lock` 11px）；进行中 → `leaf` `#4f6b39`；待开卡包 → `lilac` `#7e62a6`；可续玩 → `wheat` `#8a6414`；新 / 限时 → `rose` `#b4554c`；其他提示 → `sky` `#5d8792`。

大字模式：标题 22px、meta 13px 仍能放进 46px 存根。

## 颜色速查

纸面 `#f2f0dc` · 墨色 `#4a3221` · 次墨 `#6b5038` · 浅墨 `#8b7457` · 叶绿深 `#4f6b39` · 陶土 `#c2704a` · 天蓝深 `#5d8792` · 金币字 `#896007`
