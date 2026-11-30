# S6 第三阶段 A · 萝卜小院视觉与管理中心重构 交付报告

- 日期：2026-11-30
- 范围：小院挂机场景（`s5_companion_view.gd` 的 garden 分支）与独立管理中心
- 结论：小院从「绿色底板 + 矩形按钮」改为可长期放桌面的微缩田园场景；管理模式从 548×N 的六标签卡片列表改为独立的 900×640 管理窗口。没有改动经济、存档结构、作物数值、扩建价格、伙伴数据与桌宠动作系统。

---

## 一、做了什么

### 1. 小院场景（480×300 逻辑画布，透明窗口）

- **土地**：由 Catmull-Rom 平滑轮廓生成岛屿，草地与土层各用一张已登记贴图做纹理网格（`base_meadow` / `dirt`），底部 15px 土层 + 暗部 + 落影，四周完全透明，没有整块不透明矩形。
- **草沿**：沿轮廓种植 15 丛草（其中 8 丛随风轻摆），岛顶轮廓加一条暖色受光边缘，去掉旧的平面色块感。
- **小路**：从木牌旁的碎石处起，向下穿过两块田之间的空隙，再折向伙伴休息区；路面用旋转 90° 的泥土纹理 + 车辙 + 6 颗踏石，边缘有下沉肩线。
- **环境**：果树、圆灌木、花灌木、蕨、栅栏、木桶、水桶、花丛、石头共 13 件，全部按「脚点」定位并自动生成贴地投影；果树与部分草有极低频摆动。
- **木牌**：程序绘制的木牌（板面、木纹、钉子、两根立柱入土）+ 标题文字，三个心愿挂饰按 A/B/C 位真实挂在牌下。
- **伙伴**：站在右侧草垫上（`s5_pet_cushion`），沿用原 `AnimatedSprite2D` 与换装管线，没有改桌宠动作系统。
- **环境动画**：2 只蝴蝶、偶发飘叶（26–38 秒一次，单次 7 秒）、草叶/树冠摆动、作物摇摆、浇水水滴、收获弹动、扩建尘土。全部受「减少动态」开关控制；关闭后蝴蝶静止、不飘叶、不摆动。

### 2. 四块真实田地

- 场景固定 4 个田地槽位，第 1 块默认解锁，扩建后新地块**直接出现在小院里**；未扩建区域保持自然草地，没有灰色锁定卡片。
- 每块田是独立控件（`s6_plot_bed.gd`）：贴地阴影 → 已装备田地外观（`scene_plot` 装扮，缺省 `field_default`）→ 真实作物贴图 → 成熟闪光 + 金色进度条 → 托管角标。
- 生长阶段按真实数据换算：空田 / 幼苗（`s5_growth_*`，28px）/ 生长（`s5_growth_*`，40px）/ 成熟（`crop_*`，46px）。6 种作物全部走同一套。
- 交互：左键 = 该田当前唯一有效操作（播种 / 浇水 / 收获）；右键 = 原有田地详情面板（保留给自动化与深度操作）；悬停显示真实状态与剩余时间。
- 扩建时新田有 0.42 秒的生长动画 + 尘土粒子；浇水有水滴；收获有作物弹动。

### 3. 挂机界面精简

- 常态只保留：木牌（名称）、田地、伙伴、`田地 N 块 · 可收 N` 状态芯片、右侧管理入口、右上模式快捷栏的收起态。
- 主线的打字 / 桌宠 / 小游戏 / 塔防 / 商城按钮全部移出场景：
  - 管理中心入口（常驻，34px 圆形木牌按钮）。
  - 模式快捷栏：默认只露一个手柄圆钮，**悬停即展开** 5 个图标按钮（主线 / 游乐园 / 桌宠 / 打字 / 商城），离开 2.2 秒后淡出并隐藏。
- 只有成熟与访客会主动出提示（芯片文案 + 田地闪光），不显示逐秒倒计时。
- 最小窗口 360×225 下标题、芯片、图标仍可辨认，无重叠与裁切。

