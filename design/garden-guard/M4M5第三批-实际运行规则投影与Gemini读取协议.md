# M4/M5 第三批：实际运行规则投影与 Gemini 读取协议

**适用范围：隔离 Q 地图，不是正式 G 关表。** 候选原件用于复产、编辑、保存；审核显示与试玩使用从原件派生的当前规则。不要从已有存档、静态图片、旧报告或原文件的 report.actors 推断今天的实际射程。

## 审核器怎么读

- `GET /api/session` 的 `frozen` 保留。打开 `POST /api/frozen {"qid":"Q04"}` 后，`top[i].key` 仍为原件历史键；`data` 默认是当前显示，`raw` 是有原始签名的不可变候选，`effective` 是规则投影。要对照历史可传 `"view":"raw"`，或 `GET /api/item/<key>?view=raw`；不要把二者混在同一层。
- `POST /api/effective {"key":"…","original_range":true}` 仅关闭射程试验以作对照，不把入口、伏击等已修问题改回旧版。POST 继续使用审核器会话 token。编辑或保存仍传原来的 key，不用显示对象的散列。显示副本特意去掉原签名，并标记 `view_only`。
- 实现：`tools/m45_effective.py` 与 `game/tests/m45_effective_rules.json`。构建签名包括版本 `m45.effective-policy/3.1`、原候选 canonical digest、原参照 digest、规则文件 SHA 和投影源码 SHA；`effective_id` 覆盖当前内容及这些来源。原文件并不因审核或试玩而重新签名。
- 旧 Q01–Q08 的三优仍可读取原件；用独立版本的 Q09–Q30 注册，不改写旧 24 张。新产 Q22 和带 `brief.runtime_rules=effective-v3` 的新产 Q04 在承载计算**之前**替换对应南组敌种，而非排完旧敌的队列才换皮。已归档 Q04 不改旧队列时序，另外用实际鼹鼠速度、体宽再校验初段压力。

## 字段口径

| 读取路径（相对 effective） | 说明 |
| --- | --- |
| `native.actors[id]` | `radius/high_radius` 为实际普通/高地半径，单位 px；`original_radius/original_high_radius` 为旧范围；`unlocked/cost` 为本图实际可招与粮费。八位守卫的基础半径按 `round(旧半径×0.9)`，保留高地原加成；计算是幂等的，不能在客户端再乘 0.9。 |
| `native.entrances` | 真实物理入口，一项可对应多条逻辑 lane；`cell/point/lanes` 直接可画。不用把支路总数当入口数。 |
| `native.pad_cells/free_cells/unobscured_free_cells` | 分别为所有合法脚格（含可开格）、初始可立即部署、初始可立即部署且未被景物视觉/点击审计标记。另有 `seals/treasure_cells/high_cell`。兼容展示的 `data.scene.free_cells` 是含可开格的原语义；**要展示开局真能放的格，用 native.free_cells**。 |
| `goal.special.markers/paths/events` | 保留既有展示结构。反攻窝 marker 的 cell/point/footprint 对应真实入口 ，不再占用路外 2×2；`paths[].cells` 是末端接点，`traversal_cells` 是按仓→窝顺序的整条路（道路格号）。波次与标签沿用真实决策事件。 |
| `native.counterraid`、`wave.waves[wi].branches` | 每个窝的敌种、波次、数量/标签、入口格和 lane。分支矩阵直接删除所选窝的标签，撤 2 只，不补回；其他单位、时序及原有预警保留。旧 Q04-A 入口格 17、75，分别果壳投手、掘地小鼹鼠。 |
| `native.ambushes`、`native.wave_spawns` | 每次护送伏击按本图真实路线弧长和那一波的车型速度、起停站推算。用 `wave+source_index` 标识敌人；用 `spawn_index` 定位最终队列，用 `point/cell/progress` 画实际落点。旧 `authored_progress` 仅供对照。预警 60 tick（3 秒），不得按单一 tick 覆盖同波另一条预警。 |
| `report` | 当次射程的实际路段覆盖、热图和阵地选择筛查。反攻另附有效援军和各拆窝分支的物理入口承载；护送、水闸有专项战术检查。若历史图未满足今天的筛查，将记 `special.current_screen_rejection`，不偷偷改图。覆盖/容量估计不代表能通关。 |
| `hints` | 初次准备展开，开战收为悬停图标；必须操作的拆窝选择仍展开。 |

