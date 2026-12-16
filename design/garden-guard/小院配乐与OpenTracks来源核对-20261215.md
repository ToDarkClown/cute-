# 小院配乐与 OpenTracks 来源核对

2026-12-15 · 实施者自审。当前工作树的源码记录，非已构建成品证明。

## 已接入的曲目

[The Slow Art of Becoming](https://opentracks.com/en/bgm/detail/24135) 采用用户提供的 Track 1。作者 [Yosuke Matsuura](https://opentracks.com/en/creator/detail/426)，68 BPM，以钢琴和轻节拍为主。用户原件和工程副本 SHA-256 一致，见[独立音乐登记](../../tools/policy_garden_guard_opentracks.json)。未从网站自动抓取音频。

- [播放入口](../../game/scripts/garden_guard/audio_service.gd) 仅在 garden 作用域轮播两首小院曲。沿用窗口音量总线、全局静音和小院静音，进入机台时暂停小院配乐并记住位置。桌宠和打字沿用原逻辑。主线整备使用 Margaret，战斗沿用原配乐优先级。没有本地 MP3 时使用内置 WAV。
- [声明](../../licenses/OpenTracks-Becoming.md)与[许可清单](../../licenses/manifest.json)随项目保留。完整音源许可、网站条款、游戏使用说明已分别存入本机 licenses/local-opentracks-20261215/ 的 license.txt、terms.txt、game.txt，仅供内部核对。未取得平台单独出具的证书。
- [网站条款](https://opentracks.com/en/help/articles/terms/)禁止程序自动采集音频及转载站点内容。音源、导入旁文件和站点正文不纳入 Git。新签出环境若需相同配乐，须有来源一致的本地副本并完成 Godot 导入。不得通过源码仓库分发音源。
- 对照[音源许可](https://opentracks.com/en/help/articles/license/)与[游戏说明](https://opentracks.com/help/articles/game_trpg/)，Windows 预设以 all_resources 纳入导入后的游戏资源，未给独立 MP3 添加复制规则。tools/package_s5.py 与 tools/package_s5_multilane.py 使用 stage_licenses 收集项目声明。未导出成品，不能将预设或导入验证等同于实际防提取核验。发行前确认安装目录、资源包、用户条款和必要的违规处理流程。

## 旧曲与后续接入

[Sweet Shade in Summer Noon](https://opentracks.com/en/bgm/detail/22409) 页面为 3:29，78 BPM。当前签出缺少这首可选音源，原 Windows 排除规则保留。16 秒的 [garden_loop](../../tools/prepare_audio.py) 和 32 秒的 [battle_loop](../../tools/build_s1_assets.py) 均有项目合成代码，不能据此判断旧 MP3 的编辑或丢失经过。

| 本轮补充的正式曲目 | 选择理由 | 实际用途 |
|---|---|---|
| [Dappled Afternoon](https://opentracks.com/en/bgm/detail/24105/download) · [MFP](https://opentracks.com/en/creator/detail/188) · [声明](../../licenses/OpenTracks-24105.md) | 轻快的午后氛围。选曲时建议无萨克斯版，文件标签未证明分轨号，按哈希登记 | 小院第二首，完整播放后回到第一首 |
| [Margaret](https://opentracks.com/en/bgm/detail/24146/download) · [ゆうきわたる](https://opentracks.com/en/creator/detail/239) · [声明](../../licenses/OpenTracks-24146.md) | 钢琴与弦乐，可循环 | 主线准备和成长浏览，开战保留战斗曲 |

项目方已手动下载两首作品，已按原件哈希复核并导入。两首小院曲分别约 4:14、2:52，合计约 7:06。Margaret 时长约 1:29。轮播由曲终信号触发，无需外部播放器。

## 复验

- 按根规则使用新隔离目录，运行 python tools/run_s5_runtime.py s5_audio_settings_test。39 项断言无失败，报告 tmp/ot-2e8c88912ada45e1b5b461b69fee63d9/checks/s5_audio_settings_test.json。
- 资源与 Godot 检查通过，见 tmp/ot-cac042f882894f45a9127b720e6a7d46/asset_check.json。检查器无窗口回归见 tmp/ot-checker-final.log。首次本地导入日志有系统根证书读取错误，随后无窗口资源检查环境备注为空。
- 后续实听按小院解除静音、调音量、进入小游戏、退出回小院、切桌宠和返回主线的顺序进行。确认无突跳、双声、尾首爆音及静音泄漏。无窗口测试未覆盖扬声器实听。
- 工具全量回归 tmp/ot-unittests.log 运行 125 项，124 项通过。test_fresh_profiles_and_positional_arguments 出现临时目录同名错误，未修改通用测试运行器。新隔离目录单独复跑 test_s5_runtime_runner.py 全部 8 项通过，见 tmp/ot-runner-recheck.log。全量运行期间补入后两首音源，最终三首版本另验许可模块 8 项通过、严格许可检查 15 个组件、0 阻断、4 待复核。不能将分批结果算作同一快照全量通过。