### 4. 独立管理中心（900×640 逻辑）

- 独立原生窗口，自己的 `content_scale_size`，与挂机窗口大小/位置互不影响；打开时小院继续渲染、继续生长、继续托管，关闭后位置与缩放不变。
- 结构：顶部（页面标题 + 永久金币 + 关闭）、左侧 8 项固定导航、右侧**只有内容区滚动**、底部模式导航（塔防主线 / 游乐园 / 桌宠 / 打字 / 返回小院），退出游戏只放在「系统设置」。
- 页面：
  1. **小院总览**：已解锁田地 / 可收获 / 自动种植三块状态砖；当前伙伴（形象 + 好感度 + 摸摸/喂食/休息 + 满好感时的亲昵互动与合照）；当前心愿（需求进度、奖励、交付/领取）；访客条；快捷操作。
  2. **种植与托管**：2×2 真实地块卡（作物、状态、进度、剩余时间、唯一有效操作、托管开关）+ 自动种植开关/方案 + 仅在可购买时出现的扩建入口。
  3. **仓库与料理**：仓库 3 列物品网格（图标 + 名称 + 实时数量）、料理制作、出征补给三档。
  4. **伙伴与访客**：访客横幅（有访客时置顶）、8 位伙伴 2 列卡片（形象、状态、好感度、选择）、口味记录、玩具、访客四个二级页。
  5. **心愿与收藏**：当前心愿（需求 chip、奖励实物图、交付/领取）、可接心愿、收藏三页（照片、挂饰含 A/B/C 布置、小院配色）。
  6. **萝卜小铺**：复用主线商城视图（`s5_shop_view`，宽版：隐藏导航占满工作区、试衣间 + 2 列商品 + 底部购买条），购买即应用。
  7. **图鉴与成就**：成就进度条 + 卡牌图鉴 / 伙伴来客图鉴 / 卡牌商店入口。
  8. **系统设置**：唯一的小院尺寸滑杆、大字号 / 置顶 / 透明兼容、音量与环境静音、辅助开关、老板键、托盘、退出并保存。

---

## 二、素材

- **未新增任何图片、音频或第三方内容**，包体不增大。全部复用已登记素材：
  - 场景：`base_meadow`、`dirt`、`patch_grass`、`patch_moss`、`tree_fruit`、`bush_round`、`bush_flower`、`fern`、`grass_tuft`、`flower_patch`、`prop_fence`、`prop_barrel`、`prop_bucket`、`prop_stones`、`planter/field_default`、`s5_pet_cushion`、`sprout_icon`、`rest_mat`。
  - 作物：`crop_*` / `s5_growth_*`；装扮：`scene_plot_*`、`scene_seed_*`；挂饰：`s5_hanging_*` / `s4_hanging_*`。
  - UI：公共 Theme（`s5_ui_kit`）、Tooltip（`s5_tooltip`）、运行时金币图标与手柄图标。
- 由于没有新增素材，未改动 `research/garden-guard/*` 登记与 `tools/policy_*` 基线。

---

## 三、代码

新增（4 个）：

| 文件 | 行数 | 职责 |
| --- | --- | --- |
| `game/scripts/garden_guard/s6_garden_scene.gd` | 498 | 岛屿/小路/草沿/环境物/木牌/挂饰/蝴蝶/飘叶/田地槽位 |
| `game/scripts/garden_guard/s6_plot_bed.gd` | 301 | 单块真实田地：外观、作物阶段、进度、悬停、浇水/收获/扩建反馈 |
| `game/scripts/garden_guard/s6_manage_center.gd` | 437 | 管理中心窗口外壳：头部/导航/内容滚动/底部模式导航 |
| `game/scripts/garden_guard/s6_manage_pages.gd` | 1124 | 8 个页面与商城内嵌 |

修改：

