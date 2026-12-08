# 花园弹珠台 · v2 美术（play_pinball）

萌系田园贴纸风：蜂蜜木机柜、奶油纸侧面板、亮绿珐琅仪表窗、草坪台面。光从左上来，描边暖棕 #5b3d27。图里没有任何文字和数字，文字仍由游戏绘制。

- `png/@1x`、`png/@2x`：58 张；`png/@2.5x`：`pin_cabinet_shell`（1200×1000）、`pin_field`（710×722）
- `manifest.json`：尺寸、帧、锚点 / 枢轴、摆放坐标、九宫格参数、图层、替换的代码
- `sheet.png`：总览（@2x）
- 源文件：`src/games/pinball.js`（几何常量 + 生成器）、`src/games/pinball-export.html`（导出页，`?only=名字,名字` 只导出指定素材）

坐标都是 480×400 窗口的逻辑像素，与 `s5_pinball_layout.gd`、`s5_pinball_cabinet.gd` 一致。按 @2x 载入时 `scale = 0.5`。

## 素材表

| 素材 | @1x 尺寸 | 帧 / 状态 | 放置（左上角或锚点） | 替换的程序绘制 |
|---|---|---|---|---|
| `pin_cabinet_shell` | 480×400 | — | (0,0) | cabinet.gd `cabinet()` `bed()` `apron()` |
| `pin_backglass` | 462×44 | — | (9,4) | cabinet.gd `backglass()` |
| `pin_badge_sprout` | 24×24 | — | (18,13)，中心 (30,25) | 新增 |
| `pin_panel_left` | 70×290 | — | (9,56) | cabinet.gd `side_panels()` 左；view `mission_panel()` 的 y=212 分隔线 |
| `pin_panel_right` | 86×290 | — | (386,56) | cabinet.gd `side_panels()` 右（含计数窗、提示牌底） |
| `pin_cheer_frame` | 42×42 | — | (408,299)，中心 (429,320) | 新增 |
| `pin_medal_sow / water / bloom / harvest / windmill / bridge` | 52×52 | 任务 0–5 | (18,87)，中心 (44,112) | view `mission_panel()` 的奖章圆 + `mission_icon()` |
| `pin_key_ivory_*` | 44×30 九宫格 | normal / hover / pressed / disabled | 左挡 A、右挡 D | arcade_view `dress_key()` |
| `pin_key_gold_*` | 44×30 九宫格 | 同上 | 按住蓄力 | arcade_view `dress_key()`（主键） |
| `pin_key_tool_*` | 40×30 九宫格 | 同上 | 最小化 / 音量 / 退出 | arcade_view `dress_pinball_toolbar_button()` |
| `pin_grip_*` | 26×26 | normal / hover / pressed | (442,358) | s5_app.gd `draw_arcade_resize_grip()`（弹珠台） |
| `pin_field` | 284×289 不透明 | — | (94,55) | cabinet.gd `paint_field()` `path_art()` `creek_art()` `printed_motifs()` `planters()` `crop_shelf()` `rails()` `shooter_lane()` `drain_mouth()` |
| `pin_bumper_apricot / wisteria / marigold_0/1` | 34×34 | 待机 / 命中 | 中心 = FLOWERS[0/1/2] | view `flower()`；cabinet.gd `device_mounts()` 花座 |
| `pin_seed_lamp_0/1` + `pin_seed_glow` | 16×16 / 28×28 | 灭 / 亮 | 中心 = SEEDS | view `seed_lamp()`；`device_mounts()` 灯座 |
| `pin_radish_0/1` | 16×24 | 挂着 / 被打倒 | 锚点 (8,16) = CROPS | view `crop()` |
| `pin_windmill` | 36×36 | 旋转 | 中心 = WIND (222,118) | view `wheel(WIND)` |
| `pin_waterwheel` | 30×30 | 旋转 | 中心 = WATER (135,157) | view `wheel(WATER)` |
| `pin_burrow_0/1` | 32×28 | 待机 / 吞球 | 锚点 (16,16) = CAVE (290,205) | cabinet.gd `cave_base()`；view `cave()` |
| `pin_bridge_under` / `pin_bridge_over` | 206×132 | 两层 | (109,87) | cabinet.gd `bridge()` |
| `pin_sling_left_0/1` / `pin_sling_right_0/1` | 48×58 | 待机 / 弹击 | (110,218) / (287,221) | cabinet.gd `slings()`；view `slings()` |
| `pin_flipper` | 72×24 | — | 枢轴 (10,12) = PIVOTS | view `flipper()` |
| `pin_ball` / `pin_ball_shadow` | 12×12 / 14×10 | — | 中心 = 球心；影子 +(1.6,2.8)，桥上 +(3,8.4) | view `marble()` |
| `pin_plunger_0..3` | 18×28 | 蓄力 0 / 33 / 66 / 100% | (350,322) | view `plunger()` 的弹簧与旋钮 |
| `pin_lane_arrow_0/1` | 12×10 | 灭 / 亮 | 中心 (359,238) (359,222) (359,206) | 新增：蓄力 ≥ .25 / .5 / .75 由下往上点亮 |

