# 守住萝卜田与桌边团子兔项目约定

- 只有用户在当前任务中明确要求构建、导出或打包发布版时，才运行发布构建。日常修改和任务收尾使用 `game/` 源码工程运行及既有检查，对话结束本身不触发构建。默认不执行 Godot `--export-*`、`tools/export_*.py` 或 `tools/package_*.py`，不生成 EXE、PCK、发布 ZIP 或独立运行副本。Godot 资源导入、无界面检查和源码测试照常执行。此约定优先于下方历史阶段的打包交付描述。

- 2026-11-16用户明确授权完整实现S5，并要求不试玩、不逐阶段询问。随后提供Claude、DeepSeek动漫参考，要求保留特征并按游戏风格重做；该美术修订覆盖原规划鲸帽/短发设定，见`research/garden-guard/s5/art_direction.md`。当前活动工程为S5，实际交付见`design/garden-guard/S5-交付报告.md`。交付后等反馈，不自行扩展S6。
- 默认审核S5：400图、35资源、191动画689帧、34 WAV。独立基线`tools/policy_garden_guard_s5.json`与对应S5实际登记冻结，不自动刷新。真实S4全工作区归档`backup/s4-before-s5-20261116`，旧现场使用`s4_frozen`闭包，隔离回归`tools/tests/s4_runtime_fixture.zip`；原S1–S4基线和发布包不改。以下旧阶段当前状态描述为历史上下文。

- 2026-11-12用户明确授权完整实现S4 PDF。当前工程为S4，范围见`design/garden-guard/S4-完整设计与开发文档.md`与`s4_plan.json`，实际交付见`S4-交付报告.md`。完整S4交付后等待实际反馈，不自行扩展S5。下文S3当前状态描述作为历史上下文保留。
- S4独立审核为`tools/policy_garden_guard_s4.json`及`research/garden-guard/*_s4.json`；默认检查S4。旧S3实际工作区完整归档`backup/s3-before-s4-20261112`，活动旧现场使用`s3_frozen`依赖闭包，隔离回归`tools/tests/s3_runtime_fixture.zip`。S1/S2/S3基线、包和原备份分支全部冻结。

- 开发依据：`design/garden-guard/执行入口.md`、同目录开发总纲、素材调用手册、`content_plan.json` 与 `asset_plan.json`。
- 当前工作区为 S3 扩展工程 `game/`，范围见 `design/garden-guard/S3-扩展设计与素材制作文档.md`，实际交付与验证见 `design/garden-guard/S3-交付报告.md`；S1／S2 报告、发布包与审核基线冻结保留。复用输入在 `research/shared-assets/`。不要把资源检查通过描述为游戏已完成。
- 用户于2026-11-09授权S2，2026-11-10明确要求完整实现S3 PDF，已授权S3全部范围；S3交付后等待实际反馈，不自行扩展。每阶段的逻辑、美术、桌边窗口、保存和发布包都须完整交付。
- 原游戏、旧设计与发布包已完整保存到 `backup/pre-garden-guard-cleanup-20261109`，快照提交 `8973c45`；不把旧代码和教程重新混入 main，不改写备份分支。
- 修改素材登记、Godot 工程、资源或导入流程前，阅读 `.cursor/rules/art-assets.mdc` 和 `tools/README.md`。
- 新用途以 `design/garden-guard/asset_plan.json` 为方案依据；状态为 proposed 的计划不是导入许可。S1 须建立独立的实际登记、审核基线与新增美术清单。
- `research/brown-bunny/legacy-baseline/` 和 `tools/asset_policy.json` 只保留历史素材审核事实；不能为消除报错而自动重建。S1／S2基线冻结；S3独立基线为 `tools/policy_garden_guard_s3.json`，实际登记在 `research/garden-guard/` 对应 s3 文件；默认检查 garden_guard/S3。旧现场通过 `game/scripts/garden_guard/s2_frozen/` 与 `game/data/s2_frozen/` 保留原规则。
- 每次涉及素材或工程的修改后，运行 `powershell -NoProfile -File tools/check.ps1`；存在工程时必须包含 Godot 资源检查。
- 新建工程或交付可玩版本时运行 `tools/check.ps1 -RequireGame`；缺少工程或引擎检查失败都不得作为通过。
- 修改检查器后运行 `python -m unittest discover -s tools/tests -v`，并用本机 Godot 运行 `tools/test_godot_checker.py --godot <引擎路径>`。
- 源素材与 ZIP 保持不变。不要混入其他作者素材，不把备用、预览或排除文件直接复制进工程；按新方案逐项审核。
- 业务状态先提交再播放表现；任何动画、粒子或跳过动画都不得重复扣粮、入库、结算伤害、发奖或推进种植。
- 默认 Godot Standard、GDScript、Compatibility，工程放 `game/`。本方案已授权布阵守护与桌边陪伴；不扩展到探索、繁殖、联网或未列出的内容。
- 修改文档、方案数据或素材路径后运行 `python design/garden-guard/validate_plan.py`；重新生成 PDF 时逐页检查。


## AI Game Studio 任务路由

- 游戏体验类任务默认由主 Agent 担任游戏总监，按需读取 `.agents/skills/garden-guard-studio/SKILL.md`。简单且明确的局部问题走快速模式。玩法体验、UI、动效和音效走标准模式。核心循环、跨模式经济、整体美术和复杂系统走深度模式。
- 收到“不好玩、太简陋、动作机械、帮我完善”等反馈时，先定位目标体验，核对 S5 和相关专项，按当前任务授权复现并找根因。低风险、可逆的局部表现可自主迭代。重大方向、正式经济／概率、存档、架构或玩法范围变更先请用户确认。当前任务禁止试玩时遵守该限制。
- 调用专业 Agent 依宿主能力和任务授权，单 Agent 可按 Skill 承担对应职责。共享系统单一负责人，实际 Windows 前台交互串行。体验工作同时提交工程与体验证据，缺失的证据明确标注。入口见 `design/garden-guard/ai-studio/README.md`。

