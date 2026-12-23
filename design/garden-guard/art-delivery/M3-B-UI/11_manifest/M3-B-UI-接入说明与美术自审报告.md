# 《守住萝卜田》主线战场 M3-B 功能性物件与 UI 美术交付及接入说明

> **交付位置**：`design/garden-guard/art-delivery/M3-B-UI/`
>
> **交付日期**：2026-12-23
>
> **适用范围**：M3 第二批 12 张 B2 测试地图（春芽萝卜田、盛夏溪谷、金秋丰收镇、萤火幽林、冬雪山谷、远古萝卜之森）
> **交付边界声明**：本次交付**仅包含独立美术资产、合成预览与接入清单**；未改动 `game/` 代码、仓库建筑及 `game/tests/m32_home_art/`、正式资源登记、关表道路、B2 景群、原角色素材或其他 Agent 的未提交修改。`10_preview/composites/` 下全部实景叠加图均明确标注为**【美术合成预览，非游戏实装】**。

---

## 一、交付总览与自动质检结果

| 目录 | 优先级 | 核心内容 | PNG 数量 | 质检警告 |
| :--- | :---: | :--- | :---: | :---: |
| `01_treasure/` | P0-1 | 田边小箱(`box`)、藏金草堆(`hay`)、铜扣宝箱(`vault`) 各 4 态 + 8 帧破碎序列及横向图集 | 39 | 0 |
| `02_spawn/` | P0-2 | 四向边缘轻路牌（常规/未激活）、六区地下洞穴、预警光圈、8 帧呼吸预警、6 帧出怪波纹、可旋转方向标、无数字色觉编号底牌(1–4/未激活) | 42 | 0 |
| `03_locked_cell/` | P0-3 | 封禁交叉木栅（常规/确认/缺粮）、锁扣、空白粮费底牌（常规/缺粮）、高亮框、确认光圈、确认空白条、7 帧木牌弹开消散序列及图集 | 17 | 0 |
| `04_route/` | P1-4 | 单/双箭头（浅地深色、暗地浅色、可着色灰度）、主攻路线箭头、重点路口菱形标、多路预览点/虚线（灰度）、支路切换标（均默认朝东 `0°`） | 13 | 0 |
| `05_deployment/` | P1-5 | 推荐/优势/可部署/选中/禁布格、守卫脚下选中环(`<=48px`)、倒地替补提示、属性/射程/撤回图标、程序射程中心标与边缘笔触段（无移动/换位图标，无固定半径射程整图） | 19 | 0 |
| `06_treasure_ui/` | P1-6 | 耐久条槽/填充/低血填充/外框/受击闪白/低血外晕（2× 主图 + 1× 锐化版）、集火目标框、6 帧集火确认动画、已领火漆章、金币提示空白底板 | 23 | 0 |
| `07_special_modes/` | P1-7 | 前哨、反攻拆窝、流水水闸、收获订单、双筐、护送菜车、首领波次功能性补齐徽章与外框（2× 主图 + 1× 锐化版） | 48 | 0 |
| `08_evolution_ui/` | P2-8 | 一阶可进化/二阶可强化/缺粮/一阶完成/二阶强化/暖冷分支空白底章/选中V标/倒地待替补（2× 主图 + 1× 锐化版） | 18 | 0 |
| `09_effects/` | P0 配套 | 木板碎片(×3)、麦穗干草碎片(×3)、黄铜碎片(×2)、萝卜小金币、金币闪光、8 帧金币弹出闪光序列、受击星点、6 帧破碎烟尘序列 | 27 | 0 |
| `10_preview/` | 验收预览 | 交付总览图、5 张浅/暗双底分类预览图、10 张 1280×720 真实 B2 截图美术合成预览及前后对比图 | 16 | — |
| `11_manifest/` | 清单交接 | `asset_manifest.json`、`asset_manifest.csv`、本接入说明与美术自审报告 | 3 | — |
| **合计（生产资产）** | — | **全量 RGBA 真实透明 PNG，0 白底/假透明/裁切/洋红溢色/写死文字数字** | **246** | **0** |