| 文件 | 改动 |
| --- | --- |
| `s5_companion_view.gd` | garden 分支改为构建 `GardenScene`；新增管理入口、状态芯片、快捷栏、田地动作、扩建动画；garden 脚点改为 (398,242)；访客路线改到右侧小路；garden 输入区域改为岛屿外轮廓 |
| `s5_app.gd` | 新增 `manage_window` / `manage_center` / `open_manage_center` / `close_manage_center` / `place_manage_window` / `manage_input`；`refresh_active_views` 同步中心；切模式、托盘、退出时关闭中心；`add_window_size_control` 拆出 `build_window_size_control(body, mode)` |
| `s5_menus.gd` | `garden_menu(section)` 改为路由到管理中心对应页；新增 `plot_seed_menu(bed_index)`；旧田地详情面板保留；扩建后播放动画 |
| `s5_shop_view.gd` | 新增 `force_wide`（宽版无试衣间、2 列、可隐藏预览栏）与 `close_hook`（关闭回总览）；`close_shop()` |
| `s6_manage_pages.gd` | 见新增 |

新增测试：

- `game/tests/s6_garden_ui_test.gd`：51 条断言，覆盖场景构建、地块交互（播种/浇水/收获/右键）、扩建、访客与成熟芯片、中心开关不动窗口、8 页可达、仅内容滚动、快捷栏自动收起。
- `game/tests/s6_garden_capture.gd`：27 张验收图，全部由真实状态驱动。

修改测试（仅改动被本次设计替换的断言，未放宽任何业务断言）：

- `s5_window_test.gd`：小院菜单 → 管理中心（右键打开、不移动小院、设置页唯一尺寸滑杆、底部返回与模式切换、托盘同时隐藏中心）。151 条通过。
- `s5_polish_test.gd`：小院常驻按钮 → 管理入口/芯片/快捷栏；伙伴卡改在中心；大字号分区改中心导航。519 条通过。
- `s5_shop_test.gd`：标题改为递归查找；小院菜单无商城链接（中心总览同样没有）；商城入口改快捷栏；田地外观检查改 `bed_texture()`。184 条通过。
- `s5_garden_test.gd`：仓库/菜单/商城入口改管理中心与快捷栏（模型部分失败见下）。

---

## 四、验收

### 截图（`design/garden-guard/s6-phase3a/`，27 张）

- 一至四块田：`garden_1_plot` / `garden_2_plots` / `garden_3_plots` / `garden_4_plots`
- 生长阶段：`garden_growth_stages`（空田 / 幼苗 / 生长 / 成熟）
- 窗口比例：`garden_min`(75%) / `garden_125` / `garden_175` / `garden_default`(200%)
- 浇水反馈：`garden_watering`
- 八个伙伴：`companion_bigmouth / healer / longneck / fog / mushroom / bell / deepseek / claude`
- 管理中心：`centre_overview / planting / storage / companions / wishes / codex / settings`
- 商城适配：`centre_shop`
- 模式往返：`garden_returned`

### 自动化

| 检查 | 结果 |
| --- | --- |
| `s6_garden_ui_test` | 51 断言，0 失败 |
| `s5_window_test` | 151 断言，0 失败 |
| `s5_polish_test` | 519 断言，0 失败 |
| `s5_shop_test` | 184 断言，0 失败 |
| `economy_v3_test` | 278 断言，0 失败 |
| `s5_arcade_integration_test` | 235 断言，0 失败 |
| `s6_public_ui_test` | 72 断言，1 失败（见下，与本次无关） |
| `s5_ui_redesign_test` | 129 断言，7 失败（既有，已在 AGENTS.md 记录） |
| `check.ps1 -RequireGame` | PASS；许可 0 阻断；平衡 2621 断言 0 失败 |

### 性能与后台

- 960×600 小院静置 12 次采样：57 → 125 FPS，均值 104 FPS（远高于 30 FPS 目标）。
- 挂机时场景 `_draw` 只在状态变化时重绘；环境动画走节点旋转/位移，没有逐帧重绘整张岛。
- 管理中心打开 2.9 秒内作物前进 3.0 秒，确认托管与生长不中断。
- 模式往返 main → garden → pet → garden → typing → garden 全部回到同一场景，位置/缩放不变。

