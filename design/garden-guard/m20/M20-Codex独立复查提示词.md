# M20 Codex 独立复查提示词

请在 `D:\code\rabbit new art\cute-` 当前工作树作为独立审查者复查《守住萝卜田》M20 联合收尾。先完整阅读根 AGENTS.md、`design/garden-guard/m20/M20-联合收尾与旧入口清理-DOT交接.md` 和同目录最新联合总报告、入口/素材退役清单、工程与实机证据。当前交付以实际工作树为准，保留 HEAD 及所有未提交修改，不 reset、clean、切分支、提交、导出或打包，不读取真实玩家档。

1. **唯一正式入口**：`game/project.godot` 默认 `res://scenes/garden_guard/campaign.tscn`；正常玩家入口根 `play.cmd`。验收只使用 `tools/play_fresh.cmd`、`tools/play_level.cmd Gxxx` 或正式专项隔离驱动，四个全新 APPDATA/LOCALAPPDATA/TEMP/TMP + `--test-user`。不以旧 `app.tscn`、preview、标题或内部 `bigmouth` ID 判断正式版本。实机验收使用 `game/tests/m20_formal_source.gd` 加 Python `tools/m20_source_gate.py` 核实实际节点/模型/艺术/渲染/地图数据与真正柯基，重跑旧入口及伪 preview 必须拒绝的负例。旧历史夹具必须明确身份，不计正式通过。
2. 核对历史启动器和运行副本删除清单：逐文件重算旧 Git blob SHA、原画/授权恢复来源、旧测试及动态跨模式正向依赖，确认留下的冻结/合法原件与仍有效依赖。检查现役工作台、审核器及新窗口文档无退役入口。不得按年代批量删除，不降低冻结审批或独立精确断言。
3. 只读运行 `python -B -X utf8 tools/m15_export_policy.py`、`tools/check_m15_formal.py`、`tools/m20_campaign_contract.py`；复核 M18 动态图集/商城/音乐和 M19/M19R 批准边界，新旧 delta 及漏项、篡改、退役回流反例。300关、2651波、52413选择前直接来敌和 G003 5/5/5/7 不变。不能把严格源码正清单通过称为发布包通过。
4. 从正式新档复查 G001–004、自愿进化、装扮、小院/桌宠/打字、九机台进入和返回、卡册翻页、纪念匣。满额/差1钱包责任记录、已存在 pending、重开与防重复实际核验，不碰真实钱包、不改经济/概率；毕业在真实胜利提交后出现，可跳过减动及回看，不能重复发币。受控 G300 末波不是自然300关通关。
5. G143 18/24人 W2/W4 使用实际正式关、真实推进同机短测；复核皮肤特效和新旧视觉。记录帧耗/P95/逻辑推进与呈现等待，不减画面、操作、怪量或守卫，不为性能修改已认可玩法。不能把旧 S5 FPS 当成正式版。
6. 完整审计可运行 `python -B -X utf8 tools/m20_joint_acceptance.py all --godot D:/godot/Godot_v4.7.2-stable_win64_console.exe`（独占串行槽）；稳定签名前后比对，保留失败原件。检查者的开发自测不得作项目方试玩或独立发行验收。不同 DPI/显卡、双屏、全局键鼠和长时实测未具备条件时明确待验。

请只列真实可复现问题、严重级别、具体文件/行号、复现步骤、对应证据与修改建议；区分历史失败、已修通过、现行新缺陷、未测。不要自动开发重大玩法、经济或音乐授权变更，不进入打包发行。
