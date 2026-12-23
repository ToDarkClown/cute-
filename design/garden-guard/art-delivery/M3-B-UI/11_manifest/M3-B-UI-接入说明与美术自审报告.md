# 《守住萝卜田》主线战场 M3-B 功能性物件与 UI 美术交付及接入说明（V2 六区 B2 风格贴合版）

> **交付位置**：`design/garden-guard/art-delivery/M3-B-UI/`
>
> **版本**：V2（六区 B2 无硬线粉彩统一化 + 正面微俯视宝箱/木箱/草堆重做）
>
> **交付日期**：2026-12-23
>
> **适用范围**：M3 第二批 12 张 B2 测试地图（`spring` 春芽萝卜田、`summer` 盛夏溪谷、`autumn` 金秋丰收镇、`forest` 萤火幽林、`snow` 冬雪山谷、`ancient` 远古萝卜之森）
> **交付边界声明**：本次交付**仅包含独立美术资产、合成预览与接入清单**；未改动 `game/` 代码、仓库建筑及 `game/tests/m32_home_art/`、正式资源登记、关表道路、B2 景群、原角色素材或其他 Agent 的未提交修改。`10_preview/composites/` 下全部实景叠加图均明确标注为**【美术合成预览，非游戏实装】**。

---

## 一、V2 核心美术升级要点（解决 V1 “出戏”问题）

本轮严格对照 `game/assets/garden_guard_s7_4/<region>/props/` 六区真实建筑/物件素材及用户指定的正面宝箱参考造型完成全面重制：
1. **统一正面微微俯视对称视角**：`vault`（铜扣宝箱）采用正面拱顶瓦片盖、双短脚、大居中锁扣、边角植物点缀的对称造型；`box`（田边小箱）、`hay`（藏金草堆）、`locked_cell`（封禁木栅）、`spawn`（路牌与地下洞穴）全部统一为正面微俯视，彻底告别 45° 斜轴测视角错位。
2. **全 6 区专属变体覆盖**：宝箱、木箱、草堆、封禁格、四向边缘路牌、地下洞穴均按六区真实地貌与建筑材质独立产出 6 套变体（春芽白桦青瓷瓦/樱花、盛夏蓝瓦/溪石蒲棒、金秋肉桂陶铜瓦/麦穗、幽林叶瓦/暖光锁/微光小菌、冬雪灰粉雪松/厚雪帽/毛线围巾、古森青玉苔石/嫩芽石拱/蓝灰小菇）。
3. **B2 柔和粉彩颗粒统一化（去硬描边）**：全量 537 张正式素材（含 P1/P2 全部道路箭头、布阵框、宝箱耐久条、特殊关卡徽章、进化状态章）全面去除生硬黑/深棕矢量线，统一改为**自色柔边体积阴影 + 2.5D 柔光倒角 + 双尺度哑光粉彩颗粒**，自然融入 B2 地图。

---

## 二、交付总览与自动质检结果

