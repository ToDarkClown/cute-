# 第三方版权、开源许可证与 Steam 发行合规审计

审计日期：2026-11-28（Asia/Shanghai）
审计基线：`main` 的 `6418419`，加上审计时未提交的工作区改动（含打砖块 V2.3、萝卜空战、商城、桌宠、角色替换与本次许可修复）
发行目标：Steam Windows 商业发行，闭源
工程根目录：`E:\game code\new game by art`

本报告只处理第三方版权、开源许可证、素材来源与发行配置，不评价玩法、数值、UI 或美术质量。报告中的“允许商业闭源”是许可证层面的判断，不是法律意见；涉及具体司法辖区、商标注册或人身权时，仍须专业律师复核。

## 0. 结论摘要

**当前版本在第三方许可层面没有 P0/P1 阻断。** 11 项实际使用的第三方组件已登记并可按各自许可履行义务；此前的两项 P0 已核实解除：

1. **旧大肥鱼／Claude 角色与伪装已被篮球鸡／萝卜猫替换。** 当前 portraits、battle、life、life_hd、album、shop skins/masks、shop_disguises 都是鸡／猫造型；唯一的运行时旧图 `garden_guard_s5_typing/duet.png` 已删除并移除登记。`deepseek`／`claude` 只作为存档兼容的内部 ID 保留，玩家可见名称是篮球鸡／萝卜猫。
2. **水果机 V3 音效为参考后重新制作。** 项目方确认与爱给网无关，此前清单的 Aigei rights 字段是错误标注；本次波形比对也未发现与四段参考视频的直接截取。已移除阻断和“需授权”记录。

剩余事项不是许可阻断，但发行前应完成或留档：

- **P2 4 项**：Garden Guard 商标检索、ImageGen 条款与 Steam AI 问卷、GPL 设计参考复核、无许可证/许可不明确参考复核。
- **P3 3 项**：OpenTracks 音频在未加密 PCK 中的可提取性、Brown Bunny 的 DLC／周边边界、Pinhead 旧代码位置说明（已修）。
- **PASS 5 项**：Godot、Noto、MIT 代码组件、项目自合成音频/自绘 SVG、原生 DLL。

统计口径按“项目/组件”计，不按文件数计。风险等级：P0 发行阻断，P1 高相似或品牌误认，P2 证据待补，P3 已知条款下的履约事项，PASS 只对已核实范围成立。

**P0 0 项 · P1 0 项 · P2 4 项 · P3 3 项 · PASS 5 项；已解除 2 项。**

## 1. 审计范围与方法

### 1.1 覆盖范围

- 运行工程：`game/` 下 138 个 GDScript、13 个 Shader、125 个数据 JSON、3 个场景、648 张 PNG、303 张 SVG、43 个 WAV、1 个 OTF、1 个原生 DLL。
- 模块：主线塔防、天赋技能树、桌宠、小院、摇杆老虎机、跑灯水果机、田园弹珠台、打砖块/弹球消砖、祖玛（连珠小径）、泡泡龙、接种子、撕卡包、萝卜空战、打字模式、商城/换装。
- 角色替换核对：逐个查看 `portraits/{deepseek,claude}.png`、`battle/{deepseek,claude}/idle.png`、`life_hd/{deepseek,claude}/idle.png`、`album/{deepseek,claude}.png`、`shop/skins/claude/battle/idle.png`、`shop/masks/claude/claude_garden/battle/idle.png`、`shop_disguises/{claude_coco,deepseek_gamini}/battle/idle.png`、`typing/{body,slender_body}.png`；并查看旧 `typing/duet.png` 后确认删除。
- 发行配置：`game/export_presets.cfg`、`tools/package_s5.py`、`tools/package_s5_arcade.py`、`tools/package_s5_multilane.py`、`tools/s5_sky_notices.py`。
- 来源记录：`THIRD-PARTY-NOTICES.txt`、`licenses/`、`research/`、`design/garden-guard/`、Git 历史与工作区改动。
- 引擎：本机 Godot 4.7.2 stable，提交 `ed1daf0bf`；用 `game/tests/engine_licenses.gd` 从实际引擎生成完整许可清单。

### 1.2 方法

1. 读取全部现有许可文件、总声明、来源说明、导出预设和打包脚本，逐条核对文件是否存在、路径是否被导出、打包时是否复制。
2. 对 `game/scripts/`、`game/data/`、`game/assets/**/*.md` 做作者名、项目名、`adapted`、`MIT`、`license` 等关键词检索，定位实际改写点，而不是只看文件头。
3. 对角色目录逐张视检，确认当前图像是篮球鸡／萝卜猫，而不是旧大肥鱼／Claude；对 `duet.png` 单独确认并删除。
4. 用 `git log --all -S`、`git log --diff-filter=A`、`git show` 追溯许可文件的加入时间、历史位置和旧发行包。
5. 对重点上游仓库拉取固定 commit 的 `LICENSE` 原文，核对 SPDX、版权行和许可范围；对没有根许可证的仓库记录“未找到”，不替作者补写许可。
6. 对水果机两个命中音读取 PCM 参数，并与 `tmp/` 四段参考录音做 16 kHz 归一化互相关；同时核对项目自己的音频清单、运行代码引用和项目方确认。
7. 检查 `export_presets.cfg` 的 `include_filter` 是否覆盖所有需要在 PCK 内保留的许可文本；检查打包脚本是否把总声明、`licenses/`、引擎许可和字体许可放进发行目录。
8. 新增机器可读登记 `licenses/manifest.json`、暂存/校验工具 `tools/license_registry.py`、检查入口 `tools/check_licenses.py` 和单元测试，作为后续发行门禁。

### 1.3 边界与限制

- 本次没有重新逐张视检全部 951 张图像。角色模块做了针对性视检；其余素材依据 2026-11-24 的 `docs/COMMERCIAL_LICENSE_AUDIT.md`、当前 `research/` 记录和抽样核对；没有把“未发现”写成“已证明无风险”。
- `builds/` 当前为空，没有可检查的候选 EXE/PCK/depot。本次只验证源码配置、许可收集逻辑和历史记录，没有生成正式发行包。
- 未做法律意见、商标注册检索、音乐指纹全库比对、GitHub 全站代码相似度检索或 AI 生成服务合同审查。这些属于后续人工/专业工作。
- 旧角色参考板、概念图和生成源图仍保存在 `research/garden-guard/s5/{references,concepts,originals,jobs}`，作为冻结审核基线的证据，不进入发行目录。它们不是运行资产；如果要从开发仓库彻底清除，需要同步更新 `tools/policy_garden_guard_s5.json` 的冻结哈希，不能只删文件。

## 2. 风险总表

