# 守住萝卜田与桌边团子兔

## 当前唯一正式入口（M20）

- 玩家手动启动：仓库根 `play.cmd`。唯一正式项目是 `game/project.godot`，默认 `res://scenes/garden_guard/campaign.tscn`，个人档命名空间 `GardenGuard`。开发、测试禁止启动个人档。
- 开发试玩：`tools/play_fresh.cmd`（隔离自然新档）或 `tools/play_level.cmd G143`（指定关、正常成长夹具）。卡册、荣誉、柯基工具仅为专项预览。不要使用旧构建、`tools/play.cmd`（不存在）、旧 app.tscn 或 --preview 作为正式入口。
- 正式 QA 必须执行 M20 运行来源核验：每个实际验收进程在功能断言前调用 `res://tests/m20_formal_source.gd` 的 `inspect`，拒绝不符后终止，并独立验证回执。仅窗口标题、内部 bigmouth ID、另一次启动的截图不能证明当前场次。不得将旧 S5、历史候选、展示夹具或准备命令计作正式通过。详见 [M20 入口与来源](design/garden-guard/m20/M20-entry.md)。

## 项目资料

设计及验收记录在 `design/garden-guard/`。授权原件与声明见 `licenses/`、`THIRD-PARTY-NOTICES.txt`。

<details><summary>历史 S5 交付说明（只读备查，不是当前源码或试玩入口）</summary>


历史发行版（2026-11-18）S5 1.4.1。守卫落位后固定，准备期可全额返粮撤回再招募。五种花园小游戏更新，入口为 `builds/garden_guard_s5_arcade/GardenGuard.exe`，完整包为 `builds/garden_guard_s5_arcade_windows.zip`。

历史版本的 EXE 可以从对应的发布 ZIP 解压后运行。S5 fix1–fix5 和多路防守版以 ZIP 归档，下面列出的是它们原来的解压路径。

上一发行版（2026-11-17）：S5 1.4.0流程与百关修订，入口builds/garden_guard_s5_campaign100/GardenGuard.exe，完整包builds/garden_guard_s5_campaign100_windows.zip。修改25项流程/反馈/布局问题，新增100个独立可编辑地图与游戏内编辑器；前40关两路、41–70关三路、71–100关四路。表格见design/garden-guard/S5-流程审查与100关总表.html，规则与验证见S5-流程与百关修订.md。原经典12关、存档和已有发行包保留。

2026-11-17提示与启动修复：`builds/garden_guard_s5_fix6/GardenGuard.exe`及`builds/garden_guard_s5_fix6_windows.zip`（1.3.6）。提示框采用奶油底与棕色圆角边框，随内容调整宽高；启动恢复大窗口、小院或桌宠，修复初始化最小化事件导致隐藏到托盘的竞态。验证见`design/garden-guard/S5-fix6-修复报告.md`。保留共享工作区的多路防守修订，旧发布包不覆盖。

2026-11-17多路防守修订：取消A/B布局选择和收费改道，保留上下两路，每波同时开始出怪，由玩家自主布阵。独立入口为`builds/garden_guard_s5_multilane/GardenGuard.exe`，完整包为`builds/garden_guard_s5_multilane_windows.zip`，说明见`design/garden-guard/S5-多路防守修订.md`。旧中途战斗保持原出怪队列，旧发行包保留。

2026-11-17前一版体验修订：`builds/garden_guard_s5_fix5/GardenGuard.exe`及`builds/garden_guard_s5_fix5_windows.zip`（1.3.5）。小院首页精简、管理内容分类；陪玩扩充为五种；桌宠默认安静待机，提示加底板，完整播放摸摸和直接喂食。操作与验证见`design/garden-guard/S5-fix5-修复报告.md`。原S5与fix1–fix4包保留。

当时的 `game/` 为完整S5（GG1.3.0-s5）：三个窗口、12路网配方与上下两路、四类目标、五工具、八伙伴及完整生活动作、10改造、22改良、24心愿、四料理、五种陪玩、32口味记录与schema5兼容存档。两位新伙伴按用户提供的动漫形象参考改绘。

直接运行 `builds/garden_guard_s5/GardenGuard.exe`，或解压[Windows发布包](builds/garden_guard_s5_windows.zip)。[操作说明](design/garden-guard/S5-操作说明.md)与[实际交付报告](design/garden-guard/S5-交付报告.md)记录玩法、自动验证及未验证项。本轮未人工试玩；S1–S4包、报告、审核与隔离样本冻结保留。

- design/garden-guard/：当前唯一玩法设计与实施依据。
- research/brown-bunny/：原ZIP、原图、来源、全量图库与历史素材审核事实。
- research/shared-assets/：复用的字体、许可与原创声音。
- [第三方声明](THIRD-PARTY-NOTICES.txt)记录 Brown Bunny 署名和 KuroCat 源码许可。
- research/garden-guard/s3/、s4/：各阶段新角色母版、动作源、候选、实际提示词、处理记录与成品。
- tools/：素材检查、故障回归与音频生成，详见tools/README.md。
- AGENTS.md与.cursor/rules/art-assets.mdc：新方案的项目约定。

旧游戏、旧设计、试玩记录和全部旧发布包已保存在backup/pre-garden-guard-cleanup-20261109分支，提交8973c45。main不混入历史玩法；需要时可从快照查阅或在独立目录恢复。Git快照不包含被.gitignore排除的临时缓存，也不包含Godot保存在用户目录的个人存档。

没有重写Git历史，备份分支保持不变；实际S3未提交工作区另完整保存在backup/s3-before-s4-20261112。默认严格检查为 `powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎路径>`；S4正式模型、战役、原生视图和冻结回归见tools/README.md。资源检查、自动可解性、代理真实操作与用户体验反馈分开记录。S4交付后等待用户实际反馈，不自行扩展。
### S5 历史交付

2026-11-16：活动工程为GG1.3.0-s5。完整发行包见`builds/garden_guard_s5_windows.zip`，解压运行GardenGuard.exe并保留GardenGuard.pck。操作、范围、自动验证和未验证设备见`design/garden-guard/S5-交付报告.md`及`S5-操作说明.md`。本轮按用户要求未进行人工试玩。Claude、DeepSeek采用用户提供的动漫形象参考重新制作。旧阶段包与审核保持冻结。


</details>