| 目录 | 优先级 | 核心内容 | PNG 数量 | 质检警告 |
| :--- | :---: | :--- | :---: | :---: |
| `01_treasure/` | P0-1 | 6 区子目录（`spring`–`ancient`）× 3 类（`vault`/`box`/`hay`）×（4 破损态 + 8 帧破碎序列 + 横向图集） | 234 | 0 |
| `02_spawn/` | P0-2 | `edge/<biome>/` 六区×四向（西/东/北/南）激活与未激活路牌(48) + `interior/` 六区地下洞穴(6) + B2 柔彩预警光圈/8 帧脉冲/6 帧出怪波纹/方向标/色觉编号底牌(28) | 82 | 0 |
| `03_locked_cell/` | P0-3 | `<biome>/` 六区封禁木栅（常规/确认/缺粮 + 7 帧弹开消散序列及图集）(66) + 通用 B2 柔化锁扣/空白费牌/高亮框/确认光圈/确认空白条(7) | 73 | 0 |
| `04_route/` | P1-4 | B2 无硬线粉彩单/双箭头（浅地/暗地/灰度着色）、主攻路线箭头、重点路口菱形标、多路预览点/虚线、支路切换标（默认朝东 `0°`） | 13 | 0 |
| `05_deployment/` | P1-5 | B2 柔彩自由布阵格（推荐/优势/可布/选中/禁布）、守卫脚下选中环(`<=48px`)、倒地替补提示、属性/射程/撤回图标（无移动/换位图标）、程序真实射程中心标与边缘平铺段 | 19 | 0 |
| `06_treasure_ui/` | P1-6 | 44×9 B2 柔彩紧凑耐久条组件（2× 与 1× 锐化版）、集火目标框 + 6 帧确认动画、已领火漆章、空白金币提示底板 | 23 | 0 |
| `07_special_modes/` | P1-7 | 前哨、反攻拆窝、流水水闸、收获订单、双筐、护送菜车、首领波次 B2 柔彩功能补齐徽章与外框（2× 与 1× 锐化版） | 48 | 0 |
| `08_evolution_ui/` | P2-8 | B2 柔彩轻量守卫进化/分支/选中/倒地待替补徽章（2× 与 1× 锐化版，适配 56px 密集贴邻布阵） | 18 | 0 |
| `09_effects/` | P0 配套 | B2 柔化木板/干草麦穗/铜扣碎片、萝卜小金币、金币闪光、8 帧金币弹出闪光序列、受击星点、6 帧破碎烟尘序列 | 27 | 0 |
| `10_preview/` | 验收预览 | 交付总览图(1) + 六区实底矩阵与分类预览图(6) + 1280×720 真实六区 B2 截图美术合成预览与前后对比图(10) | 17 | — |
| `11_manifest/` | 清单交接 | `asset_manifest.json`、`asset_manifest.csv`、本接入说明与自审报告 | 3 | — |
| **合计（生产资产）** | — | **全量 RGBA 真实透明 PNG，0 白底/假透明/裁切/洋红溢色/写死文字数字** | **537** | **0** |

完整逐文件元数据（含 `biome` 字段、尺寸、推荐逻辑显示尺寸、锚点 UV、动态叠加区、动画 FPS/循环、旧源码映射与来源）见同目录 [`asset_manifest.json`](asset_manifest.json) 与 [`asset_manifest.csv`](asset_manifest.csv)。

---

## 三、按区域动态加载路径规范（供 DOT / Codex 直接复用）

逻辑画布 `960×540`（`1280×720` 下 `MAP_ORIGIN = Vector2(12, 90)`），单格 `56×56`，路宽 `54`。区域键 `biome` 与 `m32_region_scene.gd` 的 `SEASONS` 一一对应：`spring` / `summer` / `autumn` / `forest` / `snow` / `ancient`。

### 1. P0-1 六区地图寻宝（`01_treasure/<biome>/` + `06_treasure_ui/` + `09_effects/`）
- **拟替换源码**：`game/tests/treasure_overlay.gd`、`m1_g134_hunt_ink.gd`、`rework_ui_hunt.gd`。
- **路径模板**：
  - 静态 4 态：`01_treasure/{biome}/treasure_{kind}_{biome}_{state}.png`（`kind ∈ {box, hay, vault}`，`state ∈ {intact, damaged_light, damaged_heavy, breaking}`）。
  - 破碎动画：`01_treasure/{biome}/anim_{kind}_{biome}_break/frame_01..08.png` 或横向 8 帧图集 `treasure_{kind}_{biome}_break_sheet.png`（`12 FPS`，`once_then_hide`）。
