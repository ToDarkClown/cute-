# OpenTracks 音乐发行核验

2026-12-28 · 单人实施自审 · Windows S5 与 M14

## 当前结论

保留本地 11 首原音及 300 关原映射，春区 Sweet Shade in Summer Noon 仍覆盖 G001 在内的 50 关。旧内测包记录只说明当时的产物。新的[预检回执](m14/evidence/M14-opentracks-preflight.json)仅确认构建输入。没有执行本轮 EXE／PCK 导出、商店发布或实包试听。

## 使用范围与执行条件

- 限用作游戏配乐，保留各曲作者、来源和限制。全曲原件按[独立登记](../../tools/policy_garden_guard_opentracks.json)核对，音源不入 Git。新构建机从项目方已有的授权原件恢复，并完成 Godot 导入。缺原件时不下载、不替换、不静音交付。
- 依据 [OpenTracks 许可禁止项 8](https://opentracks.com/en/help/articles/license/) 与[游戏使用说明](https://opentracks.com/help/articles/game_trpg/)。目前固定使用官方 4.7.2 标准模板、普通 PCK 目录审计和原音流身份校验。11 个本地 mp3str 均保留完整原音。采用专用加密模板需另建模板及适配包审计，转码将改变已核验音源。当前采用技术受限时的条款路径，未启用加密，不承诺无法提取。发行方应核实技术限制及作者附加条件仍适用，无法确认时暂停对外发布并向权利人确认。
- 导出模板启动 S5 或 M14 时，先显示[中英文音乐使用条款](../../game/data/opentracks_terms.txt)。同意才进入游戏，拒绝退出。独立记录正文摘要，正文更新后重问，记录写入失败则下次重问。玩家可在安装目录 AUDIO-TERMS.txt 随时查阅。开发源码不弹出，旧烟测在新隔离目录准备已确认的测试状态。正常游戏实况与单独提取音源分别处理。
- 共用许可原文随 licenses/OpenTracks-21845.md 一起提供。各曲独立来源见随包 THIRD-PARTY-NOTICES.txt 和 licenses/COMPONENTS.txt。保留既有历史登记。音乐许可原文及曲目登记不代替运营义务。

## 违规处理

1. 发行负责人在上线前验证发行平台支持入口可用，指定处理人员，确认能受理音乐违规反馈。未上线的平台未作实测。
2. 收到反馈记录时间、平台链接、曲目、游戏版本和可核实证据。区分实况分享、权利人另行授权及独立音源分发，不要求举报人转传原音。
3. 经核实，由发行负责人联系发布者要求停止或移除，必要时向平台和权利人提交证据并跟进。记录处理日期、处置、结果及复核。误报及时更正，未决持续跟进。该项需要实际执行。
4. 如发现成品意外带出独立音源，暂停受影响版本分发，复查来源、修复并重新验包后再发布。

## 复核方式

- 运行 python -X utf8 tools/check_licenses.py 和 python -B -X utf8 tools/m14_candidate_build.py。核验登记对应、来源、文件身份、条款、预设、实际关卡及本机模板。开发签出允许缺本地音源，完整构建要求全部具备。
- 运行 tools/tests/test_opentracks_release.py、tools/tests/test_license_registry.py 和 tools/test_m14_candidate_tools.py。覆盖缺登记、通配排除、漏流、错流、裸文件、条款或许可篡改和 PCK 清单。本轮 4 + 8 + 7 项通过。
- 每次使用新隔离目录，Godot 4.7.2 --headless --path game --script res://tests/opentracks_terms_test.gd --quit-after 100 -- --test-user。核对日志中两项 PASS 及无脚本错误。本次 11 首均加载并通过流数据 SHA-256，确认、记忆、改版重问、拒绝分支通过。日志 tmp/ot-6e318a9f-5f16-4b11-9f5a-0ee783bda58b/godot.log。系统证书存储不可用提示，不涉及联网验收。
- M14 实际输入筛选纳入 11 首及条款。S5 和 M14 构建工具在导出后验证每首的导入映射、流内容、条款和脚本，拒绝裸 MP3、散放导入流及未登记流。后续明确授权构建时，保留实包审核回执，使用全新隔离资料验证首次弹窗与拒绝退出、重启、可读性和每个场景播放。检查安装目录、随包声明和支持渠道。禁止用源码预检替代这一步。
- 独立调用 S5 资源检查通过 387 组动画、3,419 帧，见 tmp/checks/s3_assets/run-l6csogu_/。检查器 Godot 无窗口回归通过。全工程静态检查仍有图片登记与路径错误，未调整冻结基线。许可登记 23 个组件，0 机器阻断，原有 4 项人工复核保留。