| 编号 | 等级 | 事项 | 影响范围 | 当前判断 | 处理 |
| --- | --- | --- | --- | --- | --- |
| 01 | 已解除 | 旧大肥鱼／Claude 及伪装角色 | 主线、桌宠、小院、商城、相册、图鉴、卡牌、打字 | 已由篮球鸡／萝卜猫替换；旧 `duet.png` 已删除；内部 ID 仅存档用 | 保留本轮核对记录；无需进一步授权 |
| 02 | 已解除 | 水果机命中音效“爱给网样本” | 摇杆老虎机、跑灯水果机 | 项目方确认 V3 为参考后重制；清单 rights 为错误标注；波形无直接截取 | 已更正清单并移除阻断 |
| 03 | P2 | 英文名 Garden Guard 与中文名 | 商店页、商标、宣传 | 已有同名或近名游戏，未做目标地区商标检索 | 发行前按相关类别检索并留存记录 |
| 04 | P2 | ImageGen 生成图的服务条款与 Steam AI 问卷 | S3–S5、商城、空战、守卫刷新 | 有提示词、原输出和哈希，但模型、账号方案、条款版本未逐批绑定 | 逐批固化；Steam Content Survey 如实申报 |
| 05 | P2 | GPL 设计参考（Mindustry、Una1n/Arkanoid、SuperTuxKart、skinsdb） | 塔防波次、打砖块、商城 | 当前证据为阅读玩法/结构，本地实现架构与标识符不同；未复制代码 | 保留对照记录；若未来复用代码或常量表，先取得兼容授权或重写 |
| 06 | P2 | 无许可证或许可不明确的设计参考 | 弹珠、波次、空战、卡包交互 | 只阅读思路，未复制代码；但无许可意味着一旦有表达复用即侵权 | 保留独立实现证据；发行前复核 |
| 07 | P3 | OpenTracks 音频在未加密 PCK 中的可提取性 | 主线 BGM | 许可允许商业 BGM，但禁止单独分发和让用户轻易取得原始音源；`encrypt_pck=false` | 评估 PCK 加密或转码；商店/宣传不单独提供音频 |
| 08 | P3 | Brown Bunny 改绘、DLC 与周边授权 | 角色、皮肤、宣传 | 发布页允许复用并要求署名，但未细分改绘商品、DLC、周边 | 保留署名；DLC/周边前向作者取得书面确认 |
| 09 | P3 | Pinhead 许可文件指向旧文件 | 花园弹珠台 | 许可文本写 `s5_arcade_deluxe.gd`，实际挡板代码已迁到 `s5_pinball.gd` | 已修正两处许可文本的项目位置说明 |
| 10 | PASS | Godot Engine 与内置组件 | 全游戏 | MIT 及内置组件许可，允许闭源商业发行 | 随包保留完整许可清单 |
| 11 | PASS | Noto Sans CJK SC | 全游戏 | SIL OFL 1.1，允许嵌入闭源游戏 | 随包保留 OFL 全文与版权行 |
| 12 | PASS | MIT 代码组件（KuroCat、Skill Tree Kit、Slot Machine、Pinhead、Bubble Shooter、Breakout、Shapita Shader） | 对应模块 | 允许商业、修改、闭源再分发；需保留版权行与许可全文 | 已登记并纳入打包 |
| 13 | PASS | 项目自合成音频与自绘 SVG | 全游戏 | 生成脚本与登记对应，无外部采样输入；V3 音效另见 3.2 | 保留生成与登记记录 |
| 14 | PASS | 原生 `typing_capture.dll` | 打字模式 | 项目自写 C 源码，只调用 Windows API | 保留源码与构建脚本 |

## 3. 重点事项

### 3.1 已解除：旧大肥鱼／Claude 角色与伪装

**当前运行资产核对**

| 位置 | 当前内容 | 结论 |
| --- | --- | --- |
| `portraits/deepseek.png` | 奶油色篮球鸡，灰色额羽、红冠、橙篮球、黑色背带短裤 | 篮球鸡，保留 |
| `portraits/claude.png` | 橙色虎斑猫，胡萝卜尾巴、纸巾盒 | 萝卜猫，保留 |
| `battle/{deepseek,claude}/idle.png` | 同一鸡／猫的战斗帧条 | 已替换 |
| `life_hd/{deepseek,claude}/idle.png` | 同一鸡／猫的高清生活帧条 | 已替换 |
| `album/{deepseek,claude}.png` | 鸡在篮球架下、猫在长椅上 | 已替换 |
| `shop/skins/claude/battle/idle.png` | 橙色虎斑猫皮肤 | 已替换 |
| `shop/masks/claude/claude_garden/battle/idle.png` | 猫形蒙版 | 已替换 |
| `shop_disguises/claude_coco/battle/idle.png` | 灰色虎斑猫变体 | 已替换 |
| `shop_disguises/deepseek_gamini/battle/idle.png` | 绿色背带裤篮球鸡变体 | 已替换 |
| `typing/{body,slender_body}.png` | 橙色猫的分层/瘦长姿态 | 保留 |

**旧图清理**

- `game/assets/garden_guard_s5_typing/duet.png` 是旧蓝发鲸鱼娘＋橙发 Claude 娘的合图，0 处运行代码引用。2026-11-28 已删除该 PNG 和 `.import`。
- `tools/policy_garden_guard_s5_typing.json` 已移除 `s5_typing_duet` 的 id/target/canvas/sha256/prompt，只保留当前猫的 `cat` 与 `slender` 两组登记。
- `tools/check_s5.py` 的 `check_typing_art()` 已移除 duet 文件/哈希检查；`retired_typing` 只保留已退役的 cat 图层路径。
- `tools/tests/test_s5_assets.py` 已删除针对 duet 的 `test_typing_sheet_is_frozen`。

**内部 ID 与玩家可见名称**

- `deepseek`／`claude` 仍是存档、动画、皮肤和蒙版路径的内部 ID，用于兼容旧档。
- `s5_balance.gd` 的 `GUARDIAN_DISPLAY_NAMES={"deepseek":"篮球鸡","claude":"萝卜猫"}`；`s5_model.gd` 和卡牌图鉴都走这个映射。
- `s5_balance.gd` 的 `pre_refresh_values` 仍会在旧档校验时构造 “DeepSeek·潮汐引路员”“Claude·纸叶结界师” 作为历史快照比对值，但不进入 UI、商店或宣传。这是存档兼容代码，不是角色授权或对外名称。
- 伪装商品名已改为“青藤主场装”“莓红客场装”“暮灰虎斑装”“雪绒虎斑装”，不再使用品牌谐音。

**旧开发资料**

`research/garden-guard/s5/references/{claude_user,deepseek_user}.png`、`concepts/`、`originals/`、`jobs/` 仍保留旧角色的参考板、概念图和生成任务。它们是冻结审核基线的一部分，被 `tools/policy_garden_guard_s5.json` 的 `s5_provenance` 哈希引用，不在 `game/`，不会进入发行包。本次没有删除它们，以免破坏历史审核链；如果要彻底从开发仓库清除，需要同步更新冻结哈希并接受历史证据缺失。

### 3.2 已解除：水果机 V3 音效与爱给网

**项目方确认**

2026-11-28 项目方明确说明：水果机音效只是参考，之后重新制作，与爱给网没有任何关系，不需要商业授权。

**清单更正**

`research/garden-guard/audio_manifest_s5_fruit_machine_v3.json` 中两个命中音的 `rights` 原为 `Contains user-supplied Aigei recording sample; commercial authorization unverified`。这是此前代理写入的错误标注。现已改为：

`User-supplied V3 remake; no Aigei sample per project confirmation (2026-11-28); see verification`

并在文件顶层增加 `verification`，记录项目方确认、波形比对结果和工作区无爱给网源文件。

**波形比对**

把两个 WAV 重采样到 16 kHz，与 `tmp/fruit_reference_table.wav`、`kwangyi.wav`、`second.wav`、`kaga.wav` 做归一化互相关：

| 文件 | table | kwangyi | second | kaga |
| --- | --- | --- | --- | --- |
| `03c_bonus_1_hit.wav` | 0.104 | 0.133 | 0.117 | 0.191 |
| `04c_bonus_2_hit.wav` | 0.091 | 0.116 | 0.120 | 0.183 |

没有发现与这四段参考录音的直接波形对应。这个结果与“参考后重制”的项目方说明一致；它不构成对爱给网全库的指纹比对，但结合项目方确认和清单更正，已不再把这两个文件登记为第三方样本。

**运行位置**

`game/scripts/garden_guard/s5_slot_sounds.gd` 第 9、12 行 preload `03c`／`04c`，用于奖励序列命中音。`s5_seed_audio.gd` 复用 `02_bonus_hit_flash.wav`，不含这两个文件。

### 3.3 名称、商标与网络梗

- **玩家可见名称已清理**：守卫显示名为篮球鸡／萝卜猫；伪装商品名为青藤主场装／莓红客场装／暮灰虎斑装／雪绒虎斑装。`game/data` 中未检出 DeepSeek、Claude、豆宝、可可、Gamini、Gqt 等玩家可见字符串。
- **Garden Guard**：公开检索已有同名或近名游戏。中文名“守住萝卜田与桌边团子兔”具有描述性，但仍需在目标地区按相关类别做商标与实际市场排查（P2）。
- **篮球鸡**：黑白篮球鸡造型属于网络梗语境的再设计，未复制特定摄影、绘画或赛事标识；可能引发公众人物联想，属于人格权/宣传风险，不是开源许可问题。发行前应评估目标市场与宣传口径。