- **推荐尺寸与锚点**：`box` `46×46`、`hay` `48×48`、`vault` `46×46`（可视主体宽 `<=42px`，P07 `(6,6)` 紧邻雪地仓库零侵入）；统一 `224×224` 画布，脚点锚点 `uv=(0.50, 0.82)` 落于格心下移 `+13px`。
- **清格硬性要求**：业务发奖先提交，破碎动画播完后**彻底隐藏/销毁所有表现节点与底影**，不得残留空箱底座或残骸，该格立即恢复为普通可部署空地。
- **耐久条与集火 UI**：`06_treasure_ui/` 耐久条置于 `cell_center.y + 19`（`44×9`），按 `hp_ratio` 水平裁切填充（`<=0.35` 换低耐久色并叠外晕），受击叠 `treasure_hp_hit_flash` `0.12s` 淡出；集火叠 `treasure_focus_frame` + `anim_focus_confirm`（6 帧，`14 FPS`）。

### 2. P0-2 六区怪物出生口与预警（`02_spawn/`）
- **拟替换源码**：`game/tests/m3_scout_ink.gd`、`game/scripts/garden_guard/s5_ground_art.gd`（`draw_spawn_badge`）。
- **路径模板**：
  - 边缘路牌：`02_spawn/edge/{biome}/spawn_edge_{biome}_{dir}.png`（未激活用 `*_dormant.png`，`dir ∈ {west, east, north, south}`），推荐 `36×36`，脚点 `uv=(0.50, 0.86)`，**必须偏移至路肩外侧**，不占 54px 路宽。
  - 内部洞穴：`02_spawn/interior/spawn_interior_{biome}.png`，推荐 `48×44`，中心 `uv=(0.50, 0.54)`。**必须绘制在怪物 Actor 层级之下**（洞穴、休眠遮罩、预警光圈、出怪波纹均低于怪物 Z 值），确保出怪零遮挡。
  - 动态叠加：预警 `spawn_warn_ring` / `anim_warn_pulse`（8 帧 `10 FPS` 循环），出怪 `anim_active_flow`（6 帧 `10 FPS` 循环），方向标 `spawn_dir_marker`（`0°` 朝东，程序按切线旋转），色觉区分编号底牌 `spawn_plate_lane_1..4`（`22×22`，右上角 1叶/2双果/3三角/4菱形，中心 `uv=(0.50, 0.52)` 由程序绘制数字 `1`–`4`）。

### 3. P0-3 六区封禁格与花粮解锁（`03_locked_cell/`）
- **拟替换源码**：`game/tests/m1_g134_hunt_ink.gd`（`_draw_sealed_cell`）、`rework_ui_hunt.gd`。
- **路径模板**：
  - 六区主体：`03_locked_cell/{biome}/locked_cell_{biome}_{body|confirm_body|insufficient_body}.png`，推荐 `42×42`，脚点 `uv=(0.50, 0.80)`。
  - 解锁弹开：`03_locked_cell/{biome}/anim_{biome}_unlock/frame_01..07.png` 或 `locked_cell_{biome}_unlock_sheet.png`（7 帧，`12 FPS`，`once_then_hide`，播完彻底清空复原空草地）。
  - 通用叠加：左上叠 `locked_cell_lock_badge`（`16×16`），底叠空白 `locked_cell_cost_plate`（缺粮换 `*_insufficient`，`38×17`，程序于右侧空白区 `x_uv ∈ [0.34, 0.92]` 动态绘价格如 `2粮`；紧邻仓库如 P08 `(6,2)` 时建议底牌微左移 `-4px`）；可解锁叠 `locked_cell_highlight_unlockable`，首次点击确认叠 `locked_cell_confirm_ring` + 空白 `locked_cell_confirm_hint_bar`。