**前哨兼容（Q02/Q25）**：旧前哨候选沿用 `data.goal.outpost`（与 `data.route.outpost` 一致），不依赖 `goal.special.markers`。字段 `point/cell/lane/progress/face/facing` 分别给出真实点、脚格、路径、弧长进度及面向敌源的方向；`guard_feet/approach_feet` 是两侧支援与来敌前段的候选脚格，和 `effective.native.free_cells` 取交集才是初始可用位置。Q25 的三图均具备上下两侧免费支援脚格。为保护已生成候选和生产版本哈希，沿用该真实结构，暂不重签冻结候选。

格坐标 15×8，零基 `cell=y*15+x`；世界坐标与棋盘一致，格距 56 px。车距包含弧长 `clearance_px` 和直线 `world_clearance_px` 两个量，弯路不可混用。

## 原生防漂移

保留 `tools/play_m45.cmd`；单图命令 `python -X utf8 tools/play_m45.py Q07-A`。每次工具先验证原件并复制 `candidate.json`，再以当前档生成独立 `effective.json`，分别传 SHA；不写原冻结。隔离 Godot 开场回读真实模型，对比 8 人射程/可招/粮费、初始脚格/封格/宝物、各物理口、每波刷怪行、反攻/护送实际绑定。散列、候选、档位或回读不符，拒绝该局并给出字段；不会降级成“照旧展示”。
原版射程试玩：`python -X utf8 tools/play_m45.py Q07-A --original-range`。单实例、隔离运行和退出确认仍走原入口。证据目录是当局程序输出的 `tmp/checks/m45-Q*-*/`。

## 本专项证据与边界

### 最终 90 图注册、旧档与 API 复核

- 注册层：`game/tests/m45_frozen/index.json` 保留原24图；`index-v3.json` 注册新增66图。公开合并后的 session 返回 30 组、90 张，每区 15 张；未知 Q31 返回 HTTP 400。
- 真实本地审核器接口共 212 次请求，90/90 成功（含预期 Q31 拒绝），每张的当前展示、原件回读、原射程对照均核验。使用同一试玩启动函数分别生成 180 份当前/原射程快照，逐字节和后台返回的投影一致，并逐个校对候选散列、原模型参照散列、规则档、半径/高地、脚格、封格、宝物、物理入口、所有直接波量及特殊绑定。全部90张原件测试前后 SHA 不变；其中旧24张还与第三批开始时的专项历史 SHA 一致。
- 各六类特殊机制均各有6图。Q25 三图上下均具真实免费支援格；Q04/Q22 采用两真实入口、其签名波表的实际队列再校验；Q07/Q18 八个真实伏击每图均保留3秒预警，六图最低车辆直线距离均超过79px；水闸两真实口四逻辑线，双筐保持两个目标；无本轮重新评估的静态筛查失败标记。
- 完整证据：`tmp/checks/m45-effective-final-1798125464966669000/{summary.json,http.json,rows.json,sidecars/}`。单独可复验入口：`python -B -X utf8 tools/tests/check_m45_effective_registry_http.py`（仅本地 HTTP/快照、全新隔离环境、无浏览器、无 Godot，结束关闭临时服务）。
- 这些是 API/规则/真实启动侧车检查，不是原生对局、视窗质量或性能通过；实际原生结果参见整批 QA。

### 此前专项与原生入口证据