完整逐文件参数（尺寸、推荐逻辑显示尺寸、锚点 UV、动态叠加区、动画 FPS/循环、旧源码映射与来源）见同目录：
- `asset_manifest.json`
- `asset_manifest.csv`

---

## 二、全局坐标、尺寸与锚点基准

- **游戏逻辑画布**：`960 × 540`（`1280 × 720` 实机窗口下 `MAP_ORIGIN = Vector2(12, 90)`，`1 逻辑 px = 1 屏幕 px`）。
- **棋盘单格**：`56 × 56` 逻辑像素；格子 `(col, row)` 中心位于棋盘坐标 `(60 + 56 * col, 88 + 56 * row)`；道路宽度 `54` 逻辑像素。
- **分辨率分层**：
  - 静态物件与大中号 UI 主文件提供 2×～4× 高清透明 PNG（如 `224×224`、`200×200`、`192×192`），方便缩放、高分屏及轻微弹性动效。
  - 宽度/尺寸在 `12–48` 逻辑像素的小型耐久条、徽章、箭头和进化标，额外在对应 `1x/` 子目录提供经锐化与边距保护的实尺寸 PNG，供 DOT/Codex 实测时按过滤模式择优选用（若引擎开启 mipmap + linear filter 可直接使用主图，若在 `960×540` 下追求更锐利边线可优先绑定 `1x/`）。
- **严禁硬编码文本与数字**：全部底牌（`spawn_plate_lane_1..4`、`locked_cell_cost_plate`、`locked_cell_confirm_hint_bar`、`treasure_coin_plate`、`evo_branch_*_frame`）均保持纯空白文字区，所有数字、费用（如 `2粮`）、金币额、分支简称全部交由游戏程序动态绘制。

---

## 三、分模块程序接入指引（供 DOT / Codex）

### 1. P0-1 地图寻宝物件与破碎反馈（`01_treasure/` + `06_treasure_ui/` + `09_effects/`）
- **拟替换源码**：`game/tests/treasure_overlay.gd`（`_draw_treasure_prop`、`_draw_hp_bar`）、`game/tests/m1_g134_hunt_ink.gd`、`game/tests/rework_ui_hunt.gd`。
- **三种物件差异化映射**：
  - `box`（田边小箱）：`treasure_box_{intact|damaged_light|damaged_heavy|breaking}.png`，推荐逻辑显示 `44×44`，脚点锚点 `uv=(0.50, 0.80)` 落于格心下移 `+12~+13px`。
  - `hay`（藏金草堆）：`treasure_hay_{intact|damaged_light|damaged_heavy|breaking}.png`，推荐 `46×46`，脚点锚点 `uv=(0.50, 0.80)`。
  - `vault`（铜扣宝箱）：`treasure_vault_{intact|damaged_light|damaged_heavy|breaking}.png`，推荐 `46×46`（可视主体宽 `<=42px`，在 P07 `(6,6)` 距雪地仓库轮廓仍有净空，切勿拉宽超过 `48px`）。
- **破损阈值建议**：`HP > 75%` 用 `intact`，`40% < HP <= 75%` 用 `damaged_light`，`15% < HP <= 40%` 用 `damaged_heavy`，`HP <= 15%` 用 `breaking`。
- **破碎动画与彻底清格约束**：
  - 击破瞬间先提交业务发奖状态（遵守 `AGENTS.md` 先提交状态再播表现），随后按种类播放 `anim_{box|hay|vault}_break/frame_01..08.png`（或对应 `*_break_sheet.png`，8 帧，`12 FPS`，`once_then_hide`），同时由程序生成碎片（`fx_wood_splinter_1..3` / `fx_hay_straw_1..3` / `fx_brass_shard_1..2`）、`fx_hit_star`、`anim_coin_glint`（8 帧，`14 FPS`）与 `treasure_coin_plate` 飘字。
  - **关键要求**：动画结束后必须彻底隐藏/销毁所有寻宝表现节点与脚底阴影，**不得保留底座、空箱壳或残骸**，确保该格立即还原为普通可部署空地。