### 4. P1-4/5/7 与 P2-8 B2 柔彩 UI（`04_route/`、`05_deployment/`、`07_special_modes/`、`08_evolution_ui/`）
- **道路指引（`04_route/`）**：全部默认朝东 `0°` 可程序旋转，不改既有路形；浅地/雪地用 `*_dark`，暗林/古森用 `*_light`，多路预览与自定义着色用 `*_tint`。
- **自由布阵（`05_deployment/`）**：默认棋盘保持干净，仅选将/引导时淡入；脚下选中环 `deploy_guard_foot_select` 宽 `46×20`（`<=48px` 不撞邻格）；仅含属性/射程/撤回图标（无移动/换位图标）；真实攻击范围继续由程序按真实判定绘制，可选配 `deploy_range_center_emblem` 与 `deploy_range_edge_dash_tile`。
- **特殊关卡（`07_special_modes/`）**：**全部保留既有优质主体**（前哨稻草人、反攻橡果/树叶窝、嵌入水闸/齿轮、双筐、护送菜车、`cute_kit` HUD），仅叠加本批 B2 柔彩状态章、预警环与选框。
- **守卫进化与状态（`08_evolution_ui/`）**：紧凑 `14–18px` 脚底双槽徽章（左槽暖/冷分支空白底章 `cx-15, cy+18`，右槽一阶/二阶可进/缺粮/已进盾牌 `cx+14, cy+18`），56px 贴邻密阵零互相覆盖。

---

## 四、十二项必查美术自审报告（V2 六区 1280×720 实景合成复检）

> **声明**：全部自审均基于真实 `tools/play_m3_batch2.py <Pxx> --scenery B2 --look` 采集的 1280×720 截图制作的美术合成预览（见 `10_preview/composites/` 及 `cat_00_six_biomes_matrix.png`），**非游戏实装截图**。