- 隔离 Python：`tools/tests/test_m45_effective.py` 九项通过。24 张历史图每图两种射程，真实原件字节前后未改，逐图证据 `tmp/checks/m45-effective-1798125104458113800/old24-audit.json`，同目录 `unittest.log`。Q04 三图各释放 8 个旧窝占格，拆任一窝后保有至少 15 只；初段同口同 tick 及固定有效队列的无外力严重重叠为 0。Q07-A 八次实际投影的车辆弧长距离为 120、120、120、112、160、112、160、112 px。
- 真实本机 HTTP 审核器（不打开浏览器、不启动 Godot）：Q04 与 Q07 共 6 张经 /api/session、/api/frozen、/api/item?view=raw 和 /api/effective 原射程实调，当前/历史确实不同、key 可回读，临时服务已退出；逐图见 `tmp/checks/m45-effective-api-1798125197532694500/http-receipts.json`。
- Godot 模型启动证据：Q04-C `tmp/checks/m45-Q04-1798124947061567000/m45_battle.json`，Q07-A/B/C 分别 `tmp/checks/m45-Q07-1798124967969703000`、`m45-Q07-1798124990363953100`、`m45-Q07-1798125012931258100` 的同名报告，complete=true、零失败。该组只证明原生模型与机制回读，不是通关、窗口摄录或项目方试玩。
- 已保留失败：第一次 Python 误以为每个伏击百分比都必须不同，实际落点可以合法重合于旧百分比，因此改为逐行核对本图弧长、车距、身份与预警，见 `tmp/checks/m45-effective-1798125078102499500/unittest.log`。旧原生波表另有 JSON 数值比较误报，原失败报告保留在 `tmp/checks/m45-Q04-1798124911567577500/`。这不等于每关通关或所有性能合格。
- 本文不声明 90 图平衡、原生窗口通过数或项目方真人验收；自然粮战斗、失败/重试、18/24 守卫压力及具体未测项以整批独立 QA 汇总为准。本改动未修改 Gemini 管理的文件。


### 2026-12-24 原生终审新增：目标展示文案版本 q-target-words/1

Q20-A 实际目标在左右两侧，但冻结文字沿用了原 G278 的“上方/下方粮筐”；Q22-A 第二个真实入口在右下，也不应标作“中窝”。此次没有修改旧24、新66及原签名、底本、生成源版本、正式目标、HP、lane、拆窝north/south键或出怪。新增 `tools/m45_target_words.py` 是展示层，不属于原生产组件指纹。

- 默认 `/api/frozen` 的 `top[].data.goal.special.markers[].label`、`data.route.special.markers[].label`、双筐的 `data.scene.home.targets[].label` 现在一致地按实际两目标位置派生左/右或上/下。保留 Lane 和 basket-1/2 的顺序，逆置时不会调换实际生命池。优势轴以棋盘像素/格坐标的绝对差判定，水平相等优先。受影响 Q06/Q20 各A/B/C，共6图。
- Q04/Q22 各A/B/C 共6图以“1号窝/2号窝”对应真物理入口编号，`data.wave.special.source_target_spec[].name/route` 与 native UI 拆窝按钮、地图标签同步；保留 north/south 内部键、投手/遁地真实敌人、援军数、队列。
- 最新投影的 `effective.presentation` 有 `schema:q-target-words/1`、`source_sha256`、`legacy_effective_id`、`targets[{id,lane,cell,name,label,route?}]` 及双筐 `pressure`。完整 `native` 和 `wave` 与上一版逐值相等；其中旧 native.label 仅为历史字段、显示请使用 targets 与 goal.special。新投影重新计算 effective_id/文件SHA，原冻结 source_candidate_digest 不变。
- 本地启动器默认写新展示层快照；Godot 额外对比真实双筐的 names/pressure、入口窝 name/route。旧研究快照允许读取；HTTP `POST /api/effective {"key":...,"legacy_labels":true}` 返回旧展示对照，不改原有 `original_range`。直接调用旧生产投影函数仍得到历史版本。

专项 `tools/tests/test_m45_target_words.py` 2项通过，包含12真实候选×2射程、两份投影 native 等值、原冻结及生产SHA、启动器sidecar字节和审核器视图标签。证据：`tmp/checks/m45-third-display-goals/1798127617864452000/target-tests.log`。原生Q20-A/Q22-A新版复验亦已分别完成19项与12项，0失败：`tmp/checks/m45-Q20-1798127655289412500/m45_play.json`、`tmp/checks/m45-Q22-1798127672112070800/m45_play.json`。同目录 `dual-04-combat.png`、`raid-02-choice.png` 可复查实际标签，Q22实测运行态route_marks正确且仍仅撤去选中窝2只。
