# AI Game Studio 交付记录

依据上一轮“评估游戏项目 AI 开发能力”只读审计补上任务路由、专业分工和隔离证据。工作区改动集中在以下文件，之前的工作树修改均保留。

## 文件清单

- `AGENTS.md` 末尾追加三条游戏任务路由。原有 S5、素材、存档和发布约定仍适用。
- `.agents/skills/` 新增 `garden-guard-studio/SKILL.md` 和 `garden-guard-playtest/SKILL.md`，分别定义体验任务的调查与调度、隔离运行与双重验收。
- `.codex/agents/` 新增 `garden-game-director.toml`、`garden-game-designer.toml`、`garden-art-director.toml`、`garden-game-feel-designer.toml`、`garden-economy-designer.toml`、`garden-godot-engineer.toml`、`garden-desktop-engineer.toml`、`garden-qa-playtester.toml`。
- `design/garden-guard/ai-studio/` 新增 [README.md](README.md)、[playtest.md](playtest.md)、本报告。集中索引 S5 现行和历史资料，登记审美和验收标准，提供上手和回退说明。
- `tools/studio_playtest.py` 增加隔离试验入口。复用工作台运行协议及 S5 专项，不改写工作台、测试、正式业务或素材登记。

## 外部参考与许可证

三个仓库都在独立系统临时目录拉取、静态阅读。项目保留重写后的工作流和清单原则，无上游代码、逐字模板、资产、安装器或运行时依赖。