### 3.4 GPL、无许可证与许可不明确的设计参考（P2）

这些项目只作为玩法、数据结构或界面组织的阅读参考，当前证据不支持“复制代码”：

| 项目 | 许可 | 参考内容 | 本地实现差异 | 结论 |
| --- | --- | --- | --- | --- |
| Mindustry | GPL-3.0 | 出怪组字段拆解、波次分段 | 本地用怪物模板、波次组、路线时序和 20Hz 固定步长；字段、数值、生成器不同 | D 类；未复制。若移植生成器代码则触发 GPL |
| Una1n/Arkanoid | GPL-3.0 | 强化道具用途、掉落权重流程 | 本地是字典式固定步长模拟、计时强化、关卡幸运掉落；上游是 Node/Tween/场景架构 | D 类；未复制。保留对照记录 |
| SuperTuxKart | GPL-3.0-or-later | 角色选择刷新与展示实例 | 本地是 Godot Control/SubViewport 自建 | D 类；未复制 |
| skinsdb | GPL-3.0 | 皮肤预览、分页、选择回调 | 本地是缩略图目录、外观定义、试穿状态分离 | D 类；未复制 |
| nipunbatra/pinball | 未找到根许可证 | 碰撞、挡板表面速度、台板生成 | 本地 2D 向量与胶囊/线段扫掠；上游 `index.html` 常量/函数命名无同名结构 | D 类；许可不明确，列入人工复核 |
| davda54/tower-defense-unity | 未找到根许可证 | 出怪字段拆分 | 本地扩展为多路线组与固定步长 | D 类；许可不明确，列入人工复核 |
| orimizu/MiniShooter-Godot | 未找到根许可证 | 阶段表、血线触发 | 本地自建阶段与波次数据 | D 类；许可不明确，列入人工复核 |
| M4rdine/space-shooter | README 声明 MIT，无根 LICENSE | 角色成长、敌机职责 | 本地自建武器档位与敌机池 | D 类；只参考，未复制 |
| BetterTyped/react-cards-opening | 仓库页标注 MIT，无根 LICENSE | 开包、飞卡、翻面节奏 | 本地 Godot 原生脚本 | D 类；只参考，未复制 |
| VPet | Apache-2.0 | 摸头、喂食、提起、动画组织 | 本地 Godot 状态机与自绘动画 | D 类；未复制 |
| Valve source-sdk-2013 | Source SDK 许可 | TF2 商城页与商品预览的组织 | 本地 Godot 商城 | D 类；未复制；该许可不允许把代码用于独立商业游戏 |

**判断标准**：GPL 项目仅作为玩法参考与“实际复制或移植 GPL 源码”必须严格区分。当前没有发现 GPL 代码片段、常量表或素材进入运行工程；但这不是全站代码相似度证明。发行前应保留 `THIRD-PARTY-REFERENCES.md` 中的对照记录，并对高风险模块做一次人工代码复核。

### 3.5 AI 生成图与 Steam 问卷（P2）

- S3–S5、商城、守卫刷新、萝卜空战和卡包图使用 ImageGen 生成；项目保存了提示词、原输出、失败候选、处理记录和哈希。
- 当前登记能证明“这些图由本项目生成/整理”，但不能单独证明生成服务的商用条款、账号方案、训练数据来源或与第三方作品的相似度。
- 卡包四张图曾裁去右下角工具水印带。裁掉标识不是风险整改；应保留未裁原图、生成任务和条款，按实际成品申报。
- Steamworks Content Survey 需要申报预生成图像。商店图、DLC、宣传素材与随包资产要一致。

### 3.6 OpenTracks 音频的可提取性（P3）

OpenTracks 许可允许商业 BGM，不要求署名，但禁止把音源作为独立音频产品分发，也禁止让最终用户以音频文件形式轻易取得原始音源。当前 `encrypt_pck=false`，PCK 中的 `AudioStreamMP3` 仍可能被专用工具提取。游戏内 BGM 的嵌入本身在许可范围内，但发行方应评估：

1. 正式发行是否启用 PCK 加密；
2. 是否转码为其他容器以降低直接提取风险；
3. 商店页、宣传素材、试玩版不单独提供该曲音频；
4. 不把该曲登记为“项目原创”。

### 3.7 Brown Bunny 的改绘与商品边界（P3）

作者发布页允许复用并要求署名，但没有逐项写明改绘、DLC、周边商品和宣传素材的授权。当前商业发行依赖的是“游戏内复用 + 署名”，这部分有公开依据；如果未来把角色做成独立售卖皮肤、贴纸、毛绒或宣传主视觉，建议向作者取得书面确认。

### 3.8 项目自有代码与素材的权属

运行工程没有根目录 `LICENSE`，项目代码默认保留全部权利。闭源商业发行不要求把自有代码开源，但发行方应持有作者、雇员或承包人的权利转让/许可，并保留 AI 辅助生成、外包美术和音频制作的记录。Git 历史、`research/` 登记和 `tools/policy_*.json` 能证明制作过程，不能替代人与人之间的权利约定。此项不属于第三方许可证义务，但属于 Steam 发行权属核查，建议与法务一并确认。

### 3.9 本次变更记录

| 日期 | 变更 | 证据 |
| --- | --- | --- |
| 2026-11-28 | 确认当前角色为篮球鸡／萝卜猫；删除 `typing/duet.png` 旧图 | 视检 portraits/battle/life/album/skins/masks/disguises；`duet.png` 无代码引用 |
| 2026-11-28 | 移除 duet 的素材登记与检查 | `tools/policy_garden_guard_s5_typing.json`、`tools/check_s5.py`、`tools/tests/test_s5_assets.py` |
| 2026-11-28 | 更正水果机 V3 音效权利记录，移除爱给网阻断 | 项目方确认；`audio_manifest_s5_fruit_machine_v3.json`；波形互相关 |
| 2026-11-28 | 许可登记移除 2 个 P0 和 1 个 P1，保留 4 个 P2 | `licenses/manifest.json` |

## 4. 按模块逐项审计

以下每张表的列对应任务要求的 10 项：

1. 第三方项目名称
2. 来源链接及固定版本
3. 实际引用方式及代码证据
4. 本地涉及文件
5. 许可证及具体义务
6. 是否允许当前预期的商业闭源发行方式
7. 是否已完整登记
8. 是否会进入正式发行包
9. 当前风险等级
10. 已完成修复及仍需人工处理的问题

表中的 `#` 只是行号；`项目` 至 `修复/待办` 依次对应上述 1–10 项。“进包”按 `export_filter="all_resources"` 与当前 `include_filter` 判断；`licenses/` 下的外置文本随安装目录复制，不进入 PCK。

### 4.1 主线塔防

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码 | — | 塔防规则、波次、战斗、路线均为项目脚本；未发现 addons、GDExtension 或第三方插件 | `game/scripts/garden_guard/s5_combat*.gd`、`s5_routes.gd`、`s5_wave_tuning.gd` | — | 是 | 不适用 | 是（自有代码） | PASS | 保留代码来源记录 |
| 2 | Brown Bunny Sprites | Haiyoooo，上传 ID 15633150，原包 SHA-256 `8915db74...` | 原包 54 张 PNG 及派生角色/场景；`s4_app_base.gd` 制作名单显示署名 | `game/assets/brown_bunny/`、`game/assets/garden_guard_s5_shop/` | 自定义许可：允许复用，要求署名并链接作者页；不得单独再分发 | 是（游戏内使用，需署名） | 是，`licenses/Brown-Bunny-source.md` | 是 | P3 | 署名已存在；DLC/周边前取得书面确认 |
| 3 | Noto Sans CJK SC | 2.004 | 全局字体；内部版权为 Adobe 2014-2021 | `game/assets/fonts/noto_sans_cjk_sc_regular.otf`、`OFL.txt` | SIL OFL 1.1：保留全文与版权行；字体不得单独售卖 | 是 | 是，`licenses/Noto-CJK-OFL.txt` | 是（PCK + 外置） | PASS | 无需修改 |
| 4 | 篮球鸡／萝卜猫角色美术 | 项目依据用户确认的概念图生成 | `portraits`、`battle`、`life`、`life_hd`、`album` 均为鸡／猫；旧的 `duet.png` 已删除 | `game/assets/garden_guard_s5/`、`garden_guard_s5_typing/` | 项目自有；AI 生成按 3.5 处理 | 是（AI 条款待固化） | 是，S5 登记 | 是 | P2（AI 条款） | 补生成条款与 Steam 问卷 |
| 5 | 主线 BGM：Sweet Shade in Summer Noon | OpenTracks 曲目 22409，2025-07-09 | `audio_service.gd` 加载 MP3；按 BGM 嵌入 | `game/assets/audio/music/sweet_shade_in_summer_noon.mp3` | OpenTracks 许可：商业 BGM 允许；不得单独分发/让用户轻易取得原始音源 | 是（作为 BGM） | 是，`licenses/OpenTracks-Sweet-Shade.md` | 是 | P3 | 评估 PCK 加密/转码；不单独提供音频 |
| 6 | 项目自合成音效 | 项目脚本，无外部采样 | `tools/build_s1_assets.py` 等生成；清单 `license: CC0-1.0` | `game/assets/audio/*.wav` | 项目自有；保留生成记录 | 是 | 是，`research/garden-guard/audio_manifest*.json` | 是 | PASS | 无需修改 |

