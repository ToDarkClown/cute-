# S6 第三阶段 B · 萝卜小院最终品质与性能验收报告

- 日期：2026-11-30
- 验收对象：当前工作区源码（HEAD `02f5c08` + 未提交的第三阶段 A/B 改动），未打发布包、未改经济参数、奖励规则、存档校验与第三方素材登记
- 引擎：Godot 4.7.2-stable（`E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`）
- 机器：Windows，1 屏，96 DPI，NVIDIA RTX 2070 SUPER，16 线程
- 结论：**无窗口验收全绿，可见回归中 5 个专项 0 失败，3 个基线专项失败集合与基线逐条一致；修复了 1 个真实命中轮廓缺陷（即此前"Windows 轮廓放大 64 倍"）与 1 个快捷栏 Tween 空引用；性能短测 6 个场景全部达标；30 分钟长测与本机手工鼠标冒烟未做（原因见第八节）。**

---

## 一、验收结论表

| 项目 | 方式 | 断言 | 失败 | 结论 |
| --- | --- | --- | --- | --- |
| 命中轮廓（仅几何，`--geometry-only`） | 无窗口 | 11 | 0 | 通过 |
| `s6_garden_ui_test`（小院 + 管理中心 + 生命周期） | 可见，单实例 | 113 | 0 | 通过 |
| `s5_garden_test`（小院模型 + 窗口） | 无窗口 / 可见 | 126 / 140 | 0 / 0 | 通过 |
| `economy_v3_test` | 无窗口 | 278 | 0 | 通过 |
| `economy_v3_acceptance_test` | 无窗口 | 892 | 0 | 通过 |
| `s5_compatibility_test`（S4 存档兼容） | 无窗口 | 307 | 0 | 通过 |
| `s5_arcade_integration_test` | 无窗口 | 235 | 0 | 通过 |
| `s5_window_test` | 可见 | 151 | 0 | 通过 |
| `s5_polish_test` | 可见 | 524 | 0 | 通过（地块卡已迁移到管理中心） |
| `s5_shop_test` | 可见 | 172 | 0 | 通过（场景商城改用中心宿主） |
| `s6_public_ui_test` | 可见 | 72 | 1 | 与基线同一条既有失败 |
| `s5_ui_redesign_test` | 可见 | 129 | 7 | 与基线逐条相同 |
| `s5_app_test` | 可见 | 200 | 50 | 与基线逐条相同 |
| `tools/check.ps1 -RequireGame` | 无窗口 | — | 0 | PASS |
| `design/garden-guard/validate_plan.py` | — | 21 | 0 | 通过 |

- `check.ps1` 明细：素材 1006 图 / 387 动画 / 3419 帧通过；Godot 资源检查通过；许可 12 组件全部 cleared、0 阻断、4 待复核；平衡 2621 断言 0 失败。
- 既有失败未处理，也未新增：`s6_public_ui_test`「stake badge stays below the cabinet title and wallet」、`s5_ui_redesign_test` 7 条（4 条街机分类数量、最近游玩 2 条、悬停 1 条）、`s5_app_test` 50 条（49 条角色帧 + 1 条街机 HWND）。

---

## 二、接手状态

- 第三阶段 B 的实现已在工作区：`s6_garden_scene.gd` 的命中轮廓与覆盖区、`s6_manage_center.gd` / `s6_manage_pages.gd`、`s6_plot_bed.gd`、`s6_garden_ui_test.gd`、`s6_garden_perf.gd`、`s6_garden_capture.gd`、`tools/run_s6_garden_perf.py`。
- 接手时最后一次可见回归在 `tmp/checks/s6b-region`（99 断言 / 4 失败，全部是命中形状与木牌拖动），另有 `tmp/checks/s6b` 的 `s5_garden_test` 已 94/0。
- 基线失败明细取自 `tmp/checks/s6b-baseline/`：`s5_garden_test` 93/13、`s6_public_ui_test` 72/1、`s5_ui_redesign_test` 129/7、`s5_app_test` 203/50。

---

## 三、无窗口验收

所有带应用入口的专项均使用 `--test-user`，并在每次运行时新建隔离的 `APPDATA / LOCALAPPDATA / TEMP / TMP`，不触碰真实存档。