- **宝箱耐久与集火 UI**：
  - 耐久条置于脚点下方（`cell_center.y + 19`），逻辑尺寸 `44×9`：底层 `treasure_hp_bg` → 中层按 `hp_ratio` 水平裁切的 `treasure_hp_fill`（`hp_ratio <= 0.35` 换 `treasure_hp_low_fill` 并叠加 `treasure_hp_low_glow`）→ 顶层 `treasure_hp_frame`。受击时叠加 `treasure_hp_hit_flash` 并于 `0.12s` 内 alpha 淡出。
  - 集火目标叠加 `treasure_focus_frame`（`52×52`），选中瞬间播一次 `anim_focus_confirm`（6 帧，`14 FPS`）。

### 2. P0-2 怪物出生口与进攻预警（`02_spawn/`）
- **拟替换源码**：`game/tests/m3_scout_ink.gd`、`game/scripts/garden_guard/s5_ground_art.gd`（`draw_spawn_badge`）。
- **边缘四向入口**：`spawn_edge_{north|south|west|east}.png`（未激活用 `*_dormant.png`），推荐 `36×36`，脚点锚点 `uv=(0.50, 0.86)`。**必须偏移至路肩外侧**（不要插在 54px 路面正中），保证不遮挡路宽与刚刷出的怪物。
- **内部六区地下洞穴**：`spawn_interior_{spring|summer|autumn|forest|snow|ancient}.png`，推荐 `48×44`，中心锚点 `uv=(0.50, 0.54)`。
  - **渲染层级强制约束**：地下洞穴、休眠遮罩（`spawn_state_dormant_veil`）、预警光圈（`spawn_warn_ring` / `anim_warn_pulse` 8 帧 `10 FPS` 循环）与出怪波纹（`anim_active_flow` 6 帧 `10 FPS` 循环）**必须全部绘制在怪物 Actor 层级之下**，确保怪物从洞口走出时始终处于最前方。
- **方向标与无障碍编号底牌**：
  - `spawn_dir_marker.png` 默认朝东（`0°`），程序按出怪路径首段切线角度旋转，推荐 `16×16`。
  - `spawn_plate_lane_1..4.png`（及 `spawn_plate_dormant.png`）推荐 `22×22`，内部为 100% 不透明暖羊皮纸，右上角内建色觉区分徽形（1=单叶、2=双果、3=三角、4=菱形），程序仅需在中心 `uv=(0.50, 0.52)` 绘制动态数字 `1`–`4`。建议置于地下洞穴正上方（`cy - 22`）或边缘路牌外侧，避免被出怪遮挡。

### 3. P0-3 封禁格与花粮解锁（`03_locked_cell/`）
- **拟替换源码**：`game/tests/m1_g134_hunt_ink.gd`（`_draw_sealed_cell`）、`game/tests/rework_ui_hunt.gd`。
- **图层组装**：
  1. 底层交互态：粮食足够且可解锁/悬停时叠 `locked_cell_highlight_unlockable`（`54×54`）；首次点击进入双击确认态时换 `locked_cell_confirm_ring`（`54×54`）。
  2. 主体木栅：常规用 `locked_cell_body`，双击确认态切 `locked_cell_confirm_body`，粮不足切 `locked_cell_insufficient_body`，推荐 `42×42`，脚点锚点 `uv=(0.50, 0.78)`。
  3. 左上角独立叠加 `locked_cell_lock_badge`（`16×16`，首次点击确认时可做小幅左右晃动）。
  4. 底部叠加空白费用底牌 `locked_cell_cost_plate`（缺粮换 `locked_cell_cost_plate_insufficient`），推荐 `38×17`，价格文字（如 `2粮`）由程序动态绘于右侧空白区 `x_uv ∈ [0.34, 0.92]`。**特别提示**：当封禁格右侧紧邻仓库时（如 P08 `(6,2)`），建议底牌中心微左偏 `-4px`，彻底避免触碰仓库操作热区。
  5. 双击确认提示：如需文字条，在木栅上方叠加空白 `locked_cell_confirm_hint_bar`（`52×16`）并由程序绘动态提示词。
  6. 解锁成功反馈：扣粮并提交解锁状态后播放 `anim_unlock/frame_01..07.png`（或 `locked_cell_unlock_sheet.png`，7 帧，`12 FPS`，`once_then_hide`），播完立即清空表现恢复普通可部署草地。