### 4.2 天赋技能树

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Godot Skill Tree Kit | `ad47763d73f6c4f0e71caa2c6bd40c5e33a8c3a2` | `s5_talent_tree.gd` 第 3-5 行注明 Bézier 连线与选择/详情交互改编自 `tree_view.gd` | `game/scripts/garden_guard/s5_talent_tree.gd`、`SKILL-TREE-KIT-LICENSE.txt` | MIT：保留版权行与全文；标注修改 | 是 | 是，`licenses/Skill-Tree-Kit-MIT.txt` | 是（PCK + 外置） | P3 | 已补总声明与导出过滤；无需进一步动作 |
| 2 | 天赋图标/背景 | 项目自绘/AI 生成 | 未发现第三方图标包 | `game/assets/garden_guard_s5/` | 项目自有；AI 生成按 3.5 处理 | 是（AI 条款待固化） | 是，S5 登记 | 是 | P2 | 补生成条款与 Steam 问卷 |

### 4.3 桌宠模式

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码 | — | 桌宠运动、互动、家具由项目脚本实现；未发现 VPet C#/WPF 代码 | `s5_pet_motion.gd`、`s5_companion.gd`、`s5_pet_life.gd` | — | 是 | 不适用 | 是 | PASS | 保留实现记录 |
| 2 | VPet | 未固定 commit | 只参考摸头、喂食、提起、开始/循环/结束动画的组织；`S5-完整设计与开发文档.md` 明确“不直接作为 Godot 依赖” | 无 | Apache-2.0；未复制代码/素材，义务不触发 | 是 | 已登记为设计参考 | 否 | PASS（D 类） | 若未来引入其代码/动画，升级为实际依赖 |
| 3 | Brown Bunny 派生伙伴 | Haiyoooo | 桌宠伙伴使用原包角色与派生动作 | `game/assets/garden_guard_s5/life*/` | 自定义许可，署名 | 是 | 是 | 是 | P3 | DLC/周边前确认 |
| 4 | 篮球鸡／萝卜猫桌宠形象 | 项目概念图生成 | `life`/`life_hd` 帧条为鸡／猫；旧 duet 已删除 | `game/assets/animations/garden_guard/s5/{battle,life}/` | 项目自有；AI 条款按 3.5 | 是 | 是 | 是 | P2（AI 条款） | 补生成记录 |

### 4.4 小院模式

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码 | — | 小院种植、装饰、访客由项目脚本实现 | `s5_garden.gd`、`s5_scene_*` | — | 是 | 不适用 | 是 | PASS | — |
| 2 | Brown Bunny 场景/作物 | Haiyoooo | 原包作物、场景与派生装饰 | `game/assets/brown_bunny/`、`garden_guard_s5_scene_models/` | 自定义许可，署名 | 是 | 是 | 是 | P3 | 保留署名 |
| 3 | 小院建筑/道具 | 项目自绘/AI 生成 | 未发现第三方模型包 | `garden_guard_s5_scene_models/`、`scene_shop/` | 项目自有；AI 条款待固化 | 是 | 是 | 是 | P2 | 补生成记录 |

### 4.5 摇杆老虎机

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Godot-Slot-Machine | `ce6596fba75221039df0d3fd752cc23607c2371f` | `s5_slot_view.gd` 第 172-173 行注明离屏 tile 回收与错峰停轴改编自 `SlotMachine.gd` | `s5_slot_view.gd`、`GODOT-SLOT-MACHINE-LICENSE.txt` | MIT：保留版权行/全文；标注修改 | 是 | 是，`licenses/Godot-Slot-Machine-MIT.txt` | 是（PCK + 外置） | P3 | 已补总声明与导出过滤 |
| 2 | 水果机 V3 命中音效 | 用户提供 `fruit_machine_sfx_v3_final`，2026-11-26 | `s5_slot_sounds.gd` 第 9、12 行 preload `03c`/`04c` | 两个 WAV | 项目方确认参考后重制，与爱给网无关；清单已更正 | 是 | 是，`audio_manifest_s5_fruit_machine_v3.json` | 是 | PASS | 保留确认与波形记录 |
| 3 | 其余 7 个 V3 音效 | 用户提供 | 同一清单；项目方确认重制 | 7 个 WAV | 项目方确认无第三方样本 | 是 | 是 | 是 | PASS | 保留确认记录 |
| 4 | 机台外观/符号 | 项目自绘 | 未发现第三方机台贴图或商标 | `s5_slot_view.gd`、`s5_slot_win_effect.gd` | 项目自有 | 是 | 是 | 是 | PASS | 避免真实机台品牌外观 |

### 4.6 跑灯水果机

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Godot-Slot-Machine | 同上 | 与摇杆老虎机共用 `s5_slot_view.gd`/`s5_slot_sounds.gd` | 同上 | MIT | 是 | 是 | 是 | P3 | 同上 |
| 2 | 水果机 V3 命中音效 | 同上 | 同上 | `03c`/`04c` | 项目方确认重制，无爱给网关系 | 是 | 是 | 是 | PASS | 同上 |
| 3 | `tmp/fruit_reference_*` 参考视频 | B 站/网络样片 | 只用于开发参考；未在运行代码中读取 | `tmp/` | 来源许可未逐件确认；不随发行 | 不适用 | 已登记为开发参考 | 否 | P2 | 不把 `tmp/` 或参考视频打进 depot |
| 4 | 真实机台录音 | 参考视频 | 本次波形比对未发现直接截取；V3 为项目方重制 | 两个 WAV | 项目方确认无第三方样本 | 是 | 是 | 是 | PASS | 保留确认记录 |

### 4.7 田园弹珠台

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Pinhead | `1640378bd03504e809887990ed94fc3bd4a99fde` | `s5_pinball.gd` 的 `move_flippers` 使用快速加力/回位弹簧与螺线管速度；许可文件原指向 `s5_arcade_deluxe.gd` | `s5_pinball.gd`、`PINHEAD-LICENSE.txt` | MIT：保留版权行/全文；标注修改 | 是 | 是，`licenses/Pinhead-MIT.txt` | 是（PCK + 外置） | P3 | 已修正两处许可文本位置；代码未改 |
| 2 | Professor Pinball's Castle | `07d050d519a5ca9881df6e28dd1d62c0d02234c5` | 阅读 Table/Ball/Flipper/Plunger/DropTarget/Rollover；本项目自建场地与规则 | 无 | MIT；仅设计参考 | 是（D 类） | 是，参考登记 | 否 | PASS | 保留预防性 MIT 记录，但不冒充依赖 |
| 3 | JotJunior/space-pinball | `cd39a2fd9e1f8798d249798cd547eb87f296c061` | 任务/碰撞/配置/音效分工 | 无 | MIT；仅设计参考 | 是 | 是 | 否 | PASS | — |
| 4 | SpaceCadetPinball | `cb9b7b886244a27773f66b0b19fdc2998392565e` | 任务、多球、旋转计时、洞穴捕获节奏 | 无 | 代码 MIT；原版资源另计；仅设计参考 | 是 | 是 | 否 | PASS | 不使用原版资源 |
| 5 | nipunbatra/pinball | `2ed01861bf68bf3eaecc12cb29949114a75e2a6c` | 小步长碰撞、摩擦、台板生成思路；对照上游 `index.html` 的常量/函数命名，本地无同名结构 | 无 | 未找到根许可证 | 是（D 类，需复核） | 是，参考登记 | 否 | P2 | 保留独立实现证据；发行前复核 |
| 6 | 台面/球/音效 | 项目自绘/合成 | 未发现上游台面图片、HDR、音频 | `s5_pinball*` | 项目自有 | 是 | 是 | 是 | PASS | — |

