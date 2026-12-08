# 田园泡泡龙（play_bubble）美术切图

- 文件：`png/@1x`、`png/@2x`，机台外壳 `bub_cabinet` 另有 `png/@2.5x`。共 46 张。
- `manifest.json`：每张图的尺寸、pad、切边、放置坐标、锚点 / 旋转点、图层与替换的程序绘制；`sheet.png` 为一览图。
- 所有坐标都是 @1x 逻辑像素（480×400 窗口），用 @2x 时乘 2。图里没有文字，文字仍由引擎绘制。
- 风格：浅原木 + 池塘台面 + 果冻泡泡；暖棕描边 `#5b3d27`、奶油内线、左上受光。

## 素材表

| 编号 | 文件 | @1x 尺寸 | 放置（可见框左上角）/ 锚点 | 替换的程序绘制 |
|---|---|---|---|---|
| BUB-UI-01 | `bub_cabinet` | 480×400 | (0,0)；台面窗口 (38,52,404,262) r12 与发射口袋透明（口袋底部已画水面） | `s5_bubble_cabinet.gd` 的 `body()`、`recess()` 木框倒角、`pocket()`、`base_panels()` 木底、`carvings()`、`outline()` |
| BUB-UI-02 | `bub_gauge_panel` | 182×74（可见 178×68） | (12,322)；已含 5 个空豆槽、能量槽、灭灯座 | `tray(GAUGE_PANEL)` + `draw_gauges()` 的空槽 `panel_draw` |
| | `bub_bead_on` / `_warn` | 19×16（可见 15×11） | 第 i 颗 (52+19i, 334) | `draw_gauges()` 已用下压豆（86a05c / c96a48） |
| | `bub_energy_fill` / `_ready` | 24×7，左右切边 4 | (54,367)，宽 = 89 × 能量比例 | `draw_gauges()` 能量填充 |
| | `bub_lamp_off` / `_on` | 16×16 | 中心 (155,370) | `draw_gauges()` 就绪灯两层圆 |
| | `bub_slot_panel` | 150×74（可见 146×68） | (292,322)；储珠杯中心 (322,356) r19，右侧虚线提示底 | `tray(SLOT_PANEL)` + 储珠杯 |
| | `bub_slot_cup_hover` | 48×48 | 中心 (322,356) | 新增：`hover_next` 时叠加 |
| | `bub_plate` / `_warn` / `_ready` | 76×20（可见 72×16），切边 10/6/10/8 | (204,372) | `base_panels()` 铭牌 + `draw_plate()` 的 warn / ready 底色 |
| BUB-UI-03 | `bub_title_tag` | 112×44（可见 108×38） | (6,5)，垫在「田园泡泡龙 / 第 N 关」下 | 新增 |
| | `bub_score_board` | 184×49（可见 180×44），切边 16/16/16/14 | (122,3)，中心 x = HEADER_CENTER 212；底部凹槽装进度条 (126,41.5,172,2) | 新增；凹槽代替 `draw_header()` 进度条底色 |
| | `bub_coin_icon` | 16×16 | 中心对齐原 `coin_home` | `draw_coin()`（顶栏、飞金币、掉落金币） |
| BUB-ART-01 | `bub_pond` | 404×262 不透明 | (38,52) | `recess()` 鼠尾草绿绒面与受光 |
| BUB-ART-02 | `bub_ball_0_red` … `bub_ball_5_orange` | 36×36 | 中心 = 格子中心 | `draw_ball_to()` / `shade_ball_to()` 的 Shader 泡泡 |
| | `bub_sym_0_radish` / `1_leaf` / `2_droplet` / `3_star` / `4_flower` / `5_fruit` | 12×12 | 泡泡中心 | `mark()` 颜色 0–5 的几何符号 |
| BUB-ART-03 | `bub_ball_bomb` / `bub_ball_rainbow` / `bub_ball_coin` | 36×36 | 中心 | `special_layer(BOMB / RAINBOW)` Shader + `mark()` 对应分支；GOLD 族 |
| | `bub_mark_coin` | 36×36 | 叠在带 gold 标记的普通色泡泡上 | `mark()` 的 `draw_coin` |
| BUB-ART-04 | `bub_launcher_base` / `_happy` / `_worry` | 64×40 | (208,324)，托环中心 (32,5) = PIVOT (240,329) | `launcher_base()`（木托 + 轴环 + PEDESTAL） |
| | `bub_launcher_barrel` | 24×48 | 旋转点 (12,48) 对齐 PIVOT | `launcher()` 炮管 |
| BUB-ART-05 | `bub_vine_beam` | 128×18，横向无缝 | (38,52) 平铺 404 宽 | 新增（台面顶沿） |
| | `bub_danger_line` / `_warn` | 128×6，横向无缝 | (43, danger_y−3) 平铺 394 宽 | `draw_hud()` 的 `draw_dashed_line` |
| | `bub_danger_flag_l` / `_r` | 14×18 | (37, danger_y−16) / (429, danger_y−16) | 新增 |
| BUB-ART-06 | `bub_pop_0` … `bub_pop_3` | 40×40 白色 | 中心 = 泡泡中心，24 fps | `draw_effect()` 的 `flash` 与 `ring` |