- **codex-gamedev-kit**，`b9364a8c9b150599deb3d6665b64f2121d6bd20f`，MIT，2026 Donchitos / IlyasGameDev。参考 `onboard`、`creative-director`、`test-evidence-review` 的现状盘点、角色简报、缺失证据和独立验收。安装器会写入目标及同步角色，预置 Hook 和 Bash/YAML 工作流会增加指令来源。保留原生 TOML 和现有项目入口。 [仓库和该版本许可](https://github.com/IlyasGameDev/codex-gamedev-kit/blob/b9364a8c9b150599deb3d6665b64f2121d6bd20f/LICENSE)
- **godot-ai-skills**，`4770a8baf392bbf0437536e23e3701f66f659d7c`，MIT，2026 HBilal Khan。参考导演的阶段交接、玩法检查、HUD 可读性、运行中视觉检查、音频事件与混音矩阵。安装器有复制和删除目标目录的路径，素材脚本涉及凭据和外部 API，Viewport 脚本会调用 Godot。项目原有素材命令、专业 Skills 和工作台已经覆盖执行侧。 [仓库和该版本许可](https://github.com/hbilal9/godot-ai-skills/blob/4770a8baf392bbf0437536e23e3701f66f659d7c/LICENSE)
- **godot-indie-game-skill**，`fdd41e99c87b73cf544320284bf0b802b44deb8f`，MIT，2026 Haipeng。参考 `art-and-visual-qa.md` 和 `run_qa.py` 的启动、代表帧和人工画面复核。通用检查通过子进程调用引擎，旁支含脚手架及导出工具。以原有工作台及专项替代，补 Windows 合成和听感验收。 [仓库和该版本许可](https://github.com/ProfesseurHaipeng/godot-indie-game-skill/blob/fdd41e99c87b73cf544320284bf0b802b44deb8f/LICENSE)

## WorkBuddy 适配与角色调用

读取现有 Codex 用户和项目技能索引，并核读四份 WorkBuddy 原文。将 `game-design-theory` 的机制与体验因果、核心循环写入项目设计原则。将 `game-feel` 的事件分层、重心和回稳落到表现职责，避免搬入全局时间缩放、默认闪光和反馈数量指标。将 `game-ui-design` 的信息层级、最小目标窗口和输入可读性补到实际画面验收，操作标准沿用项目鼠标及桌面设定。将 `godot-windows-overlay` 的原生焦点、工作区、DPI、穿透及托盘验证适配到 S5，旧项目文档、暂停规则和 MCP 配置留在原处。四项均以项目语境重写，现有技能由 [角色索引](README.md#角色与已有技能) 引用。

主 Agent 接到体验类自然语言后承担 Game Director。明确局部任务使用快速模式和一个针对性检查。标准模式先看实际体验再按问题选择策划、美术、手感、工程或桌面，复杂体验优先交 QA 独立复核。深度模式按范围和风险分派，核心方向、经济、存档、架构或玩法范围由用户确认。共享模块单一负责人，真实前台串行，单 Agent 运行沿用同样的证据标准。

## Codex 配置与加载验证

- 本机 Codex CLI `0.171.0-alpha.13.2` 的 app-server 从项目根发现并启用了两个新增 Skill 与原 `garden-guard-card-ui`，扫描错误为零。CLI 的模型输入检查包含旧项目约定和新增任务路由。八个角色 TOML、相对链接和启动器语法均通过检查，AGENTS.md 的原有字节逐一保留。项目配置按官方仓库范围放置。 [Skills 发现](https://learn.chatgpt.com/docs/build-skills) · [自定义 Agent](https://learn.chatgpt.com/docs/agent-configuration/subagents) · [AGENTS.md](https://learn.chatgpt.com/docs/agent-configuration/agents-md)
- 非临时只读 CLI 会话实际启动了 `garden-qa-playtester` 并收到返回，活动记录包含子 Agent 的启动和结束。子会话的 Shell 因 Windows 宿主身份报错，Node 回退也退出，因此子 Agent 内 Skill 正文读入未验证。临时 CLI 会话先前因缺少 rollout 无法启动子 Agent。在只提供通用协作工具的宿主中，按项目技能和角色说明由单 Agent 执行，验收注明自审。
- `validate_plan.py` 为 21 通过、0 失败。验证范围为设计数据和来源事实。此次实际读入新 Skill 正文、按当前源码与专项证据完成下方静态演练，无游戏功能改动。

## Godot 隔离运行与证据

本机 Godot `4.7.2.stable.official.ed1daf0bf` 导入了 2,534 个工程文件的工作树快照。快照包含捕获时的未提交源码，证据见 `tmp/studio-playtest/battle-kl6g6v9a/` 下的 `run.json`。源码 SHA-256 为 `09d36ca097b1913731dc0d793d22a6dd0b9eeb32b8559de866209ef7ff45afd1`。单独验证了未跟踪文件复制、缓存排除、内容变更指纹、测试档案定向及可见运行互斥。

- **塔防预览**。复用已导入快照，使用工作台协议启动 G001、种子 42。记录到 1600×900、96 DPI，初始采集和命令触发共生成两张非空 Viewport PNG，以及事件日志和窗口报告。实际查看了准备阶段画面。证据位于 `representative/preview/`。
- **应用专项**。新增入口执行正式 `s5_app_test`，203 项断言中 52 项失败。报告包含 49 项生活动画断言、2 项 DeepSeek 高清资源断言和 1 项机台 HWND 可调整边框断言，布阵开波及切换状态检查未列入失败项。失败退出、引擎日志和截图均保留。此轮授权限于 Studio，失败未通过更改业务或测试消除。
- **桌宠专项**。在同一快照的独立档执行 `s5_pet_regression_test`，86 项通过、0 失败。覆盖 HWND、模拟摸头、模拟拖放和输入区域。观测样本约 144.2 FPS、P95 帧时间 8.63 ms。证据位于 `representative/pet/`。
- **机台专项**。在同一快照的另一个独立档执行 `s5_slot_test`，710 项通过、0 失败。覆盖固定派奖、演出、退出重进及钱包核对，保存了阶段截图。滚轮样本的常规场景 P95 为 8.10 ms，八线场景为 13.25 ms。证据位于 `representative/arcade/`。
- **运行限制**。较早的 300 秒和 420 秒冷导入触及限时，日志保留。启动器将隔离导入与可见专项分别限时，并优先直接调用原生引擎以便超时时结束窗口进程。同一快照复验串行进行，每项有独立测试档和报告。真实屏幕合成、物理鼠标穿透、完整托盘手工恢复、实际听感、玩家体验与长时／多屏比较均未验收。

## 三条模拟需求演练

这三条演练只检查调查、调度、方案和证据设计。以下候选原因要在各自体验任务里用实际画面、时序和输入复现。

### 泡泡龙看起来完成度很低

**标准模式，Game Designer 和 Art Director，按需由 Game Feel Designer 或 QA 复核。** 当前 `s5_bubble_test.gd` 已有预测路径、反弹、换弹、连消掉落、压顶及终局验证。顺着第一局从鼠标瞄准、看见下颗、反弹击中，到压顶警告和重开，核查玩家能否理解因果。重点验证三类假设，包括提示层级不清、落珠与声音让命中因果难以辨认、局末缺少明确下一步。以《Puzzle Bobble Everybubble!》的同色成组到清场作为循环对照，重点检查本项目自己的预测落点、连消因果和重开入口。验收固定同一开局种子，记录直射、反弹、连消、压顶、终局与重开，同窗口对比首次成功射击和重开的操作路径，专项核对实际落点、收益与状态恢复。 [TAITO 官方玩法资料](https://www.taito.co.jp/en/PBEverybubble/gamemodes)

### 桌宠动作太机械

**标准模式，Game Feel Designer、Desktop Engineer 与 QA。** 对照 V2.1 报告及 `s5_pet_life.gd`、`s5_pet_motion.gd`，调查循环节拍、自主行为间隔、姿势接缝、停足和摸头／抓放打断。先取同角色闲置 60 秒和摸头、抓放各一段，比较脚底位置、状态间隔、重心和落地回稳，也检查安静模式与多次打断。依据观察优先修正过渡、停顿和动作出现频率。实际桌面录屏核对透明、穿透、托盘、焦点与连续动作，用短时帧时间和较长重复采样验证开销及安静陪伴感。不同角色喜好留给用户试玩确认。

### 撕卡包的奖励反馈不够好

**标准模式，Game Feel Designer 与 Art Director；QA 核对事务，Economy Designer 只复核规则。** 对照正式概率表与 `s5_card_pack_test.gd` 的分层奖励、跳过和钱包测试。按撕包、翻牌、稀有卡出现、金币汇总和卡册去向观察，验证玩家能识别新卡、到手金币和后续用途。用普通、稀有、重复卡和净亏／净赚样本检查注意力是否被同时出现的数字、亮效与提示打散。优先调整焦点、音效和收尾时间，验收逐帧记录扣费、关键牌露出、钱包到账与结果显示。跳过、切出和重进需跟自然播放得到同样的卡册和余额。

## Token 开销与使用

首次载入增量估计为快速模式约 300–800 tokens，标准模式约 1,500–4,000，深度模式主会话约 3,000–8,000。数字为新增指引和相关索引的粗略量级，源码、工具回传、图像、模型输出及按需子 Agent 用量另计。默认只加载相关 Skill、专项、代表场景和证据摘要，完整日志留在证据目录。最多两轮自主体验优化。

从项目根打开新对话，直接描述反馈。如何启动隔离复验、证据怎么记录见 [试玩指南](playtest.md)。回退按 [维护与回退](README.md#维护与回退) 执行，并保留并行任务的工作树修改。
