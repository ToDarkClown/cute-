# 素材与文档检查工具

## 当前唯一正式入口（M20）

- 玩家手动启动：仓库根 `play.cmd`。唯一正式项目是 `game/project.godot`，默认 `res://scenes/garden_guard/campaign.tscn`，个人档命名空间 `GardenGuard`。开发、测试禁止启动个人档。
- 开发试玩：`tools/play_fresh.cmd`（隔离自然新档）或 `tools/play_level.cmd G143`（指定关、正常成长夹具）。卡册、荣誉、柯基工具仅为专项预览。不要使用旧构建、`tools/play.cmd`（不存在）、旧 app.tscn 或 --preview 作为正式入口。
- 正式 QA 必须执行 M20 运行来源核验：每个实际验收进程在功能断言前调用 `res://tests/m20_formal_source.gd` 的 `inspect`，拒绝不符后终止，并独立验证回执。仅窗口标题、内部 bigmouth ID、另一次启动的截图不能证明当前场次。不得将旧 S5、历史候选、展示夹具或准备命令计作正式通过。详见 [M20 入口与来源](../design/garden-guard/m20/M20-entry.md)。

## S5 支援怪上线后的关卡数值调整（2026-11-25）

主线 G001–G100 和经典／挑战 L01–L09、C01–C03 的新出征读取 `game/data/s5_battle_tuning.json`。波次预告、地图编辑器、工作台的内置关卡信息和战斗共用同一出怪队列。新关按独立的数值版本保存生命、攻速和出场表，旧战斗快照保留原数值。

- G005、G008、G022、G041、G053 各用一波引入投筐、加速、降攻速、治疗、冻结。后续高压波把多种支援效果分到不同入口。G060、G080、G100 各增加一轮分路缓冲，主线共 519 波。
- 第 61 关起加强终波，章末终波的出怪更紧。双仓和护送主线开局多 1 粮。硬壳史莱姆保留 50% 物抗，术式守卫加伤，蘑菇扩大溅射，前排和后排提高了生命余量。
- 摇杆老虎机、跑灯水果机、萝卜卡包采用当前的怪物立绘和名称。符号索引、卡牌 ID 和金币规则继续沿用，已有收藏可读。

