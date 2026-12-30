# M20｜唯一入口、正式 QA 来源与旧启动器清理

## 从哪儿进入

|目的|入口|证据口径|
|---|---|---|
|玩家本人正常玩|仓库根 `play.cmd`|唯一玩家默认进程，使用本人档。QA 禁用。|
|开发者自然新档|根目录运行 `tools\play_fresh.cmd`|四目录全新、`--test-user`、加载 project.godot 实际默认场景。音乐条款由玩家自行选择；主动拒绝时不会生成游戏就绪回执。|
|开发者指定关卡|同目录 `tools\play_level.cmd G143`|正式装配＋指定关 C 档，单独标记 controlled-level。不能说是自然连关。|
|工作台|重新打开 `tools\game_workbench.cmd`|当前 300 关专区为正式源码受控地图预览；旧机制试炼为明确标注的 legacy，不是正式局。|
|专项预览|tools 下仅 M16R 柯基、M19 卡册、M19 荣誉共三个 play 展示快捷方式|控制状态、展示特写，不可签为整局验收。|

**不要运行**不存在的 `tools/play.cmd`、直接打开旧 app.tscn、启动旧构建或加 `--preview` 后称为当前主线。根 README 开头和 AGENTS.md 已同步。本轮不生成任何发行包。

## 如何阻止“看起来对，实际跑错”

1. 开局前 `tools/m20_source_gate.py:preflight` 从实际 project.godot、默认场景脚本挂载、签名资源索引和 300 图目录读取项目身份，而不是看窗口标题。
2. 进入后，由 **同一验收进程**在场景完成装配而非仅实例化时调用 `preload("res://tests/m20_formal_source.gd").inspect(host,app)`。失败应写出 issues 并终止，禁止跳过；只看另一个进程以前通过的报告无效。
3. 核对真实 current_scene、host 脚本、正式玩家标志/档、无 preview、装配的 app/model/art/战场 renderer、关号、候选 ID、真实脚格与已签地图片段、map/packet 文件摘要、柯基基础立绘和实际 SpriteFrames 战斗图集路径/SHA。内部键 `bigmouth` 不用改名，更不是失效判据。
4. 新的 M20 正式验收复用该函数；历史 M15 正式旅程及派生的 M16/M18/M20 验收在业务断言前也核验；Python 复核调用 `m20_source_gate.verify_live(receipt)`。它重读当前树而不是信任 OK 字段，严格拒绝 controlled-level / controlled-workbench、历史或无真实身份回执。工作台和指定关受控窗口另产受控证据，不发自然进度标签。M19 模型/原生组件测试仍按各自夹具描述，不能由前置检查推导整局合格。
5. 原生正负例：`python -B -X utf8 tools/run_s5_runtime.py m20_source_probe --visible --timeout 90`（GODOT_BIN 指向本地已安装的 4.7.2；设置独立 GARDEN_GUARD_REPORT_DIR，先确保没有任何 Godot）。实际加载旧 app.tscn 并伪造 preview、以及对真实宿主伪造 preview 均必须拒绝；恢复后再次验证。原生结果是开发者验收，不是独立 QA 或真人试玩。

## 实际删除和保留

[逐项删除原件及恢复信息](entry-deleted.json)：共 **24 个文件、12,463 字节**，19 个历史双击 .cmd 加 5 个仅供旧阶段手试玩的 .py；每项查明活动源码、测试、工作台、动态生成命令及 Python 导入后再处理，核对内容对应无修改 Git blob、登记物理文件 SHA256 与恢复引用。无目录清空，不修改历史证据。逐项 Git blob 可核实 LF 原稿，工作树文件摘要按实际换行记录。