| 编号 | 必查项目 | 复检证据图 | V2 自审结论 |
| :---: | :--- | :--- | :--- |
| 1 | 雪地上是否容易看清宝箱和解锁标识 | `composite_P07_snow.png`、`composite_P04_snow_raid.png`、`before_after_focus_crops.png`(#1) | **通过**。冬雪定制灰粉雪松木箱/雪帽宝箱/雪帽草堆/覆雪木栅既与 `hero_snow_spa_lodge`、`hero_cedar_warm_tub` 浑然一体，又凭暖灰粉木色、明金露底金币与柔彩耐久条在雪地上清晰易辨。 |
| 2 | 幽林暗色环境下是否容易发现入口 | `composite_P12_forest.png`、`before_after_focus_crops.png`(#3) | **通过**。幽林叶瓦宝箱带暖杏微光锁扣，首领险口采用暖奶白+莓红柔彩预警环与高不透明编号底牌，暗林中一眼定位。 |
| 3 | 三种宝物是否能够只靠外观辨认 | `cat_00_six_biomes_matrix.png`、`cat_01_treasure.png` | **通过**。六区内三类宝物剪影完全区隔：平盖麻绳木箱(`box`)、圆鼓露金币草堆(`hay`)、正面拱顶瓦片锁扣大宝箱(`vault`)，不靠文字瞬间分辨。 |
| 4 | 出生口是否遮住怪物 | `composite_P07_live_monsters.png`、`composite_P01/02/03/04/08/12` | **通过**。边缘路牌置于路肩外侧；P07 交战合成验证冬雪地下洞穴位于怪物下层，刚刷出的怪物全身清晰立于前景无遮挡。 |
| 5 | 宝箱是否容易与普通景物混淆 | `composite_P01_autumn.png`、`before_after_focus_crops.png`(#4) | **通过**。P01 金秋藏金草堆虽与装饰麦捆风格统一，但呈圆鼓蓬松造型并明显露出暖金币、配有紧凑耐久条，可击破属性一目了然。 |
| 6 | 封禁格是否容易被误认为可攻击宝物 | `composite_P01/03/04/08`、`cat_03_locked_cell.png` | **通过**。全六区封禁格均为镂空 X 形交叉木栅 + 左上小锁扣 + 底部 `2粮` 粮袋费牌（无耐久条），与宝物截然不同。 |
| 7 | 物件是否超出单格并遮挡邻格 | 全 7 张实景合成图 + `composite_dense_guards_evo_ui.png` | **通过**。所有寻宝、封禁、洞口与布阵框严格落在 `56×56` 逻辑单格以内。 |
| 8 | 守卫密集时状态徽章是否互相覆盖 | `composite_dense_guards_evo_ui.png`（含 `1.8×` 放大） | **通过**。`3×2` 紧贴 6 格真实守卫的 B2 柔彩脚环(`46px`)、血条与左右双槽进化徽章(`16px`) 均留有净空，零重叠。 |
| 9 | P07 仓库左侧紧邻宝箱不伸入仓库轮廓 | `composite_P07_snow.png`、`before_after_focus_crops.png`(#1) | **通过**。P07 `(6,6)` 冬雪正面宝箱宽 `<=42px` 且两侧植物贴脚收束，与雪地仓库轮廓间保持明确雪地间隔。 |
| 10 | P08 仓库附近封禁格费用底牌不影响周围操作 | `composite_P08_ancient.png`、`before_after_focus_crops.png`(#2) | **通过**。P08 `(6,2)` 古森苔石木栅配 `38×17` 微左偏底牌，与远古石仓保持安全净空。 |
| 11 | P12 火把、萤火虫与入口预警不混淆 | `composite_P12_forest.png`、`before_after_focus_crops.png`(#3) | **通过**。火把为竖向橙焰、萤火为点状黄绿光，入口预警为水平莓红奶白柔彩环 + 首领皇冠，色形明确区隔。 |
| 12 | 1280×720 实际显示时的细节、轮廓与可读性 | 全部 10 张原生 1280×720 合成图 | **通过**。全套在 1:1 原生 1280×720 下目视确认：既无 V1 硬边出戏感，又保留清晰的轮廓层级、金币辨识度与动态文字可读性。 |

---

## 五、素材来源、制作方式与留待接手项

1. **100% 原创合规**：
   - **六区核心手绘主体**（`vault`/`box`/`hay` 全 6 区、`locked_cell` 全 6 区、`spawn_edge` 西向全 6 区、`spawn_interior` 地下洞穴全 6 区、锁扣/费牌/火漆章与 `09_effects/` 碎片/金币/烟尘）：均参考本项目 `garden_guard_s7_4` 六区真实实景风格与正面宝箱造型比例，通过 Nano Banana 原创生成（未直接拷贝、改色或描摹任何外部原图），再经定制 `#FF00FF` 色键去背去溢色、统一脚点对齐与 B2 哑光粉彩颗粒融合处理。
   - **六区边缘路牌东/北/南向**：东向由六区西向原画水平镜像，北向（↓）与南向（↑）由对应区域原画路牌木柱与旋转箭头木板无损拼装（因服务端生成北向单表时连续出现临时 `HTTP 503` 容量繁忙，采用同源木柱与箭板重组以确保 6 区材质 100% 一致；如后续希望北/南路牌拥有独立手绘丝带摆向，可按同文件名直接替换）。
   - **B2 柔彩 UI 与序列合成**：`04_route/`、`05_deployment/`、`06_treasure_ui/`、`07_special_modes/`、`08_evolution_ui/` 及预警光圈/底牌采用自研 `b2_pastel_style.py` 2× 超采样无硬线粉彩黏土管线原创绘制；寻宝 4 破损态、8 帧破碎序列及封禁格 7 帧弹开序列基于各区 Nano Banana 原画与碎片合成，锚点严格锁定零跳动。
   - **无第三方版权依赖**：未引入任何来源不明第三方素材，无需新增 `THIRD-PARTY-NOTICES.txt` 条目。
2. **留待 DOT 或 Codex 接手项**：
   - 审核通过后，按上述 `{biome}` 路径规则将素材正式迁入 `game/assets/`、更新 `game/data/art_library.json` 与审校基线、替换对应 GDScript 程序绘制，并运行 `tools/check.ps1` 与隔离实机验收。