### 4.8 打砖块 / 弹球消砖

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | godot-breakout（Mads） | `c9b7e84c6e6e52b55d6c9c578ca057313f68a834` | `s5_arcade_deluxe.gd` 旧 `play_ball` 挡板反弹加速注释；V2.3 新打砖块已改为自建扫掠物理 | `s5_arcade_deluxe.gd`、`breakout_rules.gd` | MIT：保留版权行/全文；标注修改 | 是 | 是，`licenses/Arcade-Breakout-MIT.txt` | 是（外置；旧代码进 PCK） | P3 | 已补总声明；新代码不再新增上游表达 |
| 2 | Una1n/Arkanoid | 未固定 commit（main） | 阅读 GPL 项目的强化道具用途、掉落权重、效果启用流程；对照 `powerup.gd`/`paddle.gd`/`brick.gd`/`world.gd`，本地架构/标识符/数值不同 | `breakout_rules.gd`、`s5_arcade_deluxe.gd` | GPL-3.0；未复制代码，义务不触发 | 是（D 类，需复核） | 是，参考登记 | 否 | P2 | 保留对照记录；若移植片段则必须重写或取得兼容授权 |
| 3 | Juicy Breakout | 未固定 commit | 入场缓动、撞击形变、碎片、音高变化 | `breakout_view.gd` 等 | Zlib；仅设计参考 | 是 | 是 | 否 | PASS | — |
| 4 | 06-Juicy-Breakout | 未固定 commit | Godot 教学版挡板与表现 | 无 | MIT；仅设计参考 | 是 | 是 | 否 | PASS | 若复制挡板脚本需补 MIT |
| 5 | SparrowWorks/Brick-Breaker | 未固定 commit | 击点反弹、关卡资源、落下道具 | 无 | MIT；仅设计参考 | 是 | 是 | 否 | PASS | — |
| 6 | rusty-breakout | 未固定 commit | 石砖/爆炸砖耐久与连锁 | `breakout_rules.gd` | MIT；仅设计参考 | 是 | 是 | 否 | PASS | — |
| 7 | 砖块/挡板/音效 | 项目自绘/合成 | 未发现上游素材 | `breakout_art.gd`、`breakout_audio.gd` | 项目自有 | 是 | 是 | 是 | PASS | — |

### 4.9 祖玛（连珠小径）

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码 | — | 轨道、珠子、匹配、推进由项目脚本实现；未发现 Zuma 克隆代码 | `s5_marble*.gd` | — | 是 | 不适用 | 是 | PASS | — |
| 2 | Suika Game | 商业产品 | 合并玩法的品类参考；未使用其美术/代码 | 无 | 版权所有；仅设计参考 | 是（D 类） | 是，参考登记 | 否 | PASS | 不复制其角色/UI |
| 3 | 珠子/轨道/音效 | 项目自绘/合成 | 未发现第三方素材 | `garden_guard_s5/`、`s5_marble_audio.gd` | 项目自有 | 是 | 是 | 是 | PASS | — |

### 4.10 泡泡龙

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | godot_bubbleshooter（Civax） | `3d38de85c9f9a915b30abc71a5a6625041318e4d` | `s5_arcade_view.gd` 第 972 行注明消除缩放/淡出时序改编自 Civax；`s5_bubble_view.gd` 使用 | `s5_arcade_view.gd`、`s5_bubble_view.gd` | MIT：保留版权行/全文；标注修改 | 是 | 是，`licenses/Arcade-Bubbles-MIT.txt` | 是（外置） | P3 | 已补总声明；无需进一步动作 |
| 2 | 泡泡/玻璃/音效 | 项目自绘/合成 | 未发现上游美术/音频 | `s5_bubble_*.gd`、`shaders/s5_bubble_*.gdshader` | 项目自有 | 是 | 是 | 是 | PASS | — |

### 4.11 接种子

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码 | — | 接种子规则、种子目录、背景由项目脚本实现 | `s5_seed_*.gd` | — | 是 | 不适用 | 是 | PASS | — |
| 2 | 种子/篮子/角色 | 项目自绘/派生 | 使用 Brown Bunny 派生角色与自绘种子 | `garden_guard_s5/`、`brown_bunny/` | Brown Bunny 署名；项目自有 | 是 | 是 | 是 | P3 | 保留署名 |
| 3 | 音效 | 项目合成/用户提供 | `s5_seed_audio.gd` 复用 V3 音效（含 02，不含 03c/04c） | `fruit_machine_v3/02_bonus_hit_flash.wav` | 项目方确认重制，无第三方样本 | 是 | 是 | 是 | PASS | 保留确认记录 |

### 4.12 撕卡包

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Shapita Card Shop Lite | v1.0，上传 ID 20504796 | `holographic_foil.gdshader` 保留 `hash(vec2)`；`rays.gdshader` 移植放射光束公式 | `game/scripts/card_pack/shaders/*`、`Shapita-Foil-MIT.txt` | MIT：保留版权行/全文；仅覆盖两份 Shader | 是 | 是，`licenses/Shapita-Foil-MIT.txt` | 是（PCK + 外置） | P3 | 已补总声明；无需进一步动作 |
| 2 | Codevogel 透视 Shader | 未固定 commit | 参考透视/翻面思路；对照未发现移植代码 | `perspective.gdshader` | MIT；仅设计参考 | 是 | 是，参考登记 | 否 | PASS | 若复制代码需补 MIT |
| 3 | AquaBaby 全息 Shader | 页面版本 | 参考全息遮罩/角度反光；未复制代码 | `holographic_foil.gdshader` | 页面标注 CC0；示例图另计 | 是 | 是 | 否 | PASS | 不复制示例图 |
| 4 | 卡包四图 | ImageGen，2026-11 | 文生图后裁切/缩放；`policy_garden_guard_s5_card_pack.json` 记录提示词与哈希 | `garden_guard_s5/card_pack/` | 项目生成；服务条款待固化 | 是（条款待固化） | 是 | 是 | P2 | 固化条款、未裁原图、Steam 问卷 |
| 5 | 卡面立绘 | 复用当前角色素材 | `ArtLibrary.portrait()` 调用篮球鸡／萝卜猫 | `garden_guard_s5/portraits/` | 项目自有；AI 条款按 3.5 | 是 | 是 | 是 | P2（AI 条款） | 补生成记录 |
| 6 | 卡框/卡背/字体 | 项目自绘 + Noto | 未发现第三方卡框包 | `card_crest.gd`、`card_view.gd`、字体 | 项目自有；Noto OFL | 是 | 是 | 是 | PASS | — |