- 19 个 .cmd：M1、M3、M3 第二批、M45、M67、M8–M14、M11 FX、M12 形态、rework/展示、T10 两种展示、T45；完整文件名以 JSON 为准。旧无依赖 Python：G017 寻宝、T3、T45、M11 FX、M12 形态。其历史报告、测试夹具和源素材均保留。
- 在役模块不按文件名前缀删。如 play_m14.py 提供隔离目录、Godot 定位、历史银行/精确恢复等工具，正式指定关、M15/M16/M19 检查依赖；play_m3.py 提供单实例、覆盖检查等；M1/M3/M45/M67/M8–M13 的受控历史 CLI 仍被真实回归调用。共有 14 个旧 Python 模块已阻止直接手动误启；裸点/仅关卡参数会在开窗前拒绝，有限的已命名诊断参数或显式 `--legacy-test` 才允许，输出始终标为 LEGACY TEST ONLY。
- 历史审图台保存 Q 候选、M67 导出、M9 养成对照仍提供**显式旧夹具**命令，保留参数语义。Q18-A、保存的候选文件、M9 profile/early-dual 绝不会被偷偷换作 G018 或其他正式关。工作台历史 S7/编辑器仍限专用对照。
- 历史 app.tscn 与冻结 S5 真实类、m14/generated、已购权益与旧 ID 保留。旧入口“退役”不等于删除所有命名较早的业务依赖。Gemini 的三个外部旧 QA 文件不在本仓，不修改他人原报告；它们的 app.tscn 实测今后不能签发正式结果。服务中候选版本文档不再提示旧双击命令。

## 旧场景的准入边界

旧 `app.tscn` 仍被大量历史组件夹具实例化，不能删除。它单独挂 `res://tests/m20_legacy_scene.gd`；真实 S5 业务和 M13 继承的 `app.gd` 原件不动。通过桌面 F6 或直接给出该场景路径，哪怕误加 `--preview`，也会在 S5 读取或写入进度前退出（码 78）。测试只在全部四目录独立、同一临时父目录、`user://` 位于隔离 APPDATA、`--test-user` 生效，而且是真实历史测试驱动或显式 `--legacy-test` 时放行。没有写死具体盘符或临时目录名，原历史程序不必改业务断言。正式发布正清单本来就不含旧 scene 和 game/tests。

## 复验命令（仅供开发；三项逐一运行，并确认上一进程退出）

```text
python -B -X utf8 -m unittest tools.tests.test_m20_source_gate tools.tests.test_workbench_formal
python -B -X utf8 tools/m20_entry_qa.py formal
python -B -X utf8 tools/m20_entry_qa.py legacy-reject
python -B -X utf8 tools/m20_entry_qa.py legacy-component
```

前一道离线检查为 12 项。后三道分别为原生正式新档、故意用只含测试档和预览参数误开旧场景、沿用原 M45-V5 的旧 S5 正常机制测试。所有负例也只用全新临时账户；不要用玩家档验证“会不会拒绝”。每次生成独立的 `evidence/entry-<case>-…/verdict.json`，不能将历史或单纯设置检查当正例。

## 本版本实测结果（Win10 / Godot 4.7.2 / Compatibility）

|项目|结果及范围|原始凭证|
|---|---|---|
|正式默认入口与同进程真实装配|11/11，G001 的 64 个部署脚格与签名包逐格一致；真实 F1 菜叶柯基图集、正式 M19 模型和 M14 战场渲染器均匹配，旧场景与伪 preview 被拒绝；Python 再读文件复签通过|[回执](evidence/entry-formal-20261230-155325-96d9aa/verdict.json) · [真实窗口](evidence/entry-formal-20261230-155325-96d9aa/formal-native.png) · [正负例及文件身份](evidence/entry-formal-20261230-155325-96d9aa/m20_source_probe.json)|
|直接选旧 S5 场景 + 仅 `--preview --test-user`|拒绝，预期退出码 78；隔离区除 Godot 日志外没有写入任何文件|[拒绝记录](evidence/entry-legacy-reject-20261230-155340-e13819/verdict.json)|
|旧 M45-V5 测试出现真实 S5 旧玩法|原断言未改，G001 合法付粮、首个 slime 实际产生；进入前写明 LEGACY COMPONENT。仅证明旧历史对照可用，不是正式角色/装备验收|[回执](evidence/entry-legacy-component-20261230-155346-5b927f/verdict.json)|
|退役启动器/现行引用|检查 2,058 个当前 game/、tools/ 及项目根活动源/命令文件；24 个退役文件名分别无剩余可执行调用，24/24 内容通过 Git 原件及换行映射逐字复原核对。历史说明与历史证据不改|[静态原件和引用复核](evidence/entry-static.json)|
|启动器与工作台离线检查|8 个防误跑＋4 个工作台测试通过；`play_fresh`、G143 指定关均生成独立准备清单；准备本身不等于原生试玩|见上述 Python 命令及静态回执|

