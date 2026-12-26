# 《守住萝卜田》M4/M5 第二批 · DOT 数据接口与生产输入说明（R2 真实联调版）

本文档面向并行开发的 **DOT** 工程线，说明真实数据联调后的审核工作台前端适配契约，以及供 `Q09`–`Q30` 下一批离线生产读取的两份独立输入建议 JSON。所有设计文件均位于 `design/garden-guard/m45-gemini/`，**未写入** `game/`、生产生成器或正式关表。

---

## 1. 审核工作台真实数据适配层（`02b_special_adapter.js`）

前端模块化源码位于 `tools/m45_review_ui/modules/`（8 个模块），通过 `node design/garden-guard/m45-gemini/build_review_bundle.mjs` 打包为单个 `tools/m45_review_ui/review.js`，兼容未修改的 `tools/m45_review.py` 与严格 CSP。

### 1.1 真实数据优先与向下兼容原则
- 启动调用 `GET /api/session`，动态读取 `frozen`（当前已接管全部真实 `Q01`–`Q08` 共 24 张冻结地图，并可直接扩展至 `Q09`–`Q30+`）。
- 真实冻结数据默认优先；`Q04`–`Q08` 已全部走真实 `/api/frozen` 与 `/api/generate`。模拟样本退回至「离线模拟对照(开发)」按钮，仅作开发回归，**不混入正式候选、禁用后端编辑与写盘**。
- 旧 `Q01`–`Q03`（无 `goal.special`，`Q02` 保留 `goal.outpost`）保持 100% 兼容。

### 1.2 真实 DOT `goal.special` / `report.special` / `wave.waves` 适配映射
统一路径解析 `resolvePathCoords(p, c)`：**优先读取 `p.cells`（15×8 零基格号数组 `0..119`）**，按真实棋盘公式 `[60+56*(k%15), 88+56*floor(k/15)]` 转换为折线坐标，同时向后兼容 `p.path` 与 `p.along === "reverse_lane"`（叠加 `route.expanded[p.lane]`）。

| 机制 `kind` | 实际读取的真实 DOT 字段 | 渲染与计算行为（零硬编码） |
|---|---|---|
| `counterraid`（Q04 反攻） | `markers[].type="counterraid_nest"`（含 `footprint` 4格/`point`/`lane`/`approach_cell`）；`paths[].type="counterraid_dispatch"` + `route.expanded[lane]`；`wave.waves[].spawns[].counterraid_group`；`events[].type="choose_one_nest"`（`direct_before`/`direct_after`/`removed`/`targets`）；`report.special.branch_receipts` | 绘制 4 格窝点占区、派遣支路与对应增援车道；模拟拆窝优先按真实 `spawns[].counterraid_group` 逐波统计减员（真 Q04-A/B/C 均算得 `W2 17→15`），并回显分口回执 `branch_receipts` |
| `sluice`（Q05 水闸） | `fork_cell`、`labels`、`wetland_cells`、`schedule`、`switch_audit`；`markers[].type` 识别 `sluice_gate`/`wetland`/`branch`；`paths[]` 读取 `id`/`lane_ids`/`cells`/`exclusive_cells`/`length_steps`；`report.special` 读取 `exclusive_bank_seats`/`max_shared_bank_coverage` | 绘制分流闸、湿地砖、双岸支路折线与独占格高光；动态按 `branches[].lane_ids` 对 `report.heat[].by_actor[actor].cover` 实时算双岸覆盖差，展示 `W3` 换闸 `switch_tick` |
| `dual`（Q06 双筐） | `markers[].type="basket"`（`id="basket-1"|"basket-2"`、`cell`/`facing`/`hp`/`max_hp`/`lane`）；`paths[]` 按 `goal`/`lane` 关联 `cells`；`scene.home.targets[].world_rect`、`avoid_cells`、`skin_id=null` | 按真实 `world_rect` 渲染双独立萝卜筐（无单仓皮肤时皮肤栏提示「双筐模式（无单仓皮肤）」），双色绘出各自来路并计算双顾/单顾守位 |
| `escort`（Q07 七站护送） | `stations[]`（零基 `index: 0..6` 转玩家一基 `1..7`、`name`/`distance_px`/`progress`/`wait_ticks`）；`ambushes[]`（`wave`/`at_tick`/`warning_tick`/`cell`/`enemy`）；`markers[]` 识别 `escort_stop`/`escort_ambush`/`escort_home`；`paths[]` 绘制 `escort-route` 与 `warehouse-bypass`；`report.special.escort_stations[]`（`near_feet`/`segment_feet`/`ranged_feet`） | 绘制菜车主路、仓库旁袭路、发车点、1–7 编号停靠站及全部伏击警报；点击任意站高亮真实 `near_feet` 与 `segment_feet` 预布防区并展示对应波次伏击 |
| `boss`（Q08 首领围攻） | `boss.{id,hp}`、`boss_lane`、`boss_wave`、`cleanup_wave`、`tactic`、`shared_tail_steps`；`markers[]` 识别 `boss_entry`/`boss_cleanup`；`paths[]` 识别 `boss_path`/`support_path`；`events[]` 识别 `boss_entry`/`cleanup_wave` | 按真实字段显示首领名/血量/入场波次（W6）与后续清尾波（W7，不出现「无清尾」），分色绘制首领主路与伴随支路并支持一键跳格定位 |