### 4.13 萝卜空战（纵版飞行射击）

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码/素材 | — | `game/assets/garden_guard_s5_sky/LICENSES.md` 明示五个参考项目的代码/插件/图像/字体/音频未随模块分发 | `sky_*.gd` | — | 是 | 是 | 是（自有代码） | PASS | — |
| 2 | BulletUpHell | `750d816c3b86655e53ea12d711333f9a8fb69e9b` | 模式发射、弹道、追踪、编辑器入口、发射器；独立工程采样 | 无 | MIT；仅设计参考 | 是 | 是，`licenses/Radish-Sky-sources.md` | 否 | PASS | — |
| 3 | Space Shooter（M4rdine） | `e97e3db57448450bc3418341d4b77fce1aca2354` | 角色成长、敌机职责、主炮档位 | 无 | README 声明 MIT，无根 LICENSE；仅设计参考 | 是 | 是 | 否 | P2 | 保留“仅参考”记录 |
| 4 | MiniShooter-Godot | `ded99d0fe39f1e581da6aef57a22659d2fdd650d` | 阶段表、血线节奏 | 无 | 未找到根许可证；仅设计参考 | 是 | 是 | 否 | P2 | 保留独立实现证据 |
| 5 | Star Raider | `534b32c5b06e80af8136057245cddaa35fbd5b8a` | 敌机池、波次表、种子生成 | 无 | README MIT；仅设计参考 | 是 | 是 | 否 | PASS | — |
| 6 | Pew Pew Pew: Danger Zone! | `930ab15d2097cd32b55b8e7588b675cf57261b8d` | 炸弹/拾取强化体验 | 无 | MIT 代码；音乐/字体另计；未使用 | 是 | 是 | 否 | PASS | — |
| 7 | 飞机/地景/雾/音效 | ImageGen + 项目合成 | 未发现第三方素材 | `garden_guard_s5_sky/`、`sky_audio.gd` | 项目生成；AI 条款待固化 | 是 | 是 | 是 | P2 | 补生成记录 |

### 4.14 打字模式

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | KuroCat | `3279a8af377c33149f9cd0318da0025a8d1427be` | `s5_typing_view.gd` 第 33-34 行、`s5_typing_gaze.gdshader`、`s5_typing_keyboard.json` 的 `source` | 三个文件 + `KUROCAT-LICENSE.txt` | MIT：保留版权行/全文；标注修改；只覆盖代码 | 是 | 是，`licenses/KuroCat-MIT.txt` | 是（PCK + 外置） | P3 | 已补总声明；角色图为项目自己的鸡／猫 |
| 2 | 原生 `typing_capture.dll` | 项目自写 C，Zig 编译 | 只调用 Windows Raw Input API；源码在 `tools/native/typing_capture.c` | `game/native/windows/typing_capture.dll` | 项目自有；无第三方代码 | 是 | 是 | 是 | PASS | 保留源码/构建脚本 |
| 3 | 旧 `duet.png` | 旧角色合图 | 0 处运行代码引用；2026-11-28 删除 | 已删除 | 不再随包 | 不适用 | 已移除登记 | 否 | 已解除 | 无需处理 |

### 4.15 商城 / 换装

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 无第三方代码 | — | 商城、衣柜、试穿、购买由项目脚本实现 | `s5_shop_view.gd`、`s5_cosmetics.gd` | — | 是 | 不适用 | 是 | PASS | — |
| 2 | MapleStory / GW2 / QQ 秀 / QQ 炫舞 | 官方页面/用户描述 | 商品网格、余额、试衣区、分类导航、试穿状态 | 无 | 商业产品；仅设计参考 | 是 | 是，参考登记 | 否 | PASS | 不复刻界面/素材 |
| 3 | TF2 商城源码 | `3e957b70b167929f120360115d359d1ecb4c1699` | 角色过滤、分类导航、排序、价格面板、预览入口 | 无 | Source SDK 许可；仅设计参考 | 是 | 是 | 否 | PASS | 不使用其代码 |
| 4 | SuperTuxKart / skinsdb | 未固定 | 选择刷新、缩略图目录、分页、选择回调 | 无 | GPL；仅设计参考 | 是 | 是 | 否 | P2 | 保留独立实现证据 |
| 5 | 守卫/怪物换装 | 项目概念图生成 | 当前皮肤、蒙版、伪装为篮球鸡／萝卜猫的颜色和服饰变体；商品名为青藤主场装/莓红客场装/暮灰虎斑装/雪绒虎斑装 | `garden_guard_s5_shop/`、`shop_disguises/` | 项目自有；AI 条款按 3.5 | 是 | 是 | 是 | P2（AI 条款） | 补生成记录 |
| 6 | 商城图标/字体 | 项目自绘 + Noto | 未发现第三方图标包 | `garden_guard_s5_shop*/`、字体 | 项目自有；Noto OFL | 是 | 是 | 是 | PASS | — |

### 4.16 引擎、字体、音频与原生组件

| # | 项目 | 来源/版本 | 引用方式与证据 | 本地文件 | 许可/义务 | 商业闭源 | 已登记 | 进包 | 风险 | 修复/待办 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Godot Engine | 4.7.2 stable `ed1daf0bf` | 引擎与导出模板；`engine_licenses.gd` 生成完整清单 | `game/project.godot`、`export_presets.cfg` | MIT + 内置组件许可；保留全文/版权/免责 | 是 | 是，`licenses/Godot-and-third-party.txt` | 外置（安装目录） | PASS | 每次换模板重新生成并核对 |
| 2 | Noto Sans CJK SC | 2.004 | 全局字体 | `game/assets/fonts/` | OFL 1.1 | 是 | 是 | 是（PCK + 外置） | PASS | — |
| 3 | OpenTracks 音乐 | 曲目 22409 | 主线 BGM | `audio/music/` | 自定义；商业 BGM 允许；不得单独分发 | 是（作为 BGM） | 是 | 是 | P3 | 评估 PCK 加密/转码 |
| 4 | 项目合成音频 | 项目脚本/用户提供 V3 | 43 个 WAV；V3 已确认重制 | `game/assets/audio/` | 项目自有/CC0 登记；V3 见 3.2 | 是 | 是 | 是 | PASS | 保留生成与确认记录 |
| 5 | 原生 DLL | 项目自写 C | Windows Raw Input | `game/native/windows/` | 项目自有 | 是 | 是 | 是 | PASS | 保留源码 |

补充：运行工程没有 `addons/` 目录、没有 Steamworks SDK、没有 Unity/Unreal 运行时、没有第三方 GDExtension 库。`game/native/windows/typing_capture.dll` 是项目用 `tools/native/typing_capture.c` 和 Zig 编译的自有组件，只链接 Windows 系统库；Zig 编译器本身不随游戏分发。

## 5. A–F 分类统计

| 类别 | 数量 | 项目 |
| --- | --- | --- |
| A. 实际引入的第三方源码或插件 | 1 | Godot Engine（引擎，不是插件，但按实际依赖处理） |
| B. 实际改写、翻译、移植的第三方代码 | 7 | KuroCat、Skill Tree Kit、Godot-Slot-Machine、Pinhead、godot_bubbleshooter、godot-breakout、Shapita Card Shop Lite |
| C. 实际使用的第三方素材、字体、音频 | 3 | Noto CJK、Brown Bunny、OpenTracks |
| D. 仅参考玩法/算法/交互，独立实现 | 约 30 个项目 | 见 `THIRD-PARTY-REFERENCES.md` 第 1–6 节 |
| E. 已移除/不进入当前发行版本 | 5 | 旧 `duet.png`、Ben's Booster Pack 3D 模型、Card_Game_Frames、Blobsmith、旧 VPet C# 参考 |
| F. 来源或许可不明确，需人工核实 | 5 | nipunbatra/pinball、davda54/tower-defense-unity、orimizu/MiniShooter-Godot、BetterTyped/react-cards-opening、M4rdine/space-shooter（README 声明 MIT 但无根 LICENSE） |

说明：D 类数量按“项目”计，不按文件计；同一项目可能在多个模块出现。E 类只表示当前不随发行，不代表历史版本没有义务；历史发行包与备份未改动。F 类不得直接判定为合规。

## 6. 已完成的修复

### 6.1 角色替换与旧图清理

