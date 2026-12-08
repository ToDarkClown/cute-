# 田园弹球（弹球消砖 play_ball）美术切图

- 文件：`png/@1x`、`png/@2x`，61 张，两种倍率同名。
- `manifest.json`：每张图的尺寸、帧 / HP 状态、锚点、放置坐标、三段 / 九宫格切边、pad、content、图层，以及它替换的程序绘制。
- `sheet.png` 是一览图。效果图是 `04-screens/arcade/breakout.png`（480×400 @2x）。
- 源文件：
  - `src/games/breakout.js`：SVG 生成器。
  - `src/games/breakout-export.html`：导出页。页面路径后加 `#review` 是带底色和说明的检查视图；加 `#only=名称片段` 只导出部分图。
  - 导出命令（在套件根目录运行）：`node src/render.js elements src/games/breakout-export.html 07-art/breakout/png 1,2`
- 坐标约定：所有坐标都是 @1x 逻辑像素，对应 480×400 的窗口；用 @2x 时乘 2。
- 图里没有文字，文字仍由 Godot 绘制。
- 风格：
  - 蜂蜜胡桃木机柜，嫩绿草坪。
  - 暖棕描边 `#5b3d27`，奶油内线，左上果冻高光，光从左上来。
  - 只有辣椒炸弹和幸运花带小脸；挡板的笑脸镶嵌是可选件。

## 素材表

| 编号 | 文件 | @1x 尺寸 | 放置 / 锚点 | 替换的程序绘制 |
|---|---|---|---|---|
| BRK-UI-01 | `brk_frame` | 480×400 | (0,0)。窗口 = FIELD (22,69,436,268)，全透明；窗口上沿 8 px、左沿 5 px 有柔和内阴影。已烘进分数槽、生命槽、金币牌、8 格强化槽和缩放手柄垫 | `breakout_cabinet.gd` 的 `_draw()`：倒角、木纹、横档、分隔线、金币牌倒角 |
| BRK-ART-01 | `brk_playfield` | 436×268，不透明 | (22,69)。割草条纹按 52 px 周期对齐砖列（屏幕 x = 32+52k）；上部花畦对应砖行 0–6 | FELT shader 绒面 + 场地标线 |
| BRK-UI-02 | `brk_slot_paper` | 52×42（可见 48×38）。九宫格切边 14，pad 2，content 8/4/8/4，中段平铺 | 分数槽可见框 (150,11,112,38)，生命槽可见框 (268,11,88,38) | 分隔线 x 157/242/299/354 |
| | `brk_coin_plate` | 96×42（可见 92×38），固定 | 可见框 = COIN_PLATE (364,11,92,38) | 金币牌倒角与底线 |
| | `brk_tray` | 120×38（可见 118×36），固定 | 可见框 (149,344)。第 c 列 r 行的格子左上 = (152,347)+(28c,15r) | `draw_power_bar()` 的空槽底 |
| | `brk_tray_chip` | 27×14 | 放在格子左上 p | `draw_power_bar()` 的 `slab` / `draw_rect` / 进度线 |
| | `brk_life_on` / `brk_life_off` | 12×12，锚点 (6,6) | 中心 (298+14i, 37)，i = 0..2 | `draw_header()` 的生命圆点 |
| | `brk_coin` | 12×12，锚点 (6,6) | 中心 (376,35) | 金币牌里的 `glyph("gold")` |
| BRK-UI-03 | `brk_icon_<kind>` ×10 | 14×14，锚点 (7,7) | 强化格（格子 +(1,0)）、拾取提示、悬停提示 | `breakout_art.gd` 的 `glyph(kind)` |
| BRK-ART-02 | `brk_brick_f_0` / `_1` / `_2` | 52×26。砖体 46×18 位于 (3,3)，锚点 (26,12) = 砖心 | 左上 = (32+52·col, 79+25·row) | `breakout_art.gd` 的 `brick()` / `fruit()` / `clover()` |
| | `brk_brick_w_2` / `_1` | 同上 | 同上 | 同上 |
| | `brk_brick_s_3` / `_2` / `_1` | 同上 | 同上 | 同上 |
| | `brk_brick_x` · `brk_brick_g_2` / `_1` · `brk_brick_l` · `brk_brick_iron` | 同上 | 同上 | 同上 |
| BRK-ART-03 | `brk_paddle` / `_magnet` / `_rapid` | 78×26（可见 76×14 位于 (1,8)）。三段切左右各 15（14 px 端帽 + 1 px pad），pad 1/8/1/4，中段拉伸 | 可见框 Rect2(pet_x−half, 310, 2·half, 14) | `breakout_art.gd` 的 `paddle()` |
| | `brk_paddle_inlay_leaf` / `_magnet` / `_face` | 20×10，锚点 (10,5) | 中心 (pet_x, 316) | `paddle()` 中央的三叶草 / 磁力弧 |
| | `brk_paddle_cannon` | 8×10，锚点 (4,9.2) | (pet_x ± (half−8), 311 + recoil·3) | `paddle()` 的连射小炮 |
| BRK-ART-04 | `brk_ball` / `_fire` / `_blast` / `_gold` / `_slow` | 18×18。球 r6，自带投影，锚点 (9,9) | 球心 | `sphere()` + `ball_tint()` |
| BRK-ART-05 | `brk_capsule_<kind>` ×10 | 32×20。豆荚 28×14，锚点 (16,9) | 掉落物坐标 | `draw_drop()` |
| BRK-ART-06 | `brk_net_2` / `brk_net_1` | 436×10，锚点 (0,5) | (22,322)，绳心 = NET_Y 327 | `draw_net()` |
| | `brk_bullet` | 6×12，锚点 (3,0.6) = 弹尖 | 子弹坐标 | `_draw()` 里画子弹的两条 `line()` |
| | `brk_debris_0` … `_3` | 24×24，锚点 (12,12) | 砖心 | `draw_effect()` 里 break 的弧线 |