```powershell
python tools/run_s5_runtime.py s6_garden_ui_test     # 需在报告参数后追加 --test-user
python tools/run_s5_runtime.py s5_garden_test
python tools/run_s5_runtime.py economy_v3_test
python tools/run_s5_runtime.py economy_v3_acceptance_test
python tools/run_s5_runtime.py s5_compatibility_test
python tools/run_s5_runtime.py s5_arcade_integration_test
powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎路径>
python design/garden-guard/validate_plan.py
```

### 1. 零时间步与正时间步（本轮补强）

`s5_garden_test` 原先用 `camp_tick(0)` 推进，而模型的 `tick()` 在 `dt<=0` 直接返回，所以基线里 13 条"自动种植/收获/兑换"失败是测试自身的问题，不是模型缺陷。本轮把该组断言改为 `.01` 正步长，并新增 `check_production()`：

- `camp_tick(0)` 前后 `camp` 字典完全相等（不播种、不浇水、不入库、不结算）。
- 六种作物（叶菜 / 白萝卜 / 毛豆 / 胡萝卜 / 番茄 / 南瓜）在原始田各自按 `desktop_seconds` 播种，`camp_tick(1.0)` 精确推进 1 秒，未浇水时不自动浇水（`auto_care=false`）。
- 关闭自动种植后田地保持空地，`auto_status` 变为「自动种植已关闭」。
- 买下三块扩建田后：`camp_tick(0)` 不改动任何地块；每块田的 `auto` 独立（开/关互不影响）；空地块按 `auto_seed` 播种并从本作物时长起算；62 次 `camp_tick(2.0)` 后两块托管田各收获 1 次、休息田 0 次，收获计数 +2，永久金币恰好 +2×该作物派彩（`Economy.harvest`）。
- 托管开关可随时打开/关闭；`auto_mode="wish"` + 活跃心愿时按心愿缺口播种（萝卜）。
- 结果：93 → 126 断言（无窗口）/ 140（可见），0 失败。

### 2. 小院与管理中心对同一成熟作物的并发操作

`s6_garden_ui_test.lifecycle_test` 覆盖：打开管理中心后，同一成熟作物先经小院 `request_bed_action(0)`、再经中心 `pages.bed_action(0, "daikon")`，随后 `camp_tick(.01)`——

- 库存 +1、`garden_harvests` +1、永久金币恰好 +`Economy.harvest(120)`，只入账一次。
- 保存后读盘：金币、`production_plots`（含 `auto` / `crop_id` / `cycle` / `watered` / `remaining`）与内存一致；`camp.guardian` 与 `selected_companion_id` 同值。
- 8 位伙伴逐一 `select_actor`，每次都保持 `camp.guardian == selected_companion_id`（避免 commit 因「生活伙伴不同步」失败）。

### 3. 命中轮廓

- `--geometry-only`：11 断言通过。轮廓点全部有限且落在 480×300 画布内；四个桌面空隙点不在多边形内；五个交互面点（木牌、芯片、伙伴、田地）在多边形内；展开快捷栏后其覆盖区并入轮廓。
- 可见测试新增 3 条：在最小（.75，360×225）、默认（2.0，960×600）、最大（2.4，1152×720）三档下，`desktop_view.input_polygon()`（窗口像素坐标）全部有限且落在窗口矩形内。

### 4. 基线与失败明细比对

| 专项 | 基线 | 本轮 | 说明 |
| --- | --- | --- | --- |
| `s5_garden_test` | 93 / 13 | 140 / 0 | 13 条为测试用 `camp_tick(0)` 造成，改正步长后消除；模型 `dt<=0` 语义未改 |
| `s6_public_ui_test` | 72 / 1 | 72 / 1 | 同一条：押注徽标位置 |
| `s5_ui_redesign_test` | 129 / 7 | 129 / 7 | 逐条相同：4 条分类数量、2 条最近游玩、1 条悬停 |
| `s5_app_test` | 203 / 50 | 200 / 50 | 失败集合逐条相同；断言数 -3 来自小院拖动断言由 8 条并为 5 条（见第五节） |

---

## 四、真实缺陷与修复

### 1. 命中轮廓缓存被调用方改写（即此前"Windows 轮廓放大 64 倍"）

**现象**：可见回归里 `painted control remains in the native hit shape` ×3 与 `wooden sign stays draggable` 失败；此前 Windows 原生区域出现过坐标成倍放大。