关卡安排参考《植物大战僵尸》逐步引入机制的做法。阵容克制参考 Ironhide 的物理与术式分工。对控制时长与高密度组合的调整参考 Ninja Kiwi 对连控的处理。 [George Fan 的 GDC 分享](https://www.gdcvault.com/play/1015541/How-I-Got-My-Mom) · [Ironhide 护甲说明](https://support.ironhidegames.com/support/solutions/articles/4000223666-armor-types-breakdown-kingdom-rush-battles-guide) · [Ninja Kiwi 平衡说明](https://store.steampowered.com/oldnews/?appgroupname=Bloons+TD+6&appids=960090&feed=steam_community_announcements&enddate=1672560000)

复验使用 `s5_balance_campaign_test`、`s5_campaign_test` 和 `s5_battle_support_test`。波次与存档结构使用 `s5_campaign100_test`。小游戏使用 `s5_slot_test --visible`、`s5_arcade_deluxe_test --visible` 和 `s5_card_pack_test --visible`。通过 `python -X utf8 tools/run_s5_runtime.py <测试名>` 启动。

## S5 战斗状态、支援来敌与投筐怪帽饰（2026-11-25）

怪物技能说明见波次预告。角色状态图标可悬停查看名称和可计算的剩余持续时间。萝卜小铺的怪物分类可试穿四套新怪皮肤与四顶果壳投筐怪帽子。

两张 ImageGen 原画保存在 `research/garden-guard/battle_support/`。使用 Agent Sprite Forge 的 `assemble_frames.py` 去底和切格，再做角色局部网格形变、帧图集与双造型逐帧帽饰锚点。可用 `python tools/prepare_s5_battle_support.py <新暂存目录> --forge-scripts <已安装的generate2dsprite/scripts目录>` 复现。新增美术由 `tools/policy_garden_guard_s5_battle_support.json` 独立登记。

专项命令为 `python -X utf8 tools/run_s5_runtime.py s5_battle_support_test --visible`，覆盖替换波次、状态时钟、存档恢复、商城和实际画面取样。状态设计参考 Godot JRPG 的定时状态与属性修正方式。 [Agent Sprite Forge](https://github.com/0x0funky/agent-sprite-forge) · [Godot JRPG 状态系统](https://github.com/kuryart/godot-jrpg/blob/main/addons/godot_jrpg/docs/README.md)

## S5-2 战斗与百关回归（2026-11-21）

守卫、怪物、拦截、技能、天赋和100关516波使用独立的S5-2运行配置；原方案及输入快照保留在 `design/garden-guard/balance_v2/`。实装与证据入口为 `design/garden-guard/S5-战斗重设计实装报告.md`。

- `python -X utf8 tools/check_s5_balance.py` 核对运行属性、28个天赋映射和全部确定出怪队列；默认 `check.ps1` 已包含此检查。
- `python -X utf8 tools/run_s5_runtime.py s5_balance_v2_test` 验证真实拦截、抗性、分裂、护盾、存档回放和旧版解析；`s5_balance_skills_test` 验证实际技能结算与12组帧率／倍速轨迹。
- `python -X utf8 tools/run_s5_runtime.py s5_balance_campaign_test --timeout 1800` 验证两套阵容各跑完整百关，均不带补给和天赋。工作台的百关通关检查也调用这一正式模型脚本；报告保存在当前运行的独立目录。
- `python -X utf8 design/garden-guard/balance_v2/build_review.py --check` 只复现11月19日的原方案，不重新读取当前游戏覆盖原审计；运行配置检查使用上面的 `check_s5_balance.py`。
- 完成专项、百关与工程检查后，`python -X utf8 tools/record_s5_balance_validation.py --reports tmp/checks/s5_balance_final` 可归档逐关证据与源码哈希；它拒绝未完成、重复或缺少关卡的通关记录，并核对引擎错误日志。完整百关可以用 `--levels=G001,G002,…` 分批，归档时仍要求两套阵容各覆盖100关。

这些命令均使用源码工程和隔离用户目录，不导出、不打包，也不执行人工试玩。

萝卜小铺「场景装扮」提供56件皮肤。第一批26件配色由 `policy_garden_guard_s5_scene_shop.json` 独立登记。第二批为田地、种袋、主线仓库、运菜车和粮筐各添6种造型，由 `tools/build_s5_scene_models.py` 绘制并登记在 `policy_garden_guard_s5_scene_models.json`，含免费默认田地共43张图。种袋按当前作物显示对应图案，仓库、车和筐保留受损提示。商城窗口专项 `s5_shop_test --visible` 覆盖默认外观、预览、购买、实景显示和读档。

商城第二批修订为12顶专属帽、10顶共享帽款、8件发卡与发饰、3件悬浮配饰，游戏内共51件商品。旧披肩等商品 ID 和所有权保留，原服装槽的穿戴记录读档时迁移至头部槽。帽饰沿用角色动作，每个适用造型提供对应锚点。第二批独立审核位于 `policy_garden_guard_s5_shop_expansion.json`，完整素材检查为623张图片、41个动画资源、239条动画和858帧。

2026-11-20金币装扮商城：源码工程加入首批18件商品。原S5的400图与28张高清增量保持原批准，商城由`policy_garden_guard_s5_shop.json`独立审核162图与6个皮肤资源；当前完整检查为590图、41资源、239动画858帧。源码入口为主战场「装扮商城」，小院／桌宠菜单「萝卜小铺」。本轮不导出或打包。

商城专项：`python -X utf8 tools/run_s5_runtime.py s5_cosmetics_test`检查交易、磁盘恢复和未知子版本；`s5_cosmetic_visuals_test --visible`检查全部帧、配饰组合、真实配色渲染和桌宠边界；`s5_shop_test --visible`检查商城实际按钮、三模式试穿与保存失败重试。工作台「内容与素材 → 商城配饰锚点 / 遮罩」支持动作逐帧、锚点拖动、角度比例、上一帧复制、遮罩与配色预览、缺失扫描；只保存到`research/garden-guard/shop/anchor_draft.json`，不自动修改正式数据或刷新批准。详见`design/garden-guard/S5-金币商城与换装交付说明.md`。

## 本地游戏工作台

在 Windows 双击 `tools/game_workbench.cmd`，或在项目根目录运行 `python tools/game_workbench.py`。使用带 Tk 的 Python 3.10+ 和本机 Godot，其他位置的 Godot 可通过 `GODOT_BIN` 指定控制台可执行文件。

- **项目**显示当前源码、Git 改动、引擎和导入状态。可打开收藏关卡、重跑失败任务、备份自定义配置和清理运行记录。新工作区或同步素材后先点「导入 Godot 资源」。独立的「素材与数据检查」仍执行完整审核，不会阻塞导入。
- **场景复现**提供主战场、小院、桌宠快速启动与可保存的预设。**精确复现与模拟**可选择经典关或百关、种子、波次、阶段、窗口尺寸、伙伴和小游戏。`伙伴ID:守位编号` 可指定阵容，用英文逗号分隔。波次直达从指定波的测试准备状态开始。关闭直达后由正式模型逐波推进。暂停、步进、倍速和截图在工作台控制。
- **百关**支持搜索、筛选、地图图层、收藏、草稿差异、批量校验和现有地图编辑器。主编辑环境将草稿保存在 `tmp/workbench/profile/`。单关、整章和百关模拟报告记录条件、实际阵容、逐波粮食／伤害／漏怪和目标。重跑会从对应记录复用已保存的地图快照，执行当前源码。
- **内容与素材**检索游戏数据、资源别名、调用位置、登记和许可。动画检查器使用 Godot 的实际资源，可切换动作、逐帧或变速播放，以及并排对比 Claude 和 DeepSeek 的原版与高清动画。WAV 可单独试听，音效组合窗口可调音量并重放。
- **检查与日志**有独立检查和快速、完整、地图、战斗、窗口、迁移及旧版组合。会弹出游戏原生窗口的专项需要可用的 Windows 桌面。报告按本次运行保存，未完成的组合可从证据记录查看待跑项及重试失败项。
- **存档**复制样本后在本次运行的专用目录测试迁移、重读、备份恢复与重复领奖。恢复个人档以已验证的文件哈希为依据，确认后先备份当前存档。退出游戏和编辑器后再执行恢复。
- **性能与证据**可采样后期四路、高清人物、桌宠待机和多窗口切换等场景，记录帧时间分位数与 Windows 进程工作集。运行记录保存在 `tmp/workbench/runs/`。反馈可关联现场与截图、人工验收条件和复验状态。截图差异功能使用 Pillow（`python -m pip install Pillow`），包含透明度差异。
- **发布归档**读取已有包或收据，可核验 ZIP 的 CRC 与 SHA-256、隔离运行已解压的 Windows 发行版，并检查源码版本和执行发布前回归。发布构建按当前任务中的明确授权启动。

2026-11-19窗口与高清人物修订：S5原400图及冻结登记不变，高清母版重导入的28张动画条由`policy_garden_guard_s5_hd.json`独立审核，当前共428图。`prepare_s5_hd_life.py`可重建这28张增量，拒绝刷新已有批准。窗口采用固定像素初始尺寸，小游戏支持原生边缘缩放；本次仅源码验证，不运行导出或打包。详见`design/garden-guard/S5-窗口与高清人物修订.md`。

2026-11-18小游戏与守卫操作修订。原生回归为 `python -X utf8 tools/run_s5_runtime.py s5_arcade_deluxe_test --visible`，发布为 `python -X utf8 tools/package_s5_arcade.py`。

2026-11-17提示框与启动修复：`python -X utf8 tools/run_s5_startup_checks.py` 验证15组隔离启动与真实 HWND 状态，以及内容自适应提示；加 `--executable tmp/s5_native/GardenGuard.exe` 验证导出的同一程序。`python -X utf8 tools/package_s5.py --fix6` 要求源码、独立 EXE 的启动报告与导出收据一致，输出独立 fix6 包并保留旧包。

## S5实际入口（2026-11-16）

当前game/为S5。默认`powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎>`，核对400图、35资源、191动画689帧、34 WAV与真实启动。S5独立policy/catalog/图像/音频登记只批准实际字节，已有批准拒绝自动刷新；旧S1–S4不改。

自动模型/规则/兼容/战役用`python -X utf8 tools/run_s5_runtime.py s5_model_test`（分别替换s5_rules_test、s5_compatibility_test、s5_campaign_test）。原生视图自动检查：`python -X utf8 -c "import sys; sys.path.insert(0,'tools'); from run_s5_runtime import run; run('s5_app_test',True,extra=['--preview'],timeout=180)"`。这些是自动检查，不是人工试玩或体验认可。

检查器回归：完整Python unittest、tools/test_godot_checker.py及tools/test_godot_checker_s5.py。冻结回归：run_frozen_s4_tests.py、run_s5_legacy_s3.py、run_frozen_s2_tests.py。S4归档、SHA/CRC、闭包和隔离包由prepare_s5.py保存。素材已批准后不再运行登记器刷新事实。

导出`python tools/export_s5.py`绑定源码与EXE/PCK；`python tools/package_s5.py`检查测试报告，独立运行目录版与解压ZIP的新档及真实S4现场，核验原档、CRC/SHA、来源收据和旧包不变。实际交付与未验证项见S5-交付报告.md。下文旧阶段入口仅作历史说明。

## S4实际入口（2026-11-12）

当前game/为完整S4工程。默认`powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎>`检查188图、19资源、61动画197帧、22 WAV与真实启动；独立policy/catalog/generated-art/audio登记后拒绝自动刷新。历史说明在下文保留，默认Stage现为S4。

2026-11-12反馈修复回归：`python -X utf8 tools/run_s4_runtime.py s4_bugfix_test --visible`。45项断言覆盖真实L01战斗、领奖按钮防重、结算关闭后进入L02并开战、固定出征入口、全部普通改良中文效果、跨关配置隔离、领奖队列磁盘恢复及提示框对比度。已纳入run_s4_tests.ps1及package_s4.py发布门槛，截图在tmp/checks/s4_bugfix_screenshots；实际鼠标提示框截图单独存为tooltip_actual_mouse.jpg。

正式模型/战役/原生窗口：`python tools/run_s4_runtime.py s4_model_test`、`s4_campaign_test`、`s4_app_test --visible`。分别2622、1016、77项断言；战役保存12基准、36词条和6精英轨迹。检查器变动另运行完整Python unittest、tools/test_godot_checker.py和tools/test_godot_checker_s4.py；S3冻结完整回归用tools/run_frozen_s3_tests.py，S2仍用tools/run_frozen_s2_tests.py。临时目录ACL失败必须正常权限重跑，不放宽审批。

tools/prepare_s4.py保存实际S3并创建冻结闭包，已有归档不重建；tools/build_s4_art.py只制作47原创SVG和7 WAV；tools/prepare_s4_sprites.py导入已生成的PNG；tools/register_s4_assets.py只允许首次独立批准。tools/export_s4.py绑定源与二进制哈希，tools/package_s4.py拒绝源码漂移，验证解压EXE/PCK新档与真实S3中途档、CRC/SHA和旧包未变。实际交付与未验证设备见S4-交付报告.md。资源检查不等于玩法或用户体验验收。

当前game/为用户于2026-11-10明确授权的S3扩展工程，实际交付见design/garden-guard/S3-交付报告.md。S1／S2报告、ZIP、审核事实和隔离回归样本保留；原旧工程仍完整保存在backup/pre-garden-guard-cleanup-20261109分支的8973c45快照。

## S3实际入口

默认检查为garden_guard/S3。`powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot <引擎路径>`核对110图、9角色加2特效、39动画115帧、15 WAV与真实启动。独立登记为catalog_garden_guard_s3.json、generated_art_manifest_s3.json、audio_manifest_s3.json；tools/policy_garden_guard_s3.json冻结新增事实、继承审核与S2运行快照哈希，不能自动刷新消除错误。

完整回归为`tools/run_s3_tests.ps1 -Godot <引擎路径>`：Python故障样本、历史/S1/S2真实Godot资源故障、S3错角色/错切片/错帧率/错特效、冻结S2完整模型和控制器，以及正式S3模型、12关零补给轨迹和视图。S3模型覆盖65536升级组合；视图检查1280×720、1920×1080、非16:9与大字号。它们不代替真实鼠标验收，实际操作另见validation/s3_window_checks.json。

tools/export_s3.py导出并记录源文件与EXE/PCK哈希；tools/package_s3.py只打包与该收据一致的已测试字节，解压后独立运行新档和S2现场迁移，校验CRC与SHA-256，不覆盖S1／S2包。S2完整工程从tools/tests/s2_runtime_fixture.zip隔离安装；活动旧现场通过game/data/s2_frozen及scripts/garden_guard/s2_frozen继续原规则。

prepare_s3.py生成集中配置；build_s3_art.py制作11 SVG和4短音效；prepare_s3_sprites.py、prepare_s3_effects.py整理内置image_gen实际输出。图像母版、动作源、候选、完整提示词、处理记录与成品在research/garden-guard/s3/。register_s3_assets.py只允许首次建S3基线，已经存在时拒绝自动重算。S2已有85图与11 WAV保持原哈希。

以下保留S1／S2历史工具说明。在当前S3游戏上显式指定旧Stage会拒绝新增内容，旧阶段回归使用隔离样本。

## 当前可运行的检查

```powershell
powershell -NoProfile -File tools/check.ps1
python design/garden-guard/validate_plan.py
```

第一条默认使用garden_guard/S2 profile，先保留原包148图与历史登记检查，再核对54 PNG、31 SVG和29动画。历史登记为research/brown-bunny/legacy-baseline/asset_catalog.json，同层asset_usage.md；原ZIP、原图和tools/asset_policy.json不重建、不改写。历史接口仍可用-Profile legacy；有新工程时旧profile不会认可新工程中的新增素材。

缺少game/project.godot时工程必须记为NOT_CHECKED，RequireGame必须失败。资源通过只说明资源与启动检查通过；不能代替玩法、窗口、保存和导出验收。

第二条检查新方案的来源哈希、切帧、S1/S2覆盖、关卡引用和文档一致性，不验证战斗平衡、美术成品或桌边窗口。

## 引擎和严格验收

```powershell
powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot '<godot_console.exe>'
```

可传-Python指定解释器，或用PYTHON_BIN；Godot可用GODOT_BIN或PATH。无工程时RequireGame必须失败；有工程时不得跳过引擎资源检查。检查先headless导入，再核对SpriteFrames来源、切片、顺序、FPS、循环和margin。报告在tmp/checks/asset_check.json。

默认-Profile garden_guard -Stage S2。实际登记为research/garden-guard/catalog_garden_guard_full.json，批准为tools/policy_garden_guard_full.json，新图清单为generated_art_manifest_full.json；检查29动画/75帧和实际场景启动。S1不带_full的三份登记冻结保留；在S2工程上强行指定Stage S1会拒绝新增内容，S1回归使用隔离的tools/tests/s1_runtime_fixture.zip（只含新S1源码，不含备份旧游戏）。

## 检查器故障回归

```powershell
python -m unittest discover -s tools/tests -v
python tools/test_godot_checker.py --godot '<godot_console.exe>'
```

测试在tmp/checker-tests创建隔离样本，不恢复旧游戏。Python测试覆盖源图篡改、预览混入、别名互换、错场景、画布与文档漂移。Godot集成分别核对历史7/25、S1的21/61、S2的29/75动画/帧，拒绝三组共12种错来源/错格/错帧率/错循环，并运行冻结S1的89模型和18控制器断言。环境拒绝临时目录创建或清理时单独报告；本机沙箱临时目录ACL受限，正常权限运行可通过。

S2整体验证入口为tools/run_full_tests.ps1 -Godot <引擎路径>；tools/run_full_runtime_tests.py拒绝引擎脚本错误和旧报告假通过。full_model_test.gd直接运行正式模型的九关零补给轨迹、代表关卡不同阵容、4096升级组合、迁移和保存故障；app_test.gd验证真实Window与完整视图。tools/build_full_assets.py只导入已批准的S2增量，不刷新已有policy。tools/package_full.py导出Windows Full、完整许可、独立EXE/PCK启动和保存检查、ZIP CRC与哈希。官方4.7.2 Standard模板路径在game/export_presets.cfg中配置。S1构建脚本保留作历史生成源，勿在S2工程运行build_s1_assets.py；package_s1.py会拒绝覆盖冻结S1包，run_s1_tests.ps1转到隔离S1回归。

## 第三方许可检查

`licenses/manifest.json` 是第三方组件、完整许可路径、PCK 包含路径、发行阻断项和人工复核项的唯一登记源。`licenses/` 保存实际使用的完整许可文本；根目录 `THIRD-PARTY-NOTICES.txt` 是发行用总声明，`THIRD-PARTY-REFERENCES.md` 只登记没有复制代码或素材的设计参考。

```powershell
# 结构、文件、导出过滤、代码标记、总声明
python -X utf8 tools/check_licenses.py

# 日常检查：报告已知阻断项但不因此失败
python -X utf8 tools/check_licenses.py --allow-blocked --report tmp/checks/license_check.json

# 打包后检查发行目录
python -X utf8 tools/check_licenses.py --staged builds/<release-folder>

# 单元测试
python -X utf8 -m unittest tools.tests.test_license_registry -v
```

`tools/license_registry.py` 的 `stage_licenses()` 被 `package_s5.py` 和 `package_s5_multilane.py` 调用。严格模式下存在 P0 阻断项会拒绝生成商业发行目录；`allow_blocked=True` 只用于内部测试构建，并会写入 `licenses/UNRESOLVED-RIGHTS.md`，商业暂存检查会拒绝该文件。`manifest.json` 属于内部审计登记，不随发行复制；发行目录生成 `licenses/COMPONENTS.txt` 作为组件索引。

新增第三方代码、插件、字体、音频或图像时，先更新 `licenses/manifest.json` 和完整许可文本，再改 `game/export_presets.cfg` 的 `include_filter`，最后跑上面的检查。只加 GitHub 链接或文件名不算登记。

## 其他保留工具

篮球鸡与萝卜猫的确认稿、动作母图和生成记录保存在 `research/garden-guard/guardian_refresh/`。`python tools/prepare_s5_guardian_refresh.py <空暂存目录>` 使用 Pillow、NumPy 和 SciPy 生成帧条、换装颜色及配件锚点。`tools/policy_garden_guard_s5_guardian_refresh.json` 单独记录替换，S5 历史登记继续冻结。

最终归档另用python tools/verify_full_zip.py：检查ZIP CRC、安全解压与二进制哈希，直接运行解压后的EXE验证新档、真实S1中途档迁移与原档保留，收据在builds/garden_guard_full_windows.verification.json及design/garden-guard/validation/s2_archive_checks.json。含ZIP哈希的收据位于ZIP之外，避免自包含循环。

- prepare_audio.py：从旧导入程序提取原音频算法，仅生成新方案复用的9个音效和garden_loop.wav，写入research/shared-assets/audio/，不导入旧图片、动画或规则。S1的battle_loop.wav已由tools/build_s1_assets.py原创合成并登记。
- design/garden-guard/build_plan_data.py：生成拟定JSON及素材、关卡附录。
- design/garden-guard/build_documents.py：写回附录并生成PDF，需要ReportLab、Pillow和指定字体；生成后逐页检查。
- research/brown-bunny/build_review.py：原包清单与离线图库生成，不批准所有图片入游戏。

旧玩法构建、平衡、试玩、发布工具及旧素材登记生成器均只在备份分支保留。main历史素材资料保持冻结，新用途单独登记。

元数据和静态路径检查不覆盖动态拼接引用，也不证明画面、中文、许可、拖放、穿透、存档与导出正确。最终按新阶段清单记录实际交付证据。