砖块状态：

| 类型 | 素材 | 帧 |
|---|---|---|
| F 果篮（1 HP） | `brk_brick_f_*` | 3 种颜色，按 `(row+col)%3` 取：陶土橙、杏黄、蜜桃粉 |
| W 木箱 | `brk_brick_w_*` | 2 → 1 |
| S 石墙 | `brk_brick_s_*` | 3 → 2 → 1 |
| X 辣椒炸弹 | `brk_brick_x` | 1 帧 |
| G 草垛 | `brk_brick_g_*` | 2 → 1 |
| L 幸运花 | `brk_brick_l` | 1 帧 |
| # 铁箱（不可破） | `brk_brick_iron` | 1 帧 |

文件名后缀等于当前 hp。

## 图层（由下到上）

1. `brk_playfield`
2. `brk_frame`：窗口内阴影压在草坪边上。
3. 场地内：
   1. 砖块
   2. 保护网
   3. 胶囊
   4. 种子弹
   5. 碎屑 / 浮字
   6. 挡板，依次叠三段切本体、镶嵌、小炮
   7. 球
   8. 瞄准点
4. HUD：
   1. 格子底片
   2. 图标
   3. 秒数和进度条
   4. 顶栏文字与生命、金币

## Godot 接线

- **机柜**
  - `breakout_cabinet.gd` 不再画木框和 FELT，改成两个 `TextureRect`（`STRETCH_KEEP`）。
  - 先加 `brk_playfield`，放在 (22,69)；再加 `brk_frame`，放在 (0,0)。两者仍挂在原 Cabinet（`show_behind_parent`）下。
  - 分隔线和金币牌倒角一起删除。
- **砖块**
  - 在原砖块绘制处保留缩放和受击闪白，把绘制换成 `draw_texture(tex, center − Vector2(26, 12))`。
- **挡板**
  - `paddle()` 保留 `draw_set_transform(p, slant, squash)`。
  - 用 StyleBoxTexture 画：texture_margin 左右 15，expand_margin 1/8/1/4，`AXIS_STRETCH_MODE_STRETCH`；调用 `draw_style_box(sb, Rect2(-x, 0, 2x, 14))`。宽度插值只改矩形宽，端帽不变形。
  - 选图：
    - 有 rapid 用 `_rapid`；
    - 否则有 magnet 用 `_magnet`；
    - 否则用普通版。
    - magnet 和 rapid 同时生效时，底图用 `_magnet`，再在 ((x−8)·side, 1+recoil·3) 减去锚点画 `brk_paddle_cannon`。需要后坐动画时也这样画小炮。
  - 中央镶嵌画在 (0,6)：有 magnet 用 `_magnet`，否则用 `_leaf`。
- **球**
  - 删掉单独的投影圆，贴图已带投影。
  - 先 `draw_set_transform_matrix(Transform2D(angle, p) * Transform2D().scaled(Vector2(stretch, 1.0 / stretch)) * Transform2D(-angle, Vector2.ZERO))`，再 `draw_texture(tex, Vector2(-9, -9))`。这样只沿速度方向拉伸，高光始终在左上。
  - 选图优先级同 `ball_tint()`：gold > fire > blast > slow > 普通。
  - 挡板上待发的球也这样画。
- **掉落**
  - `draw_drop()` 改成 `draw_texture(capsule, p − Vector2(16, 9))`，保留上下浮动。
  - 删掉圆底和 glyph。
- **保护网**
  - `charges ≥ 2` 画 `brk_net_2`，`charges == 1` 画 `brk_net_1`，都画在 (22,322)。
  - 0 次不画。
- **子弹**：`draw_texture(brk_bullet, p − Vector2(3, 0.6))`。
- **碎屑**
  - break 特效（寿命 0.58 s）在砖心画 `brk_debris_[min(3, floor(t·4))]`，位置减 (12,12)。
  - `crumbs()` 粒子保留。