**根因**：`s6_garden_scene.input_polygon()` 在缓存命中时 `return native_outline`，而 Packed 数组是共享缓冲区；`s5_companion_view.input_polygon()` 的 garden 分支拿到后原地 `points[i] *= factor`（`factor = 窗口宽 / 逻辑宽`，默认 2.0）。于是**每一帧都把缓存的轮廓再乘一次缩放**：960×600 的窗口跑 6 帧就是 2^6 = 64 倍，正是"放大 64 倍"的来源。测试里 `scene.input_polygon()` 读到的是被改写的缓存，控制点跑到轮廓外，断言失败。

**证据**（修复前探针）：

```
POLY count=49 first=(0.0, 0.0)      # 缓存已被就地缩放
CACHED count=49 first=(0.0, 0.0)
NATIVE count=49 first=(0.0, 0.48125)  # 120 帧后只剩 0.48 像素高
```

**修复**：
- `s6_garden_scene.input_polygon()` 缓存命中与重新生成都返回 `duplicate()`，缓存本身不再外泄。
- `s5_companion_view.input_polygon()` 明确 `garden_scene.input_polygon().duplicate()` 后再缩放，作为第二道防线。

**验证**：连续 10 帧读取轮廓漂移 0.0；包围盒 `(0, 4) – (475, 294.27)`；可见测试 4 条命中形状断言全部转为通过，三档缩放边界断言通过。

### 2. 快捷栏收起 Tween 回调写已释放节点

`s5_companion_view.update_garden_quick_bar()` 用 `tween_callback(func(): garden_quick_bar.visible = false)`。离开小院时 `clear_view()` 把 `garden_quick_bar` 置空并释放，回调随后执行 → `Invalid assignment ... on Nil`（`s5_shop_test`、`s5_polish_test` 都会命中，前者因此中断了后续断言）。

修复：
- `clear_view()` 先 `garden_quick_tween.kill()` 再清空引用；
- 回调内加 `is_instance_valid` 判断；
- `update_garden_quick_bar()` 里对 `garden_quick_tab` 的悬停判断同样加有效性保护。

### 3. 测试与产品表面漂移（第三阶段 A/B 改动后未同步）

- `s5_app_test`：小院拖动断言原为"整块背景可拖"。第三阶段 A 把拖动收进木牌、把透明空隙切成穿透区，旧断言与新验收标准（"顶部空隙和透明角落可穿透"）冲突。改为：木牌中心可起拖并释放；画布 (1,1)/(478,296)/(240,3) 三处空隙按下不产生拖动句柄（4 条 → 5 条，总数 -3）。
- `s5_polish_test`：地块右键由旧弹窗改为管理中心「种植与托管」页。原 4 条失败（空田弹窗、大字号返回按钮、种植页内容、玩具分页）已按新表面重写：空田卡片、自动种植方案下拉、开关按钮、选种播种、浇水（按钮转「生长中」且禁用）、成熟转「收获」、收获只结算一次、满补给入库；大字号下内容区底边不越过底部导航；玩具分页点击前补一帧等待布局。411 → 524 断言，0 失败。
- `s5_shop_test`：场景装扮段原先 `open_shop()` 后取 `app.shop_view`，但小院模式下商城已改为管理中心内嵌宿主，导致 2 处空引用并让 26 条断言未执行。改为解析 `active_shop()`（优先 `manage_center.shop_host`），并用中心窗口截图与"控件不越出商城矩形"的宽版断言。158 → 172 断言，0 失败。

---

## 五、可见验收（单窗口、短时段）

约束：本机此前两次卡死，因此严格单实例推进，每项结束确认引擎进程退出（`Get-Process` 计数 0）。全部为脚本注入的鼠标/键盘事件（`Window.push_input`），**不是**人手操作证据。

1. **交互冒烟**（`s6_garden_ui_test`，16.7 s）：空地左键直接播种当前种子、生长期左键浇水（-15 s 且水滴反馈 `water_time > 0`）、成熟左键收获一次、右键打开「种植与托管」并高亮对应地块、扩建田独立播种、访客芯片、木牌拖动、快捷栏展开与 2.2 s 自动收起、Tooltip/反馈条在管理中心内正常。
2. **窗口生命周期**（同测试 + `s5_window_test` 151 断言）：管理中心打开时小院继续生长（`remaining` 下降）、关闭后窗口位置与尺寸不变、Escape 关闭、托盘隐藏时 `max_fps=15` 且表现层 `PROCESS_MODE_DISABLED`、恢复后回到 60、主线/桌宠/打字/小院往返的帧率上限与模式一致；`s5_window_test` 覆盖最小/默认尺寸、125% 与设置页尺寸。
3. **管理中心与商城**：8 页逐页打开且各有独立滚动；商城为宽版内嵌（共享标题栏与金币、不显示重复钱包），购买栏在商品滚动之外，`buy_button` 右边界 ≤ 901；试穿、动作选择、对比、还原、购买即应用、材料兑换、余额与读档在 `s5_shop_test` / `s5_garden_test` 中通过；大字号下 4 个中心页内容仍在底部导航之上。
4. **可见回归**：`s6_garden_ui_test` 113/0、`s5_garden_test` 140/0、`s5_window_test` 151/0、`s5_polish_test` 524/0、`s5_shop_test` 172/0；公共 UI 与主线基线 `s6_public_ui_test` 72/1、`s5_ui_redesign_test` 129/7、`s5_app_test` 200/50，失败集合与第二节基线逐条一致。

