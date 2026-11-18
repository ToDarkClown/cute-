# 新方向文档包

当前发行版（2026-11-18）S5 1.4.1。五种花园小游戏和守卫选中操作更新，见《S5-小游戏与守卫操作修订.md》。Windows 包为 `builds/garden_guard_s5_arcade_windows.zip`。

当前发行版（2026-11-17）：S5 1.4.0流程与百关修订，入口builds/garden_guard_s5_campaign100/GardenGuard.exe，完整包builds/garden_guard_s5_campaign100_windows.zip。修改25项流程/反馈/布局问题，新增100个独立可编辑地图与游戏内编辑器；前40关两路、41–70关三路、71–100关四路。表格见design/garden-guard/S5-流程审查与100关总表.html，规则与验证见S5-流程与百关修订.md。原经典12关、存档和已有发行包保留。

2026-11-17玩法修订：取消A/B布局、切换收费和教学；上下两路每波同时出怪，由玩家自主布阵。当前入口`builds/garden_guard_s5_multilane_windows.zip`，规则与验证见`S5-多路防守修订.md`。旧计划JSON/PDF保留历史身份，此项用户反馈覆盖其中的A/B设计。

2026-11-17：当前修复发行版为S5 1.3.5，入口`builds/garden_guard_s5_fix5_windows.zip`；小院分类、五种小游戏、桌宠可读性与动作修复见`S5-fix5-修复报告.md`，操作说明同步更新。

2026-11-16实施补记：用户已授权并实施完整S5，实际状态以`S5-交付报告.md`、`S5-操作说明.md`及S5实际登记为准；Claude/DeepSeek按随后用户提供的参考改绘，覆盖原规划造型。计划JSON保留计划身份，原PDF保留合同历史，不代表新增素材已批准。发行入口为`builds/garden_guard_s5_windows.zip`，当前默认审核S5。以下文档编制时态作为历史说明保留。

- `S5-完整设计与开发文档.md` / `.pdf`：完整S5设计，覆盖三个窗口、12套路网、目标与工具、大卡片、DeepSeek/Claude和八位伙伴生活动作。本轮只写文档，当前可玩工程仍为S4，不设小试玩版阶段。
- `S5-素材制作与调用手册.md`、`s5_asset_plan.json`：188图只读继承、212图与12音效待制要求、16份新增动画资源的逐项用途与路径；计划不是实际登记或导入许可。
- `s5_plan.json`、`s5_s4_snapshot.json`：S5精确数据与实际S4只读设计输入。`build_s5_documents.py --check`仅核对文档/数据一致性和旧文件哈希，不代表S5游戏验收。未来完整开发指令见S5主文第21节。

- `S4-完整设计与开发文档.md` / `.pdf`：完整S4冻结设计，保留原立项文字；完整实际实现与验证见`S4-交付报告.md`，使用见`S4-操作说明.md`。
- `s4_plan.json`：S4精确计划；`s4_s3_snapshot.json`保存实际S3工作区的只读设计输入。`build_s4_documents.py --check`核对计划，非S4游戏验收。

本目录保存“守住萝卜田为核心、可切换桌边团子兔”的设计与交付资料。当前S4实现、验收及包见S4-交付报告.md；S1／S2／S3报告、发布包与审核基线保留。旧骰子游戏完整快照仍在backup/pre-garden-guard-cleanup-20261109分支的8973c45。

- `S3-扩展设计与素材制作文档.md` / `.pdf`：已授权实施的冻结范围；“尚未实施”是原始立项状态，实际完成情况看交付报告。
- `S3-交付报告.md`、`S3-操作说明.md`、`S3-许可与制作名单.md`：实际实现、验证证据、操作和许可。
- `s3_plan.json`：S3拟定数值、守位、挑战队列及25项待制图像，不是正式审核基线。
- `build_s3_documents.py`：再生成S3文档与计划，追加`--check`只核对现有方案；实施后依据冻结S2内容核对，不把S3重新当作S2输入。

- `执行入口.md`：用户只需先发送S1指令，体验认可后发送S2指令。
- `守住萝卜田_双模式开发总纲.md` / `.pdf`：S1与S2完整范围、玩法、时钟、存档、工程与验收。
- `素材调用与登记规范.md` / `.pdf`：调用情形、54个原包文件、31项待制新图、29条动画的精确映射。
- `content_plan.json`：9关、3场地、45波、4伙伴、4来客、3作物与12项升级的拟定起始数据。
- `asset_plan.json`：来源哈希、尺寸、别名、目标路径、切帧及制作规格；不是当前活动素材登记。
- `阶段交付清单.md`：两个阶段的交付证据与尚未填写的用户体验记录。

生成与核对文档时，用本机可用的Python运行：

```text
python design/garden-guard/build_plan_data.py
python design/garden-guard/build_documents.py
python design/garden-guard/validate_plan.py
```

前两条只生成本目录的方案数据、附录与PDF，不生成游戏、美术或新审核基线。PDF生成需要ReportLab、Pillow、微软雅黑与宋体；可使用Codex捆绑文档环境。第三条核对方案闭合、原图事实与文档一致性，不证明游戏可玩或用户认可。

`.generated.md`是附录生成中间源，已嵌入可编辑主稿。需要修改初始数据时在build_plan_data.py中维护，重新生成并核对；不要只修改JSON后让生成程序覆盖它。
# S4 已实现入口

当前实际交付为2026-11-12完整S4，见[S4-交付报告.md](S4-交付报告.md)及[S4-操作说明.md](S4-操作说明.md)。完整发行包在builds/garden_guard_s4_windows.zip。原S4设计PDF与计划JSON保留为冻结设计输入；新增美术实际登记和验证证据独立保存。下文历史阶段说明不覆盖S4交付事实。