- **强化格**
  - `draw_power_bar()` 去掉 `slab` / `draw_rect`，在 p 处画 `brk_tray_chip`。
  - 图标 `brk_icon_<kind>` 画在 p+(1,0)。拾取闪光和最后 3 秒的脉冲用 modulate 做。
  - 秒数居中于 p+(21,10)，9 px，墨色 `#4a3221`；≤ 3 秒时用 `#c2704a`。
  - 进度条为 `Rect2(p + (15.6, 11.6), (9.2 × ratio, 1.4))`，颜色取该强化的深色。
- **提示**
  - `draw_note()`、`draw_serve_prompt()`、`draw_stage_card()`、`draw_pause()` 的深色 `slab` 建议换成 02-ui-kit 的 `pill_leaf`、`pill_wheat`、`panel_toast`，文字改墨色。
  - `draw_note()` 的 glyph 换成 `brk_icon_<kind>`。
- **@2x 的用法**
  - `draw_texture_rect` 按 @1x 尺寸绘制，或者 Sprite2D 设 `scale = 0.5`。
  - 三段 / 九宫格用 @2x 时，用 `02-ui-kit/godot-integration.md` 第 3 节的 KitStyleBox。
  - 纹理导入：Filter Linear。

## 顶栏文字

仍由 `draw_header()` 画，只改位置和颜色。

| 内容 | 现在 | 建议 |
|---|---|---|
| 标题「田园弹球」 | (24,29) 21 px | 位置不变；奶油 `#fff8e8`，棕色投影 `#8a5530` |
| 关卡行 | (25,47) 11 px | 位置不变；`#fff1d0`。缩成「第 N 关」的宽度阈值改为 119 px（分数槽左缘 150 − 6 − 25） |
| 「分数」 | 中心 (172,23) | 中心 (206,23)；`#8b7457` |
| 分数 | 中心 x 172，基线 45，奶油色 | 中心 x 206，基线 45；墨色 `#4a3221` |
| 连击「×N」 | (192,24) | (226,24)；`#c2704a` |
| 「生命」 | 中心 (262,23) | 中心 (312,23) |
| 生命图标 | 圆点 (252+12i, 37) | `brk_life_on` / `brk_life_off`，中心 (298+14i, 37) |
| 金币牌 | — | 位置不变；小字 `#cfe0c8`，「+N」`#ffd36d` |

## 底栏：重叠核对与新布局

**核对结果**：现有代码里底栏横向没有重叠。强化槽 x 146–258，工具栏 x 276–438，中间隔 18 px。实际问题有三处：

1. 发球按钮和「?」的顶边 y 344 压在木横档（y 335–348）上 4 px。
2. 强化槽（y 348–378）和工具栏（y 348–372）的中线不对齐。
3. 强化槽离「?」只有 6 px。

**新布局**：

- 横档删掉。场地下沿（337）到控件顶边之间露出机柜木面。
- 四组控件共用中线 y 362，彼此间隔 ≥ 8 px。
- 右下角缩放手柄区留空。

| 控件 | 现在 | 建议 | 改动位置 |
|---|---|---|---|
| 发球按钮 | (14,344,94,28) | (14,348,94,28) | `s5_arcade_view.gd` |
| 「?」HELP_BAR | (112,344,28,28) | (112,348,28,28) | `s5_arcade_view.gd`、`breakout_view.gd` |
| 强化槽 POWER_BAR | (146,348,112,30) | (152,347,112,30)，槽体图 (149,344,118,36) | `breakout_view.gd` |
| 工具栏（暂停、最小化、音量、退出） | 右缘 438，top 348，高 24 | top 350，其余不变（x 276–438） | `s5_arcade_view.gd` 的 `add_arcade_toolbar` 调用 |
| 缩放手柄 | (446,370,24,22) | 不变 | — |

改完后的间距：「?」→ 槽体 9 px；槽体 → 工具栏 9 px；退出 → 手柄 8 px。

## 与需求数字不同处（以代码为准）

- 砖块碰撞是 46×18（BRICK_SIZE），不是 44×16。格距 CELL 52×25，ORIGIN (58,91)，所以画布 52×26 正好一格。
- 挡板 half_width 是 38（简单模式 46），巨型 ×1.56，所以宽度为 76 / 92 / 118.56 / 143.52，不是 72。碰撞框为 Rect2(pet_x−half, 310, 2·half, 10)。
- 球半径 6，画布 18×18，留出投影和火焰的位置。
- `ball_tint()` 也会给 slow 换色，所以多出 `brk_ball_slow`。
- 10 种强化中，triple 和 storm 立即生效，不进强化槽。其余 8 种计时强化正好占满 8 格。
- 掉落物在代码里是 r11 的圆，现改为 28×14 的豆荚。拾取判定不变：|x−pet_x| < half+8，y 在 PADDLE_Y−11 到 PADDLE_Y+13 之间。

## 仍由代码绘制

- 所有文字和浮字。
- 瞄准点、球拖尾、`crumbs()` 粒子、受击闪白、暂停遮罩。
- 关卡卡片、暂停面板、结算没有专用图，建议用 02-ui-kit 的 `panel_toast` / `panel_paper`。