---

## 五、已知问题与交接（未在本次擅自改动）

1. **`s5_garden_test` 的 14 条模型断言失败（既有）**：测试用 `model.camp_tick(0)` 期望立即播种/浇水/收获，但 `s5_companion.gd::tick()` 在 `dt<=0` 时直接返回（HEAD 版本即如此）。属于模型层时序约定，与本次表现层重构无关；本次只更新了该测试里被替换的 UI 断言（仓库、菜单、商城入口），模型断言保持原样，交由后续统一处理。
2. **`s6_public_ui_test` 的 1 条失败：`stake badge stays below the cabinet title and wallet`**。水果机押注飘字按 `STAKE_BADGE_AREA(286,58)` 定位，测试阈值要求 ≥93 设备像素，本机街机窗口缩放不足时达不到。与本次小院改动无调用关系（整条链路在 `s5_slot_view`），建议由机台负责人按实际缩放校正阈值或坐标。
3. **`s5_ui_redesign_test` 7 条**（街机中枢分类/最近游玩/悬停）与 **`s5_app_test` 52 条角色帧**为既有失败，见 AGENTS.md 历史记录。
4. **小院配色语义**：心愿奖励的「小院配色」原本是一张 480×240 的整套岛屿插画，与新场景轮廓冲突。本次改为**调色板应用**：草地整体色偏 + 木牌三角旗 + 标题墨色，三处同源可见。若要保留插画式配色，需要重绘 8 套与新岛屿同轮廓的底图（属于美术增量，未做）。
5. **旧「田地详情」面板**（右键田地）仍保留为窄窗卡片列表，管理中心已有更好的同名页面。两者共用同一 `tend_plot`，不存在双份逻辑；是否下线该面板留给交互评审。
6. **存档校验约束**：`camp.guardian` 必须等于 `selected_companion_id`，否则保存被拒（错误文案「生活伙伴不同步」）。脚本/工具直接改 `selected_companion_id` 会静默导致后续 `commit()` 失败；请改用 `camp_goals.select_actor()`。本次已在采集脚本中按此修正。
7. **透明窗口命中区域**：小院模式改为「岛屿外轮廓 + 顶部工具条 + 伙伴矩形」的凸包，Windows 下该区域同时用于绘制裁剪；四角空白现在会穿透到桌面。若后续在透明区域新增浮层（例如更长的提示气泡），需要同步扩展 `s6_garden_scene.input_polygon()`。
8. **商城「对比 / 还原」**在管理中心内位于试衣间下方，未做独立入口；商品网格固定 2 列。

---

## 六、修改文件清单

新增：

```
game/scripts/garden_guard/s6_garden_scene.gd
game/scripts/garden_guard/s6_plot_bed.gd
game/scripts/garden_guard/s6_manage_center.gd
game/scripts/garden_guard/s6_manage_pages.gd
game/tests/s6_garden_ui_test.gd
game/tests/s6_garden_capture.gd
design/garden-guard/s6-phase3a/            （27 张验收图 + manifest.json）
design/garden-guard/S6-第三阶段A-萝卜小院视觉与管理中心重构交付报告.md
```

修改：

```
game/scripts/garden_guard/s5_app.gd
game/scripts/garden_guard/s5_companion_view.gd
game/scripts/garden_guard/s5_menus.gd
game/scripts/garden_guard/s5_shop_view.gd
game/tests/s5_window_test.gd
game/tests/s5_polish_test.gd
game/tests/s5_shop_test.gd
game/tests/s5_garden_test.gd
AGENTS.md
```

未改动：经济配置、存档结构（`s5_save_store` 校验未放宽）、作物数值、扩建价格、伙伴亲密度规则、桌宠动作系统、主线/小游戏/打字模式表现。