---

## 六、性能短测

命令：`python tools/run_s6_garden_perf.py tmp/checks/s6b-final-perf`（单实例，隔离档，`--test-user`）。

| 场景 | FPS | P95 | P99 | >50 ms 帧 | 最大帧 | 时长 |
| --- | --- | --- | --- | --- | --- | --- |
| 最小窗口（.75，360×225） | 30.01 | 33.36 ms | 33.37 ms | 0 | 33.7 ms | 9.0 s |
| 默认四块田（2.0，960×600，上限 30） | 30.01 | 33.36 ms | 33.72 ms | 0 | 48.4 ms | 10.0 s |
| 四块田（平滑 60 档） | 60.02 | 16.69 ms | 16.90 ms | 0 | 17.1 ms | 10.0 s |
| 管理中心（60） | 60.22 | 16.70 ms | 16.83 ms | 0 | 28.7 ms | 9.0 s |
| 内嵌商城（60） | 60.22 | 16.69 ms | 16.73 ms | 0 | 17.1 ms | 9.0 s |
| 托盘（15 上限） | 15.06 | 66.68 ms | 66.81 ms | 135 | 66.8 ms | 9.0 s |

- 托盘一栏的 135 个「>50 ms 帧」是 15 FPS 上限的必然结果（66.7 ms/帧），不是卡顿。
- 首绘与可交互：管理中心首绘 **166.4 ms**；商城可交互 **49.5 ms**（首绘 49.5 ms）。
- 模式切换耗时：桌宠 12.9 / 13.7 ms，小院 25.9 / 28.8 / 28.6 / 27.9 / 28.9 / 31.0 / 72.6 / 84.0 ms（回到小院含重建），打字 22.9 / 26.0 / 48.7 ms，主线 63.9 / 75.5 / 76.6 ms。
- CPU（低频采样，3 s 一次）：启动 6.2–6.9%，小院 0.9–2.0%，管理中心 3.3–3.6%，商城 3.2–3.5%，托盘 0.2–0.6%，切换峰值 6.5%。
- 内存与场景规模：工作集 389–419 MB，私有 411–497 MB，静态纹理 143–149 MB；节点 281（默认四块田）→ 389（管理中心）；绘制调用 158 → 262。
- 未启用 GPU 计数器采样（按要求）；本机只取 1 屏 / 96 DPI。

---

## 七、截图

`design/garden-guard/s6-phase3b/` 共 **43 张 PNG**（42 张抓帧 + 可见测试当场导出的 `garden_large`；其中 `garden_default`、`garden_min`、`centre_planting` 与抓帧同名，用可见测试的运行结果覆盖），全部来自隔离档的实际游戏窗口：

- 一至四块田：`garden_1_plot` … `garden_4_plots`；最小/125%/175%/默认：`garden_min`、`garden_125`、`garden_175`、`garden_default`；生长阶段总览 `garden_growth_stages`、浇水 `garden_watering`、模式往返后 `garden_returned`。
- 六种作物三阶段：`crop_leafy`、`crop_daikon`、`crop_edamame`、`crop_carrot`、`crop_tomato`、`crop_pumpkin`。
- 八位伙伴：`companion_bigmouth` … `companion_claude`。
- 八套主题：`theme_bigmouth` … `theme_claude`。
- 八个管理页：`centre_overview`、`centre_planting`、`centre_storage`、`centre_companions`、`centre_wishes`、`centre_codex`、`centre_settings`、`centre_shop`；商城选中商品与购买栏 `centre_shop_purchase`。
- 可见测试当场导出的 4 张：`garden_default`、`garden_min`、`garden_large`、`centre_planting`（前三张中的两张与抓帧同名，已覆盖；`garden_large` 为新增文件）。