### 4. P1-4 道路方向与分路提示（`04_route/`）
- **拟替换源码**：`game/scripts/garden_guard/s5_ground_art.gd`（`draw_road_chevrons`）、`game/tests/m3_scout_ink.gd`。
- **统一约定**：全部箭头默认朝东（`0°`），程序按路线切线旋转，**严禁重绘道路或修改现有路形**。
- **明暗区适配**：
  - 浅地/雪地/春日草路（P01、P02、P03、P04、P07）：优先使用 `*_dark.png`（深暖棕主体 + 浅米白描边）。
  - 暗夜/古森深色路面（P08、P12）：优先使用 `*_light.png`（暖奶白主体 + 深暖棕描边）。
  - 多路着色与通用高亮：使用 `*_gray.png`（`route_arrow_single_gray`、`route_arrow_double_gray`、`route_preview_dot_gray`、`route_preview_dash_gray`），由程序 `modulate` 染对应分路色。
  - 本波主攻路线叠加 `route_main_attack_arrow`（`22×16`），重要分叉/汇合点叠加 `route_key_junction`（`18×18`）与 `route_branch_switch_cue`（`22×22`）。

### 5. P1-5 自由布阵与交互提示（`05_deployment/`）
- **拟替换源码**：`game/tests/m1_g134_grid_ink.gd`、`game/tests/m2_g134_occlusion.gd`、`game/tests/rework_ui_menu.gd`。
- **干净棋盘原则**：默认备战/战斗画面**不常驻铺满格子**，仅在选中营帐守卫、拖拽/点击布阵或新手引导时淡入：
  - `deploy_valid_cell` / `deploy_recommend_cell` / `deploy_advantage_cell` / `deploy_selected_cell` / `deploy_invalid_cell` 均为 `54×54` 轻盈四角样式，推荐格仅做细叶角标，不构成“只能放此处”的误导。
  - `deploy_guard_foot_select` 推荐 `46×20`（严格 `<=48px`），确保相邻 `56px` 格内的守卫选中环互不覆盖。
  - 操作小图标仅提供 `deploy_icon_stats`（属性）、`deploy_icon_range`（查看射程）、`deploy_icon_recall`（撤回返粮），推荐 `18×18`；遵守“守卫落地固定”规则，**不包含移动/拖拽换位/交换图标**。
  - **真实射程绘制约定**：攻击范围圆、扇形或不规则覆盖区继续由程序按真实逻辑半径/角度实时绘制，仅可使用 `deploy_range_center_emblem`（中心装饰，`20×20`）与 `deploy_range_edge_dash_tile`（沿轮廓采样平铺，`16×4`）增强手绘质感。

### 6. P1-7 特殊关卡功能性 UI（`07_special_modes/`）
- **审查原则**：先复核现有 `game/assets/garden_guard_s7/` 与 `s8/cute_kit/`，**优质既有主体全部保留，仅补齐缺失或程序临时绘制的功能 UI**：
  - **前哨（P03）**：保留 `frontline_scarecrow/` 原图；接入 `outpost_badge`、`outpost_under_attack_warn`、`outpost_danger_frame`、`outpost_ruined_mark`（`s7_frontline_outpost_view.gd`）。
  - **反攻（P04）**：保留 `counterraid_acorn_den.png`、`counterraid_leaf_den.png` 原窝点；接入 `counterraid_den_badge`、`counterraid_target_selectable`、`counterraid_target_selected`、`counterraid_demolished_seal`、`counterraid_reinforce_cancelled`（`s7_counterraid_overlay.gd`）。
  - **流水（P06）**：保留 `g152_inset_gate.png`、`sluice_gear_base.png`；接入 `sluice_status_open`、`sluice_status_closed`、`sluice_water_flow_dir`（`0°` 朝东可旋转）、`sluice_switch_soon_badge`、`sluice_wetland_mark`（`s7_sluice.gd`、`s7_sluice_threat_preview.gd`）。
  - **收获订单（P08）**：保留既有作物图标与 `cute_kit` 订单卡；接入 `order_target_badge`、`order_state_done`、`order_state_pending`、`order_state_missing`、`order_state_ready_submit`（`s7_2_objective_hud.gd`、`s7_2_battle_ui.gd`）。
  - **双筐（P10）**：不改 `s74_basket_*.png` 与血量逻辑；接入色觉友好区分章 `dual_basket_id_a`（暖橙阳花）、`dual_basket_id_b`（青蓝月果）及 `dual_basket_hit_warn`（`s7_basket_terminal.gd`）。
  - **护送（P11）**：不重做 `escort_cart_garden_*.svg`；接入 `escort_stop_marker`、`escort_next_stop_beacon`、`escort_ambush_warn`、`escort_predefend_cue`（`s7_2_escort_cart.gd`、`s7_2_battle_ui.gd`）。
  - **首领（P12）**：接入 `boss_imminent_badge`、`boss_danger_entry`、`boss_wave_emblem`（`s7_boss_plate.gd`、`m3_scout_ink.gd`）。