---

## 2. 趣味与奇物道路生产输入建议 (`production_roads_input.json`)

- 文件路径：[production_roads_input.json](file:///d:/code/rabbit%20new%20art/cute-/design/garden-guard/m45-gemini/production_roads_input.json)（`schema: "m45-gemini.production-roads-input/2.0"`）
- 历史原型全量基线保留在 [fun_curio_road_library.json](file:///d:/code/rabbit%20new%20art/cute-/design/garden-guard/m45-gemini/fun_curio_road_library.json) 与 [fun_curio_road_atlas.html](file:///d:/code/rabbit%20new%20art/cute-/design/garden-guard/m45-gemini/fun_curio_road_atlas.html)。

### 2.1 顶层结构
- `summary`: `60` 条生产候选（覆盖 `40` 个原型、`60` 个唯一规范指纹、`60/60` 全部通过未修改的 `tools/m45_route_geometry.choose_home(lanes, False)` 严格四向仓检验；`godot_live_battle_verified_count: 0`）。
- `before_after_revisions[]`（3 项）：完整保留 `M3A-I-BASE`、`M3A-P-BASE`、`M3A-R-V2` 原始坐标与修改前后对比，对应严格修订版为 `M3A-I-REV`、`M3A-P-REV`、`M3A-R-V2-REV`（零缩小仓体、零删合法守位、零放宽校验）。
- `top20_priority_picks[]`（20 项）：基于无标题盲测缩略图（[blind_63_roads_preview.png](file:///d:/code/rabbit%20new%20art/cute-/design/garden-guard/m45-gemini/verification_r2/blind_63_roads_preview.png)）精选的优先推荐 20 套。
- `candidates[]`（60 项）：每条固定包含：
  - `prototype_id`、`candidate_id`、`replaced_non_strict_original`
  - `paths`: `Array<Array<[x, y]>>`（15×8 整数绝对折点）
  - `entrances[]`: `{ lane, cell, xy, direction, location, initial_straight }`
  - `terminal`: `{ cell, xy }`
  - `recommended_home`: `{ cell, xy, facing, spur, strict_apron_ok: true }`
  - `suitable_regions`、`similarity_family`、`fingerprint`
  - `morph_bounds`: `{ symmetry_axis, max_translate_x, max_translate_y, allow_mirror_x, allow_mirror_y, allow_rotate_90, preserve_silhouette_rule }`
  - `repetition_weight`、`known_risks`、`blind_recognition_tier`、`top20_rank`
  - `validation_scope`: 显式声明 `godot_live_battle_verified: false`（几何验证不冒充 Godot 实机可玩验收）。

---

## 3. 六区 B2 景群组合生产输入建议 (`production_scene_clusters_input.json`)

- 文件路径：[production_scene_clusters_input.json](file:///d:/code/rabbit%20new%20art/cute-/design/garden-guard/m45-gemini/production_scene_clusters_input.json)（`schema: "m45-gemini.production-scene-clusters-input/2.0"`）
- 离线可视化图鉴：[six_zone_scene_atlas.html](file:///d:/code/rabbit%20new%20art/cute-/design/garden-guard/m45-gemini/six_zone_scene_atlas.html)

### 3.1 五类真实 PNG 资产明细（全部磁盘存在校验通过）
| 资产分类 | 唯一 PNG 数量 | 说明 |
|---|---|---|
| 实际景群成员 PNG（`cluster_member_unique_pngs`） | **94** | 实体成员 72 + 可部署底饰 23（共用 `prop_stump.png` 1 张） |
| 独立动态/氛围挂点 PNG（`dynamic_hook_pure_atmosphere_pngs`） | **7** | `spring_petal_cup`、`torch_atlas`、`firefly_core`、`s74_g250_red_squirrel`、`low_fog_ribbon_01..03`（另 1 个挂点复用成员 `hero_riverside_willow.png`；`94+7=101` 与上轮一致） |
| 六区环境底砖 PNG（`environment_tile_pngs`） | **18** | 6 区 ×（底图、路面、路边） |
| 六区默认仓库参考 PNG（`warehouse_reference_pngs`） | **6** | 6 区 × `default.png` 仓库参考 |
| 图鉴比例尺辅助 PNG（`atlas_preview_helper_pngs`） | **1** | `BigMouth_idle.png`（仅 HTML 图鉴尺标预览，不属景群成员） |
| **五类去重总计** | **126** | 全部来自既有登记 `game/assets/`，零未授权原画 |

### 3.2 每组景群独立读取字段（48 组全覆盖）
- `id`（`SP-01`..`AN-08`）、`region`、`scale_tier`、`main_priority`（1–10）、`placement_quota_per_map`、`exclusive_group`（如盛夏蓝屋互斥组 `summer_blue_roof_building`）
- `min_clear_area_wh`、`bounding_cells_wh`、`world_bbox_px`（基于 56px 格与原 `display_size` 计算的局部像素包围盒 `[min_x, min_y, w, h]`）
- `solid_cell_offsets`、`ground_low_cell_offsets`
- `transform_constraints`: `{ allow_rotate: false, allow_mirror_x: bool, allow_mirror_y: false, scale_locked: true, min_scale: 1.0, max_scale: 1.0, forbid_shrinking_fields_or_buildings: true }`
- `non_deformable_members[]`: 锁定不可变形主景/田地/建筑的 `locked_display_size` 与 `locked_footprint_cells_wh`
- `legal_substitutes`: 同区域、同占格、同体量合法替代别名表（48/48 组均有已验证真实目录替代项）
- `members[]`、`dynamic_hooks[]`、`occlusion_risk`、`placement_rules`
- 文件尾部 `consumption_example` 附 `AU-01` 锚点 `(1, 1)` 实例化为 `world_rect` 与 `footprint_cells` 的完整数据实例。

---

## 4. R3 新增：DOT 实战有效投影（`m45.effective-policy/3.1`）与待同步字段

审核工作台现已原生对接 DOT 更新后的 `/api/frozen`、`/api/generate`、`/api/edit`、`/api/item/<key>`、`/api/restore` 双视图响应（`row.raw` + `row.effective` + `row.data`）：
- **已同步消费的后端字段**：
  - `row.raw`：不可变历史冻结原稿（用于在「历史冻结」与「双版差异」模式下对照原射程、原 Q04 离路 4 格与原 Q07 伏击位置）；
  - `row.effective.schema`（`m45.effective-policy/3.1`）、`effective_id`、`rules_sha256`、`scope`；
  - `row.effective.native.actors[id]`：`original_radius`、`original_high_radius`、`radius`（−10%）、`high_radius`（保留高地 +32px）、`unlocked`、`cost`；
  - `row.effective.native.counterraid` & `scene.released_legacy_footprints`（Q04/Q22 绑真实出怪口、释放 8 格及果壳投手/掘地小鼹鼠高威胁组合）及 `goal.special.paths[].traversal_cells`；
  - `row.effective.native.ambushes`（Q07/Q18 含 `car_distance_px`、`distance_px`、`world_clearance_px`、`authored_progress`、`progress`、`cell`、`point`、`warning_tick`）；
  - `row.effective.report.heat`（缩 10% 射程后的真实逐格覆盖热图）。
- **缺失时的诚实降级**：导入旧版独立 JSON 或离线模拟样本（不含 `row.effective`）时，界面显式弹出「后端实战投影尚未同步」并列出缺失字段，绝不冒充已同步。
- **仍待 DOT 后续可选补充的只读字段**（当前缺失时一律显示「未验证（待Godot实测）」）：
  1. `report.natural_win` / `report.battle_receipts`：真实 Godot 自然粮策略胜负、终仓/菜车血量与首接敌实测；
  2. `report.perf_receipt`：真实 Godot 18/24 人原生窗口整帧 P95 / 推进帧 P95；
  3. `scene.groups[].cluster_id`（可选）：如直接回填 48 组景群库 ID（如 `SP-01`、`AU-01`），工作台「景观重复审核」与「300 关规划」可直接按主建筑互斥组做精确连关排重。

---

## 5. 复产与验证命令（零 Godot 启动）
- 打包审核工作台：`node design/garden-guard/m45-gemini/build_review_bundle.mjs`
- 运行官方验收脚本（含 Q04–Q08、Q01–Q30、有效投影与 300 关规划）：`node tools/check_m45_review_ui.cjs Q02 --generate`
- 运行第三批全量验收（24 图规则回归 + 90 图墙/盲看/审计 + 300 关规划 + 三分辨率与性能）：`node design/garden-guard/m45-gemini/verify_round3_workbench.cjs`
- 复产道路生产输入（只读保持稳定，勿擅改）：`python -X utf8 design/garden-guard/m45-gemini/build_production_roads.py`
- 复产景群生产输入（只读保持稳定，勿擅改）：`python -X utf8 design/garden-guard/m45-gemini/build_production_scene_clusters.py`