`manifest.json` 记录 42 张抓帧，失败 0。

---

## 八、未测与遗留

| 项 | 状态 | 说明 |
| --- | --- | --- |
| 30 分钟长测（`--soak`，1800 s） | 未测 | 脚本与本机都支持，但本机在可见回归中两次卡死；按要求需在另一台机器单独运行，实际连续时长 0 s |
| 人手鼠标/键盘冒烟 | 未测 | 全部交互证据来自 `push_input` 脚本注入；透明穿透对下方真实窗口的点击、拖拽手感需人工确认 |
| 多屏 / 非 96 DPI / 不同缩放 | 未测 | 本机仅 1 屏 96 DPI；最小/最大逻辑缩放下轮廓与布局已覆盖 |
| GPU 计数器 | 未采样 | 按任务要求停用持续 GPU 计数；FPS/帧时间已由引擎侧统计 |
| `s5_app_test` 50 条既有失败 | 保留 | 49 条角色帧 + 1 条街机 HWND。根因是 pet 模式直接改模型后视图不刷新：测试只调 `select_actor`，而真实界面会再走 `commit()`。实测「`select_actor` + `commit`」路径下 deepseek 为 512 帧 / 0.25 缩放，显示正确（见 `reports/` 说明）。建议后续把测试驱动改成 commit 后再断言，而不是改产品 |
| `s5_ui_redesign_test` 7 条、`s6_public_ui_test` 1 条 | 保留 | 与本阶段无关，逐条与基线相同 |

---

## 九、复现与证据

```powershell
# 无窗口
python tools/run_s5_runtime.py s5_garden_test            # 追加 --test-user
python tools/run_s5_runtime.py economy_v3_test           # 追加 --test-user
python tools/run_s5_runtime.py economy_v3_acceptance_test
python tools/run_s5_runtime.py s5_compatibility_test
python tools/run_s5_runtime.py s5_arcade_integration_test
python tools/run_s5_runtime.py s6_garden_ui_test         # 追加 --geometry-only 只跑轮廓

# 可见（单实例，逐项）
python tools/run_s5_runtime.py s6_garden_ui_test --visible
python tools/run_s5_runtime.py s5_window_test --visible
python tools/run_s5_runtime.py s5_polish_test --visible
python tools/run_s5_runtime.py s5_shop_test --visible
python tools/run_s5_runtime.py s5_app_test --visible

# 性能与截图
python tools/run_s6_garden_perf.py <证据目录>
python tools/run_s5_runtime.py s6_garden_capture --visible

# 工程检查
powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎路径>
python design/garden-guard/validate_plan.py
```

- 基线：`tmp/checks/s6b-baseline/`
- 本轮报告与日志：`design/garden-guard/s6-phase3b/reports/`（`headless-*`、`visible-*`、`asset_check.json`、`license_check.json`、`s5_balance_data.json`）
- 性能：`design/garden-guard/s6-phase3b/perf/`（`s6_garden_perf.json`、`process-summary.json`、`process-samples.csv`、`engine.log`）
- 截图：`design/garden-guard/s6-phase3b/`

---

## 十、改动清单

| 文件 | 改动 |
| --- | --- |
| `game/scripts/garden_guard/s6_garden_scene.gd` | `input_polygon()` 返回轮廓副本，缓存不再被外部缩放改写 |
| `game/scripts/garden_guard/s5_companion_view.gd` | 小院轮廓缩放前 `duplicate()`；快捷栏收起回调与页签悬停加有效性保护；`clear_view()` 停掉收起 Tween |
| `game/tests/s5_garden_test.gd` | 自动种植组改正时间步；新增六作物、四块扩建田、独立托管、零时间步断言 |
| `game/tests/s6_garden_ui_test.gd` | 新增最小/默认/最大三档原生命中轮廓边界断言 |
| `game/tests/s5_app_test.gd` | 小院拖动断言改为「木牌可拖 + 空隙穿透」 |
| `game/tests/s5_polish_test.gd` | 地块卡断言迁移到管理中心「种植与托管」页 |
| `game/tests/s5_shop_test.gd` | 场景商城改用 `active_shop()`（中心宿主优先），宽版布局断言 |

未改：经济参数、奖励规则、存档结构与校验、素材登记与许可基线、小游戏规则。