### 7. P2-8 守卫进化与战斗状态标记（`08_evolution_ui/`）
- **拟替换源码**：`game/tests/rework_ui_marks.gd`、`game/scripts/garden_guard/s7_4_combat_marks.gd`。
- **密集布阵防遮挡布局**（已通过 `composite_dense_guards_evo_ui.png` 实测校验）：
  - 守卫脚底宽 `34px` 血条下沿左右对称排布，所有图标严格控制在 `14–18px` 内并收束于单格 `54px` 宽度内：
    - 脚底左槽（`cx - 15, cy + 18`）：`evo_branch_warm_frame` / `evo_branch_cool_frame`（`16×16` 空白底章，程序在中央绘单字分支标记）。
    - 脚底右槽（`cx + 14, cy + 18`）：未进且可进显示 `evo_ready_food_ok`（一阶绿箭）/ `evo_ready_tier2_ok`（二阶金双箭）/ `evo_food_short`（缺粮灰箭）；已进化直接显示 `evo_tier1_badge`（绿金一阶盾）或 `evo_tier2_badge`（双翼金盾），一眼可辨且不堆叠头顶大块 UI。
    - 选中指示：`evo_guard_selected_pip`（`14×9`）配 `deploy_guard_foot_select`（`46×20`）。
    - 倒地待替补：`deploy_fallen_replace_cue`（`38×38`）右上角叠 `evo_fallen_standby_badge`（`18×18`）。

---

## 四、保留既有素材 vs 建议替换清单

### 直接保留（禁止重复生产或覆盖）
1. **全部仓库主体、四向图、仓门/门槛/进仓短支路、仓库皮肤、屋顶血条与 `game/tests/m32_home_art/`**：由 DOT 独立维护，零触碰。
2. **反攻窝点主体**（`counterraid_acorn_den.png`、`counterraid_leaf_den.png`）：手绘精度与 B2 雪地/草地风格一致，直接保留。
3. **嵌入式水闸与齿轮主体**（`g152_inset_gate.png`、`sluice_gear_base.png`）：与水渠结合紧密，直接保留。
4. **前哨稻草人主体**（`frontline_scarecrow/`）：既有动作序列完整，直接保留。
5. **双筐与护送菜车主体**（`s74_basket_*.png`、`escort_cart_garden_*.svg`）：按规范保留主体。
6. **小院手账 HUD 框架与作物图标**（`game/assets/garden_guard_s8/cute_kit/`）：继续作为全界面基准。

### 建议替换为本次交付素材的程序绘制项
1. `treasure_overlay.gd` 中的纯色矩形宝箱、堆叠圆片假草堆与纯色矩形血条 → 替换为 `01_treasure/` + `06_treasure_ui/` + `09_effects/`。
2. `m3_scout_ink.gd` / `s5_ground_art.gd` 中的简易圆形洞口（重点 P07）、单薄箭头与单色圆圈编号 → 替换为 `02_spawn/` + `04_route/`。
3. `m1_g134_hunt_ink.gd` 中的简易木牌圆盘封禁格与平淡 `2粮` 胶囊 → 替换为 `03_locked_cell/`（保留程序动态写 `2粮`）。
4. `m1_g134_grid_ink.gd` / `rework_ui_menu.gd` / `rework_ui_marks.gd` 中的临时几何布阵框与粗简状态点 → 替换为 `05_deployment/` + `08_evolution_ui/`。
5. 各特殊关卡脚本中的临时警告点/选窝描边/订单纯字提示 → 叠加 `07_special_modes/` 对应徽章与框体。