- 逐张核对 `portraits`、`battle`、`life`、`life_hd`、`album`、`shop skins/masks`、`shop_disguises`、`typing`：当前图像为篮球鸡／萝卜猫；无旧大肥鱼／Claude 角色图。
- 删除 `game/assets/garden_guard_s5_typing/duet.png` 与 `.import`。该图是旧蓝发鲸鱼娘＋橙发 Claude 娘合图，0 处运行代码引用。
- `tools/policy_garden_guard_s5_typing.json` 移除 `s5_typing_duet` 登记，只保留 `cat`/`slender`。
- `tools/check_s5.py` 移除 duet 文件/哈希检查；`retired_typing` 只保留已退役的 cat 图层路径。
- `tools/tests/test_s5_assets.py` 删除针对 duet 的测试。
- 在 `research/garden-guard/s5/art_direction.md` 顶部加历史说明，标明旧形象已停用；同步更新 `tools/policy_garden_guard_s5.json` 的 `s5_provenance` 哈希和 `tools/policy_garden_guard_s5_shop.json` 的 `frozen_baseline` 哈希，保持冻结检查一致。`S5Checker.check_profile()` 复检 951 张图、0 错误。
- 玩家可见名称已由 `GUARDIAN_DISPLAY_NAMES` 映射为篮球鸡／萝卜猫；伪装商品名已改为青藤主场装／莓红客场装／暮灰虎斑装／雪绒虎斑装。

### 6.2 水果机音效更正

- `research/garden-guard/audio_manifest_s5_fruit_machine_v3.json` 的两个命中音 `rights` 改为 `User-supplied V3 remake; no Aigei sample per project confirmation (2026-11-28); see verification`。
- 顶层增加 `verification`，记录项目方确认、波形比对结果和工作区无爱给网源文件。
- `licenses/manifest.json` 移除 `fruit-machine-aigei-hit` 阻断和 `fruit-machine-other-v3` 待核实项。

### 6.3 许可归档

- 新增 `licenses/Godot-and-third-party.txt`：用本机 Godot 4.7.2 实际生成，107,672 字节，含引擎 MIT、版权信息、内置第三方许可清单。
- 新增完整许可副本：`Noto-CJK-OFL.txt`、`KuroCat-MIT.txt`、`Skill-Tree-Kit-MIT.txt`、`Godot-Slot-Machine-MIT.txt`、`Pinhead-MIT.txt`、`Arcade-Bubbles-MIT.txt`、`Arcade-Breakout-MIT.txt`、`Shapita-Foil-MIT.txt`。
- 新增 `licenses/OpenTracks-Sweet-Shade.md`：曲目、作者、许可结论、禁止用途与本地文件。
- 更新 `licenses/Brown-Bunny-source.md`：补充允许/待确认/不得的使用范围。
- 更新 `licenses/KuroCat-source.md`：明确 MIT 只覆盖代码，列出实际改写的三个本地文件，并说明当前角色为鸡／猫。
- 新增 `licenses/README.md`：文件索引与维护规则。
- 新增 `licenses/manifest.json`：11 个已清组件、0 个阻断、4 个待核实项、2 条已解除记录。

### 6.4 总声明与参考登记

- 重写 `THIRD-PARTY-NOTICES.txt`：新增 Godot、Noto、Skill Tree Kit、Slot Machine、Pinhead、Bubble Shooter、Breakout；修正 KuroCat 的角色表述；为每项补本地文件路径。
- 新增 `THIRD-PARTY-REFERENCES.md`：登记塔防、小游戏、桌宠、卡包/商城、空战、引擎工具等设计参考，区分 D/E/F 类，明确“未复制”的边界。
- 保留原有 Brown Bunny、KuroCat、Shapita、OpenTracks、萝卜空战条目，不覆盖原始版权人信息。

### 6.5 发行配置

- `game/export_presets.cfg` 的 `include_filter` 新增：
  - `scripts/garden_guard/GODOT-SLOT-MACHINE-LICENSE.txt`
  - `scripts/garden_guard/PINHEAD-LICENSE.txt`
- `application/copyright` 改为指向 `THIRD-PARTY-NOTICES.txt`，并保留 Brown Bunny、Noto、Godot 的关键信息。
- `tools/package_s5.py` 与 `tools/package_s5_multilane.py` 改为调用 `license_registry.stage_licenses()`，统一复制总声明、参考登记、`licenses/` 全文和组件清单。
- `stage_licenses()` 在存在阻断项时拒绝生成商业发行目录；当前阻断为 0，严格模式可通过。
- 不再依赖 `s5_sky_notices.stage_notices()` 作为唯一许可暂存入口；该模块与测试保留，避免破坏既有引用。

### 6.6 自动化检查

- 新增 `tools/license_registry.py`：
  - 校验 manifest 必填字段、组件 ID 唯一、A/B/C 分类、状态合法。
  - 校验 `license_file`、`local_files`、`supporting_files` 真实存在。
  - 校验每个 `pck_path` 被 `export_presets.cfg` 的 `include_filter` 覆盖。
  - 校验 PCK 内许可副本与归档副本的 SHA-256 一致。
  - 扫描运行代码中的上游作者/项目标记；发现未登记标记即报错。
  - 扫描 GPL/AGPL/CC BY-NC 等 copyleft/非商业标记进入运行内容即报错。
  - 校验总声明提及每个已清组件。
  - `stage_licenses()` 复制外置许可并生成 `licenses/COMPONENTS.txt`；不复制内部 `manifest.json`。
  - `check_staged()` 校验发行目录是否缺许可、是否误带 `UNRESOLVED-RIGHTS.md` 或内部 manifest。
- 新增 `tools/check_licenses.py`：命令行入口，支持 `--allow-blocked`、`--report`、`--staged`。
- 新增 `tools/tests/test_license_registry.py`：7 项测试，覆盖结构、导出过滤、总声明、严格暂存、商业暂存拒绝、Pinhead 副本一致、预设关键项。
- `tools/check.ps1` 在资产检查后自动运行 `check_licenses.py --allow-blocked`，把结构错误挡在日常检查里。

### 6.7 项目规范

- `AGENTS.md` 新增“第三方版权与开源许可证（永久规则）”：引入前核查、公开仓库不等于可商用、优先宽松许可、GPL/NC/不明确需单独批准、代码与素材分开、改写仍可能侵权、同步更新声明与完整许可、设计参考单独登记、禁止 AI 改写规避、检查导出与打包、无法确定必须报告、不改历史包。

## 7. 仍需人工处理

| 优先级 | 事项 | 负责人/需要谁 | 完成标准 |
| --- | --- | --- | --- |
| P2 | Garden Guard 商标检索 | 用户/法务 | 在目标地区按相关类别检索，留存报告；必要时改名 |
| P2 | ImageGen 条款与 Steam 问卷 | 用户/发行 | 逐批绑定模型、日期、条款版本、输入；完成 Content Survey |
| P2 | GPL/无许可参考的独立实现复核 | 工程 | 对塔防、打砖块、弹珠、空战做一次人工代码对照；保留记录 |
| P3 | OpenTracks 音频提取风险 | 工程/发行 | 评估 PCK 加密或转码；商店/宣传不单独提供音频 |
| P3 | Brown Bunny DLC/周边边界 | 用户 | 向作者取得改绘商品/周边的书面确认 |
| P3 | Pinhead 旧代码位置 | 工程 | 已修正许可文本；若删除旧 `play_ball` 机台，重新评估 MIT 义务 |
| 可选 | 清除 `research/` 旧角色参考图 | 用户/工程 | 需同步更新 `tools/policy_garden_guard_s5.json` 的冻结哈希；当前不随发行，不影响许可 |

## 8. 发行前检查清单

在用户明确授权构建后，按顺序执行：

```bash
# 1. 结构、文件、导出过滤、代码标记、总声明
python -X utf8 tools/check_licenses.py

# 2. 日常资产/工程检查（含许可结构检查）
powershell -NoProfile -File tools/check.ps1

# 3. 许可登记单元测试
python -X utf8 -m unittest tools.tests.test_license_registry -v

# 4. 打包后校验发行目录
python -X utf8 tools/check_licenses.py --staged builds/<release-folder>
```

发行目录必须包含：