三次引擎独立四目录、逐项确认退出，全部没有引擎错误。最先一轮探针的旧场景负例因为故意不进入 SceneTree，构造函数新建但未挂到父节点的 Tooltip 在退出时泄漏；当时的报告不算通过，[失败样本](evidence/entry-native-01/)保留。修复仅由负例夹具释放其创建的对象，之后上述三臂全绿。正式游戏的对象回收、业务/素材未为过检查改变。

本专项没有启动真实个人存档或旧安装包；没有测试其他 GPU、长时稳定性或由项目方本人操作，也没有把受控展示写为独立 QA。工作树后续改动后，按同一命令重签，不要复用旧截图。

## 开发指定关实际故障与修复：旧 C 档成长见证

追加真实入口冒烟发现 G143 原本无法打开（并非地图或战斗故障）：

- [首次失败](evidence/entry-level-command-20261230-161219-b0dc4b/)：已正常执行 287,000 金币成长购买并结余 270,750，但是 M67 历史见证仍使用旧价格，预计 284,400 / 273,350。M19 对解锁门槛 G100 及之后的战斗天赋和伙伴专精逐阶八折，按原策略会选择新的等级，旧见证因此正确拒绝，旧入口被卡住。
- 保留原 M67 文件、52% 均衡预算、32% 专精预算、基础／章末收益模型、原解锁与真实付费逻辑。新增独立计算器 `tools/m20_level_growth.py` 与 QA 专用 `game/tests/m20_level_growth.json`，300 张关卡分别计算正确的档案、余额及每笔购买。不改正式金价、关表、奖励、存档。独立复产命令 `python -B -X utf8 tools/m20_level_growth.py --verify` 已通过。
- 仅修改指定关／工作台共用的 `campaign_level_fixture.gd`。正式成长值、所有 ranks、逐笔 id/gate/rank/cost/after、原解锁、实际耐久保存路径均核对；JSON 数字 int/float 表示不同使用等值整数核对，**不放宽业务结果**。第二次运行找到该明确的数值表示差异而拒绝，失败保留，最终第三次真实进入 G143。
- G143 经真实已持久化的 30 笔购买，实际成长支出 **287,000**、余额 **270,750**、21 个天赋/专精项目，和独立价格见证完全一致。此为受控 C 档，不是项目方自然攒出的金币或通关记录。

|追加端到端入口|结果|
|---|---|
|开发自然新档命令 `play_fresh` 的真实命令构造及观察脚本|[G001](evidence/entry-fresh-command-20261230-161204-cb1551/verdict.json) ，实际配置默认、64 脚格，真实当前源签字；回执输出、隔离退出均 OK|
|开发指定关命令 `play_level G143`|[G143](evidence/entry-level-command-20261230-161439-e4c3f7/verdict.json)，43 脚格、逐笔成长复核，controlled-level 明确不能用于自然验收|
|当前工作台命令生成与真实运行 G143|[G143](evidence/entry-workbench-command-20261230-161455-bdb672/verdict.json)，43 脚格、10 波、相同成长，收到实际工作台 report.json 和 close 操作，controlled-workbench 独立签字并拒绝自然身份|

复验命令：`python -B -X utf8 tools/m20_entry_qa.py fresh-command`、`level-command`、`workbench-command`（各次均先确认引擎实例清零）。这三项为真实入口命令的无窗短测，使用各自预先模拟已确认音乐条款的新 QA 画像，不宣称真人点开窗口或真实用户确认条款；不启动个人 `play.cmd` 或已装包。