---

## 五、十二项必查美术自审报告（基于 1280×720 真实 B2 截图合成验证）

> **声明**：以下全部校验均基于真实运行 `tools/play_m3_batch2.py <Pxx> --scenery B2 --look` 采集的 1280×720 B2 实景图所制作的美术合成预览（见 `10_preview/composites/`），**仅用于美术效果与空间尺寸验收，不代表游戏已完成程序实装**。

| 编号 | 必查项目 | 验证用合成预览图 | 自审结论与实测细节 |
| :---: | :--- | :--- | :--- |
| 1 | 雪地上是否容易看清宝箱和解锁标识 | `composite_P07_snow.png`、`composite_P04_snow_raid.png`、`before_after_focus_crops.png`(#1) | **通过**。暖棕木箱/金黄草堆/深棕黄铜宝箱与柔和暖棕外描边在浅蓝白雪地上形成清晰色温与明度差；封禁格交叉木栅与羊皮纸费牌轮廓清楚，无发白融底。 |
| 2 | 幽林暗色环境下是否容易发现入口 | `composite_P12_forest.png`、`before_after_focus_crops.png`(#3) | **通过**。未激活入口为低干扰灰木路牌，当前激活/首领入口叠暖奶白内描边 + 莓红预警光圈与高不透明度编号底牌，暗夜中一眼可定位。 |
| 3 | 三种宝物是否能够只靠外观辨认 | `cat_01_treasure.png`、`composite_P01_autumn.png`、`composite_P02_spring.png`、`composite_P07_snow.png` | **通过**。`box`（浅木平盖方箱+麻绳小叶）、`hay`（圆鼓麦穗草堆+露底金币）、`vault`（深棕弧盖+金属包边+兔耳黄铜锁）在剪影、色相与价值感上完全区分。 |
| 4 | 出生口是否遮住怪物 | `composite_P07_live_monsters.png`、`composite_P01/P02/P08/P12` | **通过**。边缘路牌偏移至路肩外侧不占路宽；P07 实景交战合成验证雪地地下洞穴置于怪物下层，刚刷出的怪物全身完整立于洞口前景无遮挡。 |
| 5 | 宝箱是否容易与普通景物混淆 | `composite_P01_autumn.png`、`before_after_focus_crops.png`(#4) | **通过**。在 P01 金秋农田旁存在普通装饰麦捆，而 `treasure_hay` 具有更紧凑的圆捆轮廓、露出的明金萝卜币、柔和接地影与紧凑耐久条，可明显区分“可攻击寻宝物”与“背景装饰”。 |
| 6 | 封禁格是否容易被误认为可攻击宝物 | `composite_P01_autumn.png`、`composite_P03_summer.png`、`composite_P04_snow_raid.png`、`composite_P08_ancient.png` | **通过**。封禁格呈低矮斜交叉木条栅栏 + 左上锁扣 + 底部粮袋费牌（无耐久条），和饱满立体的宝箱剪影截然不同。 |
| 7 | 物件是否超出单格并遮挡邻格 | 全 7 张地图合成图 + `composite_dense_guards_evo_ui.png` | **通过**。全部宝箱(`44–46px`)、封禁主体(`42px`)、地下洞穴(`48×44px`)、布阵框(`54×54px`) 均严格收束在 `56×56` 逻辑单格内。 |
| 8 | 守卫密集时状态徽章是否互相覆盖 | `composite_dense_guards_evo_ui.png`（含 `1.8×` 局部放大） | **通过**。在 `3×2` 紧贴相邻 `56px` 格实测放入 6 名真实守卫，脚下选中环(`46px`)、血条(`34px`)、左右双槽徽章(`16px`) 在横向与纵向均留有清晰净空，零互相覆盖。 |
| 9 | P07 仓库左侧紧邻宝箱，装饰不伸入仓库轮廓 | `composite_P07_snow.png`、`composite_P07_live_monsters.png`、`before_after_focus_crops.png`(#1) | **通过**。P07 `(6,6)` 铜扣宝箱居中摆放且右侧无外探叶饰，与 `(7,6)` 雪地仓库左侧屋檐/壁面间保留清晰雪地缝隙，耐久条亦未触及仓库。 |
| 10 | P08 仓库附近封禁格，费用底牌不影响周围操作 | `composite_P08_ancient.png`、`before_after_focus_crops.png`(#2) | **通过**。P08 `(6,2)` 封禁格底牌收紧为 `38×17` 并微左偏 `4px`，与右侧远古仓库基座保持安全间隔，不遮挡仓库且不误触邻格。 |
| 11 | P12 火把、萤火虫与入口预警是否容易混淆 | `composite_P12_forest.png`、`before_after_focus_crops.png`(#3) | **通过**。场景火把为竖向橙黄火焰，萤火虫为散点黄绿微光；入口预警采用水平椭圆暖奶白+莓红陶土描边环，首领入口配深莓红黄铜皇冠，形态与色相均不混淆。 |
| 12 | 1280×720 实际显示时的细节、轮廓与文字可读性 | 全套 `10_preview/composites/*.png`（均按原生 1280×720 渲染） | **通过**。所有素材均在 1:1 原生 1280×720 下目视复检（并修复了初版编号底牌半透明渗底、密集守卫取帧及局部遮挡问题），线条清晰不糊边、数字与 `2粮` 可读性良好。 |

---

## 六、素材来源、生成方式与未完成项说明

1. **原创性与版权合规**：
   - **P0 核心手绘资产**（`01_treasure/` 三类宝物 4 态、`09_effects/` 全部碎片/萝卜金币/闪光/烟尘、`02_spawn/` 四向路牌与六区地下洞穴、`03_locked_cell/` 木栅/锁扣/粮费底牌、`06_treasure_ui/treasure_claimed_badge`）：均由 Nano Banana 图像模型按本项目“小院手账”水彩彩铅风格原创生成，随后经自研 Python/NumPy 流水线执行白底 Flood-Fill 软去背、白边去溢色、洋红色键去背与统一画布脚点对齐，并逐张通过透明度自动质检（0 警告）。
   - **P1/P2 功能性 UI、路标、耐久条、动态光圈与状态徽章**（`04_route/`、`05_deployment/`、`06_treasure_ui/`、`07_special_modes/`、`08_evolution_ui/` 及 `02_spawn/` 编号底牌与波纹序列）：由于 P0 阶段完成 8 张核心手绘组图后图像生成服务触发当日配额限制（HTTP 429），且小尺寸 `14–44px` 功能性 UI 需要极高边缘锐度与严格几何对称，故采用自研 2× 超采样水彩纸纹矢量管线原创渲染（其中 `treasure_coin_plate` 嵌入了 Nano Banana 手绘金币，破碎/弹开序列帧组合了 Nano Banana 原画与碎片），视觉色彩与描边严格对齐 `game/assets/garden_guard_s8/cute_kit/`。
   - **第三方素材**：零引入任何外部或来源不明的第三方素材，无需新增 `THIRD-PARTY-NOTICES.txt` 义务。
2. **尚未完成 / 留待 DOT 或 Codex 接手项**：
   - 本次交付包处于独立目录 `design/garden-guard/art-delivery/M3-B-UI/`，**尚未写入正式 `game/assets/`、`game/data/art_library.json` 与 `tools/policy_garden_guard_s5.json`**（遵守工作边界）。
   - 游戏内实际节点绑定、动态文字字体微调、受击闪白 Shader/Tween、以及正式接入后的 `tools/check.ps1` 与真机隔离回归测试，请由 DOT 或 Codex 在审核确认本批素材后统一执行。
   - 如后续希望将 `07_special_modes/` 中部分中尺寸地面标记（如 `escort_stop_marker`、`escort_ambush_warn`、`outpost_ruined_mark`）进一步升级为纯手绘笔触版本，可在图像生成额度恢复后针对这 3–4 项定向精绘替换，文件名与锚点保持 100% 兼容不变。