## Godot 图层（由下往上）

1. `pin_field`
2. `pin_cabinet_shell`（FIELD 窗口透明，内缘有半透明内阴影）
3. `pin_bridge_under` → 种灯 SEEDS 0、2、3（先 `pin_seed_glow` 再灯）→ `pin_radish` ×3 → `pin_burrow` → `pin_lane_arrow` ×3
4. `pin_bumper` ×3 → `pin_waterwheel` → `pin_windmill` → `pin_sling_*` → `pin_flipper` ×2 → `pin_plunger`（代码的蓄力指针照旧画在其上）
5. 台面上的球：`pin_ball_shadow` → `pin_ball`
6. `pin_bridge_over` → SEEDS[1] 的光晕与灯 → 代码 `bridge_lights()`
7. 桥上的球（影子偏移 (3,8.4)）
8. `pin_backglass`、`pin_panel_left`、`pin_panel_right`
9. `pin_badge_sprout`、`pin_medal_*`、伙伴头像（≤ 32×32，画在框下）、`pin_cheer_frame`、按键 StyleBox、`pin_grip_*`
10. 游戏文字 `paint_overlay()`

`view._draw()` 里需要的改动：`bridge_lights()` 和 SEEDS[1] 的 `seed_lamp()` 挪到「台面上的球」之后、「桥上的球」之前，并在它们前面画 `pin_bridge_over`。

## 接入要点

- **精灵**：`centered = false`，`offset = -anchor`，`position = at`（manifest 的 `anchor` / `at`）。没有锚点的素材按 `place` 放左上角。
- **挡板**：左 `offset = (-10,-12)`、`rotation = angle`；右 `flip_h = true`、`offset = (-62,-12)`、`rotation = -angle`。
- **风车 / 水车**：绕中心旋转，四向 / 八向对称，直接用 `wind_angle` / `water_angle`。
- **弹弓**：右侧三角 (323,225)(292,271)(330,252) 不是左侧的精确镜像，左右各用自己的贴图，不要 flip。
- **萝卜**：代码倒下时下滑 6 px 并隐藏；想要过渡可先显示帧 1 再隐藏。
- **按键九宫格**：`texture_margin = slice`、`expand_margin = pad`、`content_margin = content`（数值见 manifest，均为 @1x）。pressed 键面下沉 2 px，content 顶边同步 +2。字色沿用 #3a2712。
- **台面细节已画进底图**：木栅栏中心线压在 WALLS 上（栏宽 6.2，碰撞半厚 2.6）；发射道刻度 GAUGE (364.2,248,6,64)、7 条刻度、绿色精准带 268.2–277.2；出球口 (198,328,48,22)，窗口下方由外壳接上；WALLS[1] 上发射球穿过的 y 88–106 段画成单向小门。
- **仪表条**：本局窗的 5 个球座、倍率灯座 (415,39)、右面板状态灯座 (399,181) 都已画好，代码只画钢珠和亮灯即可（自己的暗色球座圆可删）。
- **铭牌标题**让开徽章：x 从 `plate.x + 12` 改为 `plate.x + 36`，宽度上限 100 → 80（字号按 16 / 15 / 14 回退）；颜色 #31422a 可保留。
- **代码里不再需要的绘制**：`mission_panel()` 的四层奖章圆、`mission_icon()`、y=212/213 两条分隔线；`side_panels()` 整个函数（含 y=82/83/196 分隔线、计数窗与提示牌底）。

## 文字颜色（面板改成奶油纸后）

| 文字 | 原色 | 新色 |
|---|---|---|
| 当前任务 / 本局进度 标题 | CREAM .88 | #4a3221 |
| 任务名 (44,152) | 任务色 lightened(.3) | #4a3221 |
| 任务提示 (44,167) | CREAM .62 | #8b7457 |
| 进度 "2 / 3" (44,181) | CREAM_DIM .80 | #4f6b39 |
| 进度灯 y=196：灭 | #35452f | #efe2c8（外圈 #c6a67c） |
| 任务列表：当前 / 已完成 / 未到 | CREAM .92 / .30 / .46 | #4a3221 粗体 / #b39f84 / #6b5038 |
| 当前行底色 | BRASS .18 | #fdebb0 .75（左侧色条保持任务色） |
| 场上 / 最高 小字 | CREAM_DIM .68 | #8b7457 |
| 场上球数 / 最高分 | CREAM .90 / .72 | #4a3221 / #6b5038 |
| 状态文字 | 状态色 lightened(.32) | 状态色 darkened(.35)；待命中 #b39f84 |
| 提示凹槽 guide | #ffe6b4 / #e6d6b4 | #4a3221 / #6b5038 |
| 珐琅窗里（得分、本局、倍率、完成 N 项） | 原亮色 | 不变 |