- `THIRD-PARTY-NOTICES.txt`
- `THIRD-PARTY-REFERENCES.md`
- `licenses/README.md`
- `licenses/COMPONENTS.txt`
- `licenses/Godot-and-third-party.txt`
- `licenses/Noto-CJK-OFL.txt`
- `licenses/Brown-Bunny-source.md`
- `licenses/KuroCat-MIT.txt`、`licenses/KuroCat-source.md`、`licenses/Skill-Tree-Kit-MIT.txt`、`licenses/Godot-Slot-Machine-MIT.txt`、`licenses/Pinhead-MIT.txt`
- `licenses/Arcade-Bubbles-MIT.txt`、`licenses/Arcade-Breakout-MIT.txt`、`licenses/Shapita-Foil-MIT.txt`
- `licenses/OpenTracks-Sweet-Shade.md`
- `licenses/Radish-Sky-sources.md`（若空战模块随包）

不得包含：

- `licenses/manifest.json`（内部审计登记）
- `licenses/UNRESOLVED-RIGHTS.md`（内部测试构建标记）
- `tmp/`、`research/`、`backup/`、`tools/`、`design/` 整目录
- 旧 `duet.png`、旧角色参考图、参考视频、卡包未裁原图、第三方素材包

## 9. 证据与复核

### 9.1 代码证据

- `game/scripts/garden_guard/s5_talent_tree.gd` 第 3-5 行：Skill Tree Kit 改编与固定 commit。
- `game/scripts/garden_guard/s5_slot_view.gd` 第 172-173 行：Slot Machine 改编与许可文件。
- `game/scripts/garden_guard/s5_typing_view.gd` 第 33-34 行：KuroCat 改编与许可文件。
- `game/scripts/garden_guard/s5_arcade_deluxe.gd` 第 263 行：mads-fs 挡板反弹。
- `game/scripts/garden_guard/s5_arcade_view.gd` 第 972 行：Civax 泡泡表现。
- `game/scripts/card_pack/shaders/holographic_foil.gdshader` 第 5 行、`rays.gdshader` 第 4 行：Shapita。
- `game/scripts/garden_guard/PINHEAD-LICENSE.txt`：Pinhead 位置说明已改为 `s5_pinball.gd`。
- `game/data/s5_typing_keyboard.json` 第 2 行：KuroCat 键盘布局来源。
- `game/scripts/garden_guard/s5_balance.gd` 第 21 行：`GUARDIAN_DISPLAY_NAMES={"deepseek":"篮球鸡","claude":"萝卜猫"}`。

### 9.2 角色核对证据

- 视检文件：`portraits/{deepseek,claude}.png`、`battle/{deepseek,claude}/idle.png`、`life_hd/{deepseek,claude}/idle.png`、`album/{deepseek,claude}.png`、`shop/skins/claude/battle/idle.png`、`shop/masks/claude/claude_garden/battle/idle.png`、`shop_disguises/{claude_coco,deepseek_gamini}/battle/idle.png`。
- 旧图 `typing/duet.png`：视检确认是旧蓝发鲸鱼娘＋橙发 Claude 娘；`grep` 无运行引用；已删除。
- `game/data/s5_shop_disguises.json` 商品名：青藤主场装、莓红客场装、暮灰虎斑装、雪绒虎斑装。
- `game/data` 未检出 DeepSeek、Claude、豆宝、可可、Gamini、Gqt 等玩家可见字符串。

### 9.3 音频证据

- `research/garden-guard/audio_manifest_s5_fruit_machine_v3.json`：`verification` 与两个命中音的 `rights`。
- `game/scripts/garden_guard/s5_slot_sounds.gd` 第 9、12 行：两个文件被运行代码引用。
- 互相关结果见 3.2；项目方确认 V3 为参考后重制，与爱给网无关。

### 9.4 上游许可核对

本次拉取并核对的代表性上游 `LICENSE`：

- Godot 4.7.2：本机引擎生成，MIT + 内置组件。
- KuroCat `3279a8af...`：MIT，Copyright (c) 2026 KuroCat Contributors。
- Skill Tree Kit `ad47763d...`：MIT，Copyright (c) 2026 Benny (BennyTheHeal)。
- Godot-Slot-Machine `ce6596fb...`：MIT，Copyright (c) 2019 Fabian Bolte。
- Pinhead `1640378b...`：MIT，Copyright (c) 2022 MarcPhi。
- godot_bubbleshooter `3d38de85...`：MIT，Copyright (c) 2026 Civax。
- godot-breakout `c9b7e84c...`：MIT，Copyright (c) 2024 Mads。
- professor-pinball `07d050d5...`：MIT，Copyright (c) 2019 Don Bisdorf。
- Una1n/Arkanoid：GPL-3.0（`LICENSE.md`）。
- Mindustry：GPL-3.0。
- VPet：Apache-2.0。
- SuperTuxKart：GPL-3.0-or-later。
- skinsdb：GPL-3.0（README）。
- SpaceCadetPinball：MIT（代码）；原版资源另计。
- JotJunior/space-pinball：MIT。
- SparrowWorks/Brick-Breaker、shermy99/06-Juicy-Breakout、rajandiappan/rusty-breakout：MIT。
- grapefrukt/juicy-breakout：Zlib。
- nipunbatra/pinball、davda54/tower-defense-unity、orimizu/MiniShooter-Godot：未找到根许可证。
- M4rdine/space-shooter、hupingin/fight：README 声明 MIT。
- foosel/pew-pew-pew-danger-zone：MIT（代码）；音乐/字体另计。

### 9.5 Git 历史追溯

- `faf9b11`（2026-11-18，S1–S5 主体代码）一次性加入 `PINHEAD-LICENSE.txt`、`GODOT-SLOT-MACHINE-LICENSE.txt`、`SKILL-TREE-KIT-LICENSE.txt`。三份文件从进入仓库起就存在，但直到本次才并入总声明和导出/打包清单。
- `dac6eae`（2026-11-26，打字模式重建）加入 KuroCat 代码、键盘布局数据和 `KUROCAT-LICENSE.txt`；`f632fce`（2026-11-27，卡面重建）加入 Shapita Shader 与 `Shapita-Foil-MIT.txt`。
- `97eee7a`（2026-11-26）首次建立 `THIRD-PARTY-NOTICES.txt` 并排除本地音乐母带；`f632fce` 增补卡包条目。
- `b2cd154`（2026-11-27）加入水果机 V3 音频与 `audio_manifest_s5_fruit_machine_v3.json`；该清单的 Aigei 标注已在 2026-11-28 更正。
- `6b1d455`（2026-11-24）把两位守卫刷新为篮球鸡／萝卜猫；`2ce1697` 重建伪装；旧 `duet.png` 未随之替换，本次已删除。
- `165adde`（2026-11-27）把弹珠台拆成规则/布局/机台；Pinhead 的挡板弹簧代码随迁移进入 `s5_pinball.gd`，而许可文本仍指向旧的 `s5_arcade_deluxe.gd`。本次已修正。
- 旧发行包不在 `builds/`（当前为空），历史备份和冻结包未改动；本报告无法核对已发布 EXE/PCK 的许可文件，只按源码与历史记录判断。

### 9.6 可复核命令

```bash
git log --all -S"MIT License" -- game/scripts
git log --diff-filter=A --oneline -- game/scripts/garden_guard/PINHEAD-LICENSE.txt
python -X utf8 tools/check_licenses.py --report tmp/checks/license_check.json
python -X utf8 tools/check_licenses.py --staged <folder>
grep -rn "duet\|s5_typing_duet" game tools | head
```

## 10. 版本记录

| 日期 | 变更 |
| --- | --- |
| 2026-11-24 | 前一轮商业发行版权与素材授权审查，覆盖角色、卡包、字体、引擎与部分代码 |
| 2026-11-28 | 本次全项目第三方许可审计：补齐 11 项实际依赖；新增 manifest、许可收集与校验、总声明、参考登记、AGENTS.md 规范；修正导出过滤与 Pinhead 位置说明 |
| 2026-11-28 | 第二轮核对：确认角色已替换为篮球鸡／萝卜猫，删除旧 `duet.png` 并移除登记；项目方确认水果机 V3 音效与爱给网无关，更正清单并移除阻断。当前 P0/P1 为 0，保留 4 项 P2、3 项 P3 |

本次没有修改玩法、经济、数值、概率、UI、存档结构或游戏美术；删除的是已停用的旧 `duet.png`；没有生成 EXE、PCK、ZIP 或覆盖历史发布包。
