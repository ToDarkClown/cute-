# 第三方设计参考登记

本文件登记《守住萝卜田与桌边团子兔》在开发中阅读、比较或评估过，但**没有**把其代码、插件、图像、字体、音频、模型或关卡复制进运行工程的外部项目。它们属于审计分类中的 D 类（仅参考玩法、算法原理或交互设计，独立实现）或 E 类（已移除、不再进入当前发行版本）。

本文件不是许可证依赖清单。实际随游戏分发的第三方内容登记在 `THIRD-PARTY-NOTICES.txt` 与 `licenses/manifest.json`。如果未来从下列任一项目复制代码、常量表、着色器、素材或将其作为插件引入，必须先升级为 A、B 或 C 类，补充完整许可文本并更新发行声明；不能继续以“设计参考”名义使用。

核对日期：2026-11-28。固定版本优先记录开发时实际阅读的 commit；没有固定 commit 的条目按仓库当时的主分支记录，并在结论中标注“未固定版本”。

## 1. 塔防、波次与战斗

| 项目 | 作者 | 版本 | 许可 | 参考内容 | 本项目实现 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| [保卫萝卜4 卧兔藏龙第四关攻略](https://www.18183.com/gonglue/202206/4008535.html) | 18183 整合 | 2022-06-22 攻略 | 仅阅读 | 清障时机和拐角布防的取舍 | M0 地图讨论，未实施 | D 类，未复制图文、关卡或素材 |
| [Bloons TD 6 多路策略讨论](https://www.reddit.com/r/btd6/comments/1dcdf25/) | r/btd6 社区 | 玩家经验，版本未固定 | 仅阅读 | 轮路与终点交汇处的价值 | M0 地图讨论，未实施 | D 类，仅用于提出对照问题 |
| [明日方舟地形条目](https://wiki.biligame.com/arknights/%E5%9C%B0%E5%BD%A2) | PRTS / BWiki 社区条目 | 网页，未固定版本 | 仅阅读 | 地形的通行和部署属性分离 | M0 地图讨论，未实施 | D 类，未复制地图、数据或素材 |
| [王国保卫战南港实机](https://www.bilibili.com/video/BV1154y1Z7dd/) | 纯爱推土机（上传者） | 初代南港，战役 | 仅观看 | 在拐点把阻挡与集中火力组合 | 主线试玩讨论，未实施 | D 类，未复制内容 |
| [气球塔防 6 猴子草甸](https://www.bilibili.com/video/BV1YK411w7WT/) | 氵氵龙（上传者） | 简单标准，第一分集 | 仅观看 | 把新增资源集中投给已有单位 | 主线试玩讨论，未实施 | D 类，未复制内容 |
| [植物大战僵尸原版实况](https://www.bilibili.com/video/BV1tA411Y7ny/?p=8) | 渣渣乐color（上传者） | 白天 1-8 和 1-5 | 仅观看 | 用临时防御换发展时间，同地图改变操作 | 主线试玩讨论，未实施 | D 类，未复制内容 |
| 《保卫萝卜》用户提供的实机录像 | 录像作者未核实 | 139528173-1-192.mp4，游戏版本未核实 | 未取得素材使用许可 | 战斗中分配火力、收益即时再投入、暂停决策 | 仅用于讨论田地开垦和守卫协作原型，尚未实施 | D 类。未引入录像、画面、声音、代码或关卡。 |
| [Mindustry](https://github.com/Anuken/Mindustry) `SpawnGroup.java`、`Waves.java` | Anuken | `19a0f40d44514f4802a8b79770456e7e32e34da0` | GPL-3.0 | 出怪组把物种、起止波、跨波间距、数量增长与上限分开；波次配置分段引入单位并单列首领波 | 本项目用 `game/data/` 的怪物模板、波次组、路线时序和 20Hz 固定步长自行实现；字段命名、数值和生成器均不同。逐项对照见 `design/garden-guard/balance_v2/sources.json` | D 类。未复制代码或数据表。GPL 义务不触发；若未来移植任何生成器代码，必须先取得 GPL 兼容方案或重写。 |
| [tower-defense-unity](https://github.com/davda54/tower-defense-unity) `EnemySpawner.cs` | davda54 | `83e353efedd3815c276a7c94f7a01fd3ef8a0d5e` | 仓库未找到根许可证 | 把数量、物种、出生间隔和休息时长拆成独立字段 | 本项目扩展为每波多路线组、组内秒数与清场准备期；未使用 Unity 代码或帧率驱动计时 | D 类。许可不明确，只保留字段拆分这一通用设计；未复制表达。 |
| [Kingdom Rush Battles 护甲指南](https://support.ironhidegames.com/support/solutions/articles/4000223666-armor-types-breakdown-kingdom-rush-battles-guide)、[入门指南](https://support.ironhidegames.com/support/solutions/articles/4000223620-kingdom-rush-battles-beginners-guide) | Ironhide Game Studio | 2025-11-03 页面 | 官方公开说明，非开源许可 | 物理护甲与术式抗性分工；远程位放在兵营后方 | 8 名守卫的物理/术式分工、图鉴抗性与布阵协同由本项目数值表实现 | D 类。只参考公开规则说明，未使用游戏素材或代码。 |
| [Bloons TD 6 v42.0 公告](https://store.steampowered.com/news/posts/?appids=960090&enddate=1715632434&feed=steam_community_announcements) | Ninja Kiwi | 2024-04-07 公告 | 官方公开公告 | 伤害、间隔、射程、价格与目标优先级分别调整；群攻路线的短板 | 按单体、群体、控制和支援任务定价，用离散命中次数做平衡检查 | D 类。历史公告只作设计案例，不宣称当前版本规则。 |
| [Factorio FFF-318 / FFF-361](https://www.factorio.com/blog/post/fff-318) | Wube Software | 官方博客 | 官方公开文章 | 常驻摘要、按需详情、明确费用和失败条件 | 教学提示结构由本项目 UI 与数据实现 | D 类。未使用游戏素材或代码。 |
| [保卫萝卜4 发行资料](https://apps.apple.com/cn/app/id1123876959) | 飞鱼科技 | 公开商店页 | 商业产品，版权所有 | 双入口、转角、汇合点与关键火力覆盖的通用塔防思路 | 路线、波次和守位由本项目关卡数据与规则层实现 | D 类。未使用该作美术、音频、关卡或代码。名称与商标风险另见审计报告。 |

## 2. 小游戏：弹珠、打砖、泡泡、祖玛、接种子

| 项目 | 作者 | 版本 | 许可 | 参考内容 | 本项目实现 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| [Professor Pinball's Castle](https://github.com/dbisdorf/professor-pinball) | Don Bisdorf | `07d050d519a5ca9881df6e28dd1d62c0d02234c5` | MIT | 独立挡板、弹簧发球器、触发装置与灯光反馈的分工；球体形状 CCD；多球回到一颗时结束 | `s5_pinball.gd` 自建场地、胶囊碰撞、任务与计分；未引入 Table.tscn、Ball.tscn 或上游美术 | D 类。上游 MIT 文本已保留在 `licenses/arcade_sources/pinball-MIT.txt` 作为预防性记录，但不把它列为实际依赖；实际挡板弹簧改写来自 Pinhead。 |
| [nipunbatra/pinball](https://github.com/nipunbatra/pinball) | Nipun Batra | `2ed01861bf68bf3eaecc12cb29949114a75e2a6c` | 未找到根许可证 | 小步长碰撞、静置接触与冲击使用不同摩擦、台板底图单独生成 | 本项目用 2D 向量与胶囊/线段扫掠自行实现；未使用其 HTML/JS 或 Swift 代码 | D 类，但许可不明确。只阅读实现思路；若未来发现任何代码表达复用，必须停止发行并替换。列入人工复核。 |
| [JotJunior/space-pinball](https://github.com/JotJunior/space-pinball) | JotJunior | `cd39a2fd9e1f8798d249798cd547eb87f296c061` | MIT | 物理命中事件驱动任务、接触冷却与碰撞分离、配置/渲染/精灵/合成音效各有入口 | 任务推进、碰撞冷却、场地配置与 PCM 合成由本项目脚本实现 | D 类。未复制代码或素材。 |
| [SpaceCadetPinball](https://github.com/k4zmu2a/SpaceCadetPinball) | k4zmu2a | `cb9b7b886244a27773f66b0b19fdc2998392565e` | 代码 MIT；原版游戏资源另计 | 任务、计分与多球状态；旋转计时；洞穴捕获与释放 | 花园弹珠台只参考任务推进、洞穴和多球的节奏；未使用 C++ 代码、原版资源或台面 | D 类。原版《3D Pinball for Windows》的资源权利不属于 MIT，本项目未使用。 |
| [grapefrukt/juicy-breakout](https://github.com/grapefrukt/juicy-breakout) | Martin Jonasson、Petri Purho | 未固定 commit | Zlib | 入场缓动、撞击形变、短寿命碎片和音高变化 | 打砖块的形变只更新绘制节点；宽度与位置由规则层计算；音效由 PCM 合成 | D 类。未复制 ActionScript 代码或素材；Zlib 不触发义务。 |
| [shermy99/06-Juicy-Breakout](https://github.com/shermy99/06-Juicy-Breakout) | shermy99 | 未固定 commit | MIT | Godot 教学版的挡板脚本与撞击表现 | 本项目使用自己的扫掠物理和事件队列 | D 类。若未来复制其挡板脚本，需补 MIT 声明。 |
| [SparrowWorks/Brick-Breaker](https://github.com/SparrowWorks/Brick-Breaker) | SparrowWorks | 未固定 commit | MIT | 击点控制反弹、独立关卡资源、带图标的落下道具、数据分工 | 本项目用圆扫掠算法、八列关卡数据与自建道具表 | D 类。未复制 `ball.gd` 或关卡定义。 |
| [Una1n/Arkanoid](https://github.com/Una1n/Arkanoid) | Una1n | 未固定 commit（main） | GPL-3.0 | 不同布局为加宽、减速、连射和磁吸创造用途；掉落权重和效果启用流程 | 本项目使用可并存的计时强化、关卡指定幸运掉落和字典式固定步长模拟。对照上游 `powerup.gd`、`paddle.gd`、`brick.gd`、`world.gd`，其 Node/Tween/场景架构、标识符和数值与本地实现不同 | D 类。未复制 GPL 代码；GPL 义务不触发。由于上游是 GPL，保留对照记录并列入人工复核；若未来移植任何片段，必须改为独立实现或取得兼容授权。 |
| [rusty-breakout](https://github.com/rajandiappan/rusty-breakout) | Rajasekaran Andiappan | 未固定 commit | MIT | 石砖与爆炸砖的耐久反馈、连锁对路径的作用 | 砖阵、爆炸半径与同规则步结算由本项目设计 | D 类。未复制 Rust 代码或素材。 |
| [LeanEntropy/godot_bubbleshooter](https://github.com/LeanEntropy/godot_bubbleshooter) | Civax / LeanEntropy | `3d38de85c9f9a915b30abc71a5a6625041318e4d` | MIT | 消除放大淡出、浮动计分、悬空球分开下落 | **实际改写**了表现时序，登记为 B 类，见 `THIRD-PARTY-NOTICES.txt` 与 `licenses/Arcade-Bubbles-MIT.txt` | 不是纯设计参考。此处保留条目用于说明来源；许可义务按 B 类履行。 |
| [mads-fs/godot-breakout](https://github.com/mads-fs/godot-breakout) | Mads | `c9b7e84c6e6e52b55d6c9c578ca057313f68a834` | MIT | 待发球随挡板移动、击中挡板后加速、清场推进 | **实际改写**了旧 `play_ball` 机台的挡板反弹加速，登记为 B 类 | 不是纯设计参考。V2.3 新打砖块已改为自建扫掠物理，但旧机台代码仍在工程内，MIT 义务继续保留。 |

## 3. 桌宠、打字与角色动作

| 项目 | 作者 | 版本 | 许可 | 参考内容 | 本项目实现 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| [VPet](https://github.com/LorisYounger/VPet) `MainDisplay.cs` | LorisYounger | 未固定 commit | Apache-2.0 | 摸头、喂食、提起与开始/循环/结束动画的组织；桌边显示与互动入口 | 本项目为 Godot/GDScript，自建 `s5_pet_motion.gd`、`s5_companion.gd` 与状态机；未使用 WPF、C# 或 VPet 动画 | D 类。Apache-2.0 义务不触发；未复制代码或素材。 |
| [Bongo Cat](https://store.steampowered.com/app/3419430/Bongo_Cat/) | Irox Games 等 | 商业产品 | 版权所有 | 桌边按键陪伴的通用概念 | 打字模式使用自绘角色、独立键盘布局与判定；未使用 Bongo Cat 图像、音频或代码 | D 类。通用“桌边宠物+按键反馈”机制不构成复制。 |
| [KuroCat](https://github.com/qianyiai/kurocat) | KuroCat Contributors | `3279a8af377c33149f9cd0318da0025a8d1427be` | MIT | 键盘布局、弹簧视线、蜷爪与瞳孔约束 | **实际改写**，登记为 B 类，见 `licenses/KuroCat-MIT.txt` | 不是纯设计参考。角色图像未使用，但代码义务按 B 类履行。 |

## 4. 卡包、商城与界面

| 项目 | 作者 | 版本 | 许可 | 参考内容 | 本项目实现 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| [codevogel/faux-3d-perspective-shader-godot](https://github.com/codevogel/faux-3d-perspective-shader-godot) | CodeVogel | 未固定 commit | MIT | SubViewportContainer 上整张 2D 卡片的透视变换、90° 翻转切面与 UV 翻转 | `perspective.gdshader` 独立实现顶点投影、透视插值与翻面；对照后未发现移植代码段 | D 类。若未来复制其 Shader 代码，需补 MIT。 |
| [2D Holographic Card Shader](https://godotshaders.com/shader/2d-holographic-card-shader/) | AquaBaby | 页面版本 | 页面标注 CC0；示例图/视频另计 | 全息遮罩与随角度变化的反光 | 当前内层 Shader 只保留 Shapita 的代码；未从该帖复制代码 | D 类。页面另指向 Hei 的透视（MIT）与 thebasdagger 的 foil；本项目未保留其代码。 |
| [Hei 2D-perspective](https://godotshaders.com/shader/2d-perspective/) | Hei | 页面版本 | MIT | 2D 透视思路 | 未复制；`perspective.gdshader` 为独立实现 | D 类。 |
| [Shapita Card Shop Simulator Kit](https://shapita.itch.io/card-shop-simulator-kit) | Shapita | Card Shop Lite v1.0，上传 ID 20504796 | MIT（仅两份 Shader） | 全息纸纹/闪点哈希与放射光束公式 | **实际移植**，登记为 B 类，见 `licenses/Shapita-Foil-MIT.txt` | 不是纯设计参考。 |
| [react-cards-opening](https://github.com/BetterTyped/react-cards-opening) | BetterTyped | 未固定 commit | 仓库页标注 MIT；未找到根 LICENSE 文件 | 开包、飞卡、翻面与稀有度揭晓的交互节奏 | Godot 原生脚本自建 `card_pack_opening.gd`、`card_view.gd`、`rarity_reveal.gd`；未引入 React 代码 | D 类。许可标注为 MIT，但根许可文件缺失；只作交互参考，未复制代码。 |
| [card-pack-animations](https://github.com/samoyedscript/card-pack-animations) | samoyedscript | 未固定 commit | MIT | 开包演出节奏 | 同上，Godot 原生实现 | D 类。未复制代码。 |
| [Ben's Booster Pack 3D Model](https://itch.io/)（包外素材） | 未定位作者发布页 | 本地包 `../art pic/` | 包内 `Read Me.txt` 自定义：允许个人/商业项目内使用，禁止重传、转售模型或声称原创 | 立式卡包比例、锯齿撕口、四角铆钉、封口带、底部铭牌位 | 仅作造型参考；未导入网格、贴图或代码；卡包美术为自生成 2D 图片 | E 类（包外，不随发行）。保留原包与许可记录，Steam 无需附带。 |
| [Card_Game_Frames_and_Icons_v1.0](https://reodesuxz.itch.io/free-card-game-frames-icons)（包外素材） | reodesuxz | v1.0 | 自定义：允许商业项目及修改，署名可选；禁止独立/素材包转售、转授权、AI 训练 | 卡框、宝石、星形卡背的通用构成 | 未导入；运行卡背与框线为本项目自绘/生成 | E 类（包外，不随发行）。若未来纳入，按嵌入游戏使用并保留许可。 |
| [MapleStorySEA NEXT 商城展示](https://maplesea.com/next/revamp/) | Nexon | 官方页面 | 商业产品，版权所有 | 商品网格、顶部余额、角色试衣区、试穿物品栏、操作按钮排布 | 本项目商城布局与交互自建；未使用截图、图标或代码 | D 类。只参考信息组织。 |
| [TF2 商城页源码](https://github.com/ValveSoftware/source-sdk-2013/blob/3e957b70b167929f120360115d359d1ecb4c1699/src/game/client/tf/vgui/store/v2/tf_store_page2.cpp)、[商品预览源码](https://github.com/ValveSoftware/source-sdk-2013/blob/3e957b70b167929f120360115d359d1ecb4c1699/src/game/client/tf/vgui/store/v2/tf_store_preview_item2.cpp) | Valve | `3e957b70b167929f120360115d359d1ecb4c1699` | Source SDK 许可，非通用开源许可 | 角色过滤、分类导航、商品排序、价格面板、独立角色模型面板 | 商城为 Godot 自建；未复制 C++ 代码或 UI 资源 | D 类。只阅读组织方式；Source SDK 许可不允许把其代码用于独立商业游戏，本项目未使用。 |
| [SuperTuxKart 角色选择](https://github.com/supertuxkart/stk-code/blob/master/src/states_screens/kart_selection.cpp) | SuperTuxKart 团队 | 未固定 commit | GPL-3.0-or-later | 选择变化时刷新模型、独立展示实例、动作展示 | 本项目商城角色预览为自建 Control/SubViewport 逻辑 | D 类。未复制 GPL 代码；GPL 义务不触发。 |
| [skinsdb](https://github.com/minetest-mods/skinsdb/blob/master/formspecs.lua) | minetest-mods | 未固定 commit | GPL-3.0（README） | 皮肤预览图、商品式图片按钮、分页、选择回调 | 本项目用缩略图目录、外观定义与试穿状态分离 | D 类。未复制 GPL/Lua 代码。 |
| [Guild Wars 2 衣柜说明](https://www.guildwars2.com/en/news/miniatures-and-finishers-in-your-account-wardrobe/) | ArenaNet | 官方文章 | 商业产品，版权所有 | 图像网格、已拥有状态、未拥有可预览、持续展示动作 | 本项目衣柜与试穿状态自建 | D 类。未使用素材或代码。 |
| [QQ 秀 / QQ 炫舞](https://qqshow.qq.com/) | 腾讯 | 用户指定方向 | 商业产品，版权所有 | 商品与角色并排、单击试穿、持续搭配 | 本项目商城交互自建 | D 类。用户描述作为方向，未复刻界面。 |

## 5. 血条、护甲与通用 UI

| 项目 | 作者 | 版本 | 许可 | 参考内容 | 本项目实现 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| [gdquest-demos/godot-make-pro-2d-games](https://github.com/gdquest-demos/godot-make-pro-2d-games) | GDQuest | 未固定 commit | MIT | 动画生命条与场景内血条组织 | `s5_goal_health.gd` 自建分段血条、残影与阈值配色 | D 类。未复制场景或脚本。 |
| [godot-x/health-bar](https://github.com/godot-x/health-bar) | Godot X | 未固定 commit | MIT | 形状绘制、圆角边框、阴影、数值标签、阈值配色 | 同上，自建绘制代码和项目图标 | D 类。未引入插件。 |
| [godot-demo-projects AStar / drag_and_drop](https://github.com/godotengine/godot-demo-projects) | Godot Engine contributors | 未固定 commit | MIT | 连通与网格查询；`_get_drag_data` / `_can_drop_data` / `_drop_data` 与拖放预览 | 路线与布阵使用项目自己的图结构；拖放使用 Godot 内置 API | D 类。官方示例只作 API 用法参考。 |
| [godot-statecharts](https://github.com/derkork/godot-statecharts) | derkork | 未固定 commit | MIT | 受条件约束的状态切换、定时转换与调试 | 项目使用自建状态机；未引入插件 | D 类。未复制代码。 |

## 6. 萝卜空战（纵版飞行射击）

| 项目 | 作者 | 版本 | 许可 | 参考内容 | 本项目实现 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| [BulletUpHell](https://github.com/Dark-Peace/BulletUpHell) | Dark Peace | `750d816c3b86655e53ea12d711333f9a8fb69e9b` | MIT | 模式发射、自定义弹道、追踪示例、Godot 4 编辑器入口、发射器 | 项目内限量池与自绘弹道；未引入插件或示例资源 | D 类。独立工程采样只用于性能评估，未复制代码。 |
| [Space Shooter](https://github.com/M4rdine/space-shooter-godot-game) | M4rdine | `e97e3db57448450bc3418341d4b77fce1aca2354` | README 声明源码 MIT；未找到根 LICENSE | 角色成长、敌机职责、六档主炮、并行副武器 | `sky_battle.gd` 自建武器档位与敌机池 | D 类。未复制代码；上游素材（Kenney 等）未使用。 |
| [MiniShooter-Godot](https://github.com/orimizu/MiniShooter-Godot) | orimizu | `ded99d0fe39f1e581da6aef57a22659d2fdd650d` | 审阅版本未发现根许可证 | 阶段表、血线触发节奏 | 本项目自建阶段与波次数据 | D 类，许可不明确。只参考节奏；未复制代码。 |
| [Star Raider](https://github.com/hupingin/fight) | hupingin | `534b32c5b06e80af8136057245cddaa35fbd5b8a` | README 声明 MIT | 敌机池、波次表、种子生成 | 原创 GDScript 配置与种子规则 | D 类。未复制 JSON 或代码。 |
| [Pew Pew Pew: Danger Zone!](https://github.com/foosel/pew-pew-pew-danger-zone) | Gina Häußge | `930ab15d2097cd32b55b8e7588b675cf57261b8d` | MIT（代码）；音乐、字体、插件另有许可 | 按键触发炸弹、拾取强化 | 本项目自建炸弹/强化与合成音效 | D 类。未使用其音乐、字体或插件。 |

## 7. 引擎、工具链与开发流程

| 项目 | 作者 | 版本 | 许可 | 使用方式 | 结论 |
| --- | --- | --- | --- | --- | --- |
| [Godot Engine](https://github.com/godotengine/godot) | Godot Engine contributors | 4.7.2-stable `ed1daf0bf` | MIT | 引擎与导出模板，实际依赖 | A 类，见 `licenses/Godot-and-third-party.txt`。 |
| [Godot 官方文档](https://docs.godotengine.org/en/stable/classes/class_window.html) | Godot Engine contributors | 4.7 文档 | 文档许可（CC BY 3.0 / 代码 MIT） | 查询 Window、透明、穿透和焦点能力 | D 类。只阅读文档，未复制示例代码。 |
| [codex-gamedev-kit](https://github.com/IlyasGameDev/codex-gamedev-kit) | Donchitos / IlyasGameDev | `b9364a8c9b150599deb3d6665b64f2121d6bd20f` | MIT | 参考 onboard、creative-director、test-evidence-review 的工作流 | D 类，开发工具，不随游戏分发。未复制脚本或 Hook。 |
| [godot-ai-skills](https://github.com/hbilal9/godot-ai-skills) | HBilal Khan | `4770a8baf392bbf0437536e23e3701f66f659d7c` | MIT | 参考导演阶段交接、玩法检查、HUD 可读性、音频事件 | D 类，开发工具，不随游戏分发。 |
| [godot-indie-game-skill](https://github.com/ProfesseurHaipeng/godot-indie-game-skill) | Haipeng | `fdd41e99c87b73cf544320284bf0b802b44deb8f` | MIT | 参考 art-and-visual-qa、run_qa.py 的启动与代表帧复核 | D 类，开发工具，不随游戏分发。 |
| Blobsmith | 未记录 | 未固定 | 未核实 | 岸线/动效组织的阅读参考 | E 类。工程内未发现其插件、图集或代码；项目使用程序绘制。 |
| Python、Pillow、Git、yt-dlp、Zig | 各自作者 | 本地工具 | 各自开源许可 | 构建、图像处理、版本控制、参考视频下载、原生 DLL 编译 | 开发工具，不随游戏分发；不属于游戏运行依赖。 |

## 8. 商业产品与网络梗的阅读边界

以下内容只用于理解品类、界面或玩家预期，没有复制美术、音频、代码、关卡、角色或商标素材：

- 《植物大战僵尸》系列：塔防与关卡节奏的品类参考。
- 《Bongo Cat》：桌边按键陪伴的品类参考。
- 《Suika Game》：合并玩法的品类参考；本项目连珠小径为独立规则与美术。
- 《保卫萝卜4》：双入口塔防的品类参考；未使用其角色、关卡、UI 或音频。
- 《Kingdom Rush》《Bloons TD 6》《Factorio》：公开规则说明与界面组织参考。
- 《MapleStory》《Guild Wars 2》《QQ 秀》《QQ 炫舞》：商城与衣柜的信息组织参考。
- 篮球鸡：用户确认的黑白篮球鸡造型，属于网络梗语境的再设计。它不复制特定摄影、绘画或赛事标识，但可能引发公众人物联想；该风险属于人格权/宣传风险，不是开源许可问题，发行前评估目标市场与宣传口径。

## 9. 维护规则

1. 新增“只看不抄”的参考项目时，把项目、作者、固定 commit、许可、参考内容、本地实现和结论写进本文件。
2. 一旦复制代码、着色器、常量表、素材或插件，立即从本文件移到 `licenses/manifest.json`，补完整许可文本，并更新 `THIRD-PARTY-NOTICES.txt`。
3. 不要用“AI 改写”作为规避许可的理由。改写后的代码仍可能构成衍生作品；许可判断看实际表达，不看是否换过语言或变量名。
4. 许可不明确的项目不得升级为实际依赖；必须保持独立实现，或先取得书面授权。

## 主动技能接触反馈参考（2026-12-17）

- [Anormal VFX Pix 动态作例](https://github.com/AlanUncommon/anormal-vfx-pix#showcase)：分离蓄势、峰值和裂解的动画结构。实际离线 SDK 的 MIT 使用独立记录在主许可；演示动画、声音、字体及纹样不进入项目。
- [Supergiant Games《Hades II》](https://www.supergiantgames.com/games/hades-ii/) / [开发商 Steam 演示](https://store.steampowered.com/app/1145350/Hades_II/)：接触处重音强于余韵，画幅大的人物或地图不靠全屏长时间闪动维持打击感。
- [Studio MDHR《Cuphead》原版预告](https://store.steampowered.com/app/268910/Cuphead/)：角色姿势、物体挤压及着点碎屑不同节奏，把硬冲击留给一拍。项目不复制其形状、动画或声音。
- [Riot VFX 更新开发文章](https://www.leagueoflegends.com/en-us/news/dev/dev-behind-the-scenes-of-vfx-updates/)：强度、辨识度及真实命中优先，弱化背景上持续很久的次要细节。

## G134 M2 · 密集布阵可读性参考（2026-12-21）

- [Age of Empires II: Definitive Edition · Update 35584](https://www.ageofempires.com/news/aoe2de-update-35584/)：Graphics 条目说明被攻城塔遮挡的单位显示轮廓。参考「保留场景且让遮挡后的单位仍可辨认」这一结果。
- [FINAL FANTASY XIV · Patch 7.0 Notes](https://na.finalfantasyxiv.com/lodestone/topics/detail/d7db61f938f9cea65e4c5cd261918edb036b3004)：与任务目标交互时可临时隐藏其附近其他玩家。G134 不隐藏角色，只借鉴优先保护当前操作对象的原则。
- [World of Warcraft · Midnight / Nameplate Improvements](https://worldofwarcraft.blizzard.com/en-us/news/24244455/)：重叠时改善姓名板的排列，并保持信息与单位的空间对应。借鉴单位归属和前后信息层级，不假定其内部算法。
- [Godot · CanvasItem](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html)：核对 y-sort、z_index 和 modulate 的职责。美术显示层与脚点命中分开；不以 z_index 更改交互规则。

- [Age of Empires IV · Season One Update](https://www.ageofempires.com/news/age-of-empires-iv-season-one-update-release-notes/)：在建筑与攻城器械重叠时优先选取器械。参考「绘制前后关系与输入优先级分开」；本作仍按脚底所属格选择，不移植其优先级。

以上为交互与引擎文档参考。未使用原作代码、素材或界面截图制作游戏内容。

## 守住萝卜田 M3-A 道路设计研究

- [Kingdom Rush 攻略 · Level Winner](https://www.levelwinner.com/kingdom-rush-beginners-guide-tips-tricks-strategies-to-vanquish-the-evil-forces/) 讨论弯道持续攻击、分兵和集中守瓶颈的选择。
- [Isle of Arrows · 开发者商店说明](https://store.steampowered.com/app/1946970/Isle_of_Arrows/) 介绍随机抽取中保留一定数量的不同功能地块。
- [Emberward · 开发者商店说明](https://store.steampowered.com/app/2459550?l=english) 介绍战前用有限墙块组织迷宫与塔位。

仅参考玩法取舍。未获取、复刻关卡或引入第三方代码、贴图、截图及数据。方案与演示中的参数均为本项目设计。

### M3-A 第二轮路线复选

- [Bloons TD 6 · Winter Park 实机页说明](https://www.youtube.com/watch?v=Af-UCeVSIis) 提到多个回环与短射程塔的配合。只参考文字说明中的布阵问题。
- [Axon TD · 开发者介绍](https://store.steampowered.com/app/2296550/Axon_TD_Uprising_Tower_Defense/) 提到连接岛屿与扩展布防空间。仅参考分区和连接的取舍。

路线选集使用本项目自绘坐标和几何示意，未引入第三方关卡、代码和素材。

### M3-B 六区景观填充

- [Kingdom Rush · Ironhide](https://www.ironhidegames.com/games/kingdom-rush) 参考森林、山地、荒原等战场的地域识别和布防差异。
- [Bloons TD 6 · Ninja Kiwi 地图编辑器说明](https://store.steampowered.com/news/posts/?appgroupname=Bloons+TD+6&appids=960090&enddate=1709170182&feed=steam_community_announcements) 参考地形、道路、道具分层及阻挡属性独立设置。

仅作设计研究。没有使用第三方地图数据、截图、代码或素材。HTML 使用项目工作树已有资源，未新增依赖。
