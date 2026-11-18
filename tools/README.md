# 素材与文档检查工具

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

## 其他保留工具

最终归档另用python tools/verify_full_zip.py：检查ZIP CRC、安全解压与二进制哈希，直接运行解压后的EXE验证新档、真实S1中途档迁移与原档保留，收据在builds/garden_guard_full_windows.verification.json及design/garden-guard/validation/s2_archive_checks.json。含ZIP哈希的收据位于ZIP之外，避免自包含循环。

- prepare_audio.py：从旧导入程序提取原音频算法，仅生成新方案复用的9个音效和garden_loop.wav，写入research/shared-assets/audio/，不导入旧图片、动画或规则。S1的battle_loop.wav已由tools/build_s1_assets.py原创合成并登记。
- design/garden-guard/build_plan_data.py：生成拟定JSON及素材、关卡附录。
- design/garden-guard/build_documents.py：写回附录并生成PDF，需要ReportLab、Pillow和指定字体；生成后逐页检查。
- research/brown-bunny/build_review.py：原包清单与离线图库生成，不批准所有图片入游戏。

旧玩法构建、平衡、试玩、发布工具及旧素材登记生成器均只在备份分支保留。main历史素材资料保持冻结，新用途单独登记。

元数据和静态路径检查不覆盖动态拼接引用，也不证明画面、中文、许可、拖放、穿透、存档与导出正确。最终按新阶段清单记录实际交付证据。