## 图层（由下到上）

1. `bub_pond` → `bub_vine_beam` → `bub_cabinet`（机框压住台面四角并带内阴影）
2. 警戒线与两端小旗
3. 泡泡 → 色弱符号 / 金币标记 → 消除帧
4. 发射器底座 → 当前泡泡（r14，缩放 14/18）→ 炮管
5. 底栏面板 → 豆 / 能量 / 灯 / 铭牌 → 文字；顶栏名牌、分数牌 → 文字与金币

## Godot 接线

- 机台：`bake_cabinet()` 不再用 SubViewport 画 Cabinet，按 `device_scale()` 选图：≤1.25 用 @1x，≤2.2 用 @2x，其余用 @2.5x；`Sprite2D` `centered=false`、`scale = 1/倍率`、`show_behind_parent=true`。池塘与花藤也用 `show_behind_parent`，并先于机台加入。
- 泡泡：`draw_texture_rect(ball[color], Rect2(at − r·(1, squash), 2r·(1, squash)))`，`opacity` 用 modulate alpha；`end_desaturate()` 用一个只做去色的小 shader 套在泡泡层上。
- 符号：`symbols` 开时在中心画 `bub_sym_*`，按 r/18 缩放。gold 标记目前受 `symbols` 开关影响，建议 `bub_mark_coin` 始终画。
- 发射器：底座 `Sprite2D` 不转；表情平时 `base`，消除 / 掉落时 `happy`，剩 1 次或即将下压时 `worry`。炮管 `Sprite2D` `centered=false`、`offset=(−12,−48)`、`position=PIVOT`、`rotation = direction.angle() + PI/2`。瞄准点建议从距 PIVOT 约 50 px 处开始，不压在炮管上。
- 警戒线：`TextureRect` 平铺（`STRETCH_TILE`）或 `draw_texture_rect(…, tile=true)`；warning 时换 `_warn`。
- 消除：`burst()` 里的 flash + ring 换成 4 帧序列（约 0.17 s），`modulate = tint(color)`，金色族用金色；碎片与火花粒子保留。
- 能量条：`StyleBoxTexture`（texture_margin 左右 4）画在 (54,367, 89×比例, 7)；7 条刻度线与增长高光仍由代码画。
- 下压豆、灯、铭牌：按上表坐标 `draw_texture`，坐标减去 pad。
- 顶栏：去掉 `draw_header()` 里进度条底色 `draw_rect(d9bf92)`，保留进度填充；金币图标按 `bump` 缩放。
- 留空：工具栏区域 (308,9,162,26) 与缩放手柄 GRIP_PAD (444,366,26,26) 只保留素木。
- 建议 `tint()` 改用贴图主色，让粒子与瞄准点和泡泡一致：红 `#ee8189`、绿 `#a0d078`、蓝 `#82c5e8`、紫 `#bc9fe8`、黄 `#f6d266`、橙 `#f4a25b`。
- 纹理导入：Filter Linear；@2x 用在 1.5 倍窗口时开 mipmaps。
