# 守住萝卜田 · 新版主线冒险手册

2026-12-27，基于工作区 ffadf80023c0100e3a587842ed1c6d0b8d8b0d7d 及当时未提交的 M8、M9、M10。接手时 git status -uall 有 55 个已修改、1408 个未跟踪文件。只新增下列两处文件。未改入口、战斗、表、正式资源、基线、存档或许可清单，未提交或打包。该 HEAD 单独检出不含本模块依赖的全部并行开发文件。

## 看效果

在原目录打开 [index.html](index.html)，脚本使用相对路径加载已有项目资产和字体。可按名字、方向名或关卡号筛选本册，再点条目、路线、形态和动作。离线页没有存档、支付、抽卡或解锁逻辑。图为 1280 × 800 无窗口 Edge 自审。

![火垄超级进化](handbook.png)

## 旧入口与实际覆盖

- game/scripts/garden_guard/app.gd 继承 s5_app.gd，game/tests/m67_app.gd 再继承 app.gd。当前没有覆盖 show_codex 或 build_codex_content。s5_app.gd 的 show_codex（4488）建“伙伴与来客图鉴”，build_codex_content（4500）从 guardian_ids_by_food、definition、stats 取值，先读旧 role。state_v2_codex（4762）在无战斗或平衡 V2 返回真。此时 4509 对 claude 直接调用 main_view.paper_seal_description(definition.skill.shield)，绕过新版说明。老 V1 不进这个技能分支。s5_main_view.gd 的旧说明包含纸阵减速与给伙伴护盾。
- s5_menus.gd 的 card_dex（869）有战斗资料跳转，battle_info（1544）通过 _battle_reference（1578）直接调 build_codex_content，并维护返回焦点。s6_manage_pages.gd 也复用 show_codex 返回小院。单改 show_codex 会漏掉战内路径。rework_ui_menu.gd 的 info_card 只处理特定教学，不能修正旧图鉴。旧来客页遍历原数据并补特例，未按新版波表、首领节点、路线和目标建索引。
- m67_map_view.gd 的 guard_combat_description 在 m8_enabled 时已对猫和雾团改写。M9 右键卡用 m9_guard_card_data.gd，选牌用 M8 覆盖后的路线。rework_route_catalog.gd 和 rework_ui_menu.gd 的 FRONT 仍含旧文案，M8 开启后分别经 Draft.install 和 data.base 分支替代。不能从旧 ID 推断新技能，也不能把图鉴文案问题推及实际伤害结算。上述为源码可达性分析，未在 DOT 的实窗复现。
- 卡牌收集、下一波来客、首次遭遇提示、果盘奖项图鉴各有自己的语义。小院星级、旧存档和旧玩法保留原入口。本轮没有接管这些功能。

## 数据边界

1. 守卫来自 s5_balance.gd 的 authored_config(CAMPAIGN_S7_1B) 私有副本、单拦截和战术修订 1，通过 Balance.definition 读出。主线蘑菇价格读 CAMPAIGN_MUSHROOM_COST，猫用 m9_campaign_rules.gd 的 CAT_COST。范围调用 m45_effective.gd 的默认 trial_60，成长调用 m45_v5_growth.gd 的 stats_at，逐阶段使用独立副本。菌毯在 E0 已有伤害变化。价格与数值按普通地、未带天赋、成长、折扣、局内道具或减速展示，不能当作场上某一只的即时面板。铃声依 m8_support.gd 的独立时钟。猫的数字为主目标预算，地火是否命中取决于停留。右键实时卡继续归原系统。
2. 8 位守卫各两线。用 rework_route_catalog.gd 对应角色，m8_draft_rules.gd 覆盖全部 16 条说明，m9_guard_card_data.gd 提供定位、基础技能。选定方向生效与单体花粮分开，E0 为已选方向、还没付粮的本体。推荐搭配是布阵建议。原形经 ArtLibrary.battle_frames 加载，猫优先预览 move，与 M10 选牌主体一致，仍可切回真实 idle。32 套进化按 route:stage 读 m8_form_view.gd 和 m8_forms/manifest.json 的 idle、attack。单张待机保持静止，非循环动作回到待机，没有改帧或触发业务。网页按资源逐格预览，可循环观察出手。没有重放完整战斗动作控制器、受击、死亡或粒子。
3. 14 个来客定义由主线调参后的 8 个基础定义、4 个支援定义、果壳和烤栗组成。使用 Balance.codex_enemy_skill / counter 纠正旧鼹鼠、投手和自疗说法。列出基础数值，关卡倍率、精英、后续波成长、具体投掷载荷另算。M9 直接排入 12 种，小花苞团子由分裂产生，霜扇蛾有定义但未直接排入。关卡列表不计召唤、分裂或撤掉某窝之后的实际出生。
4. 14 个节点复用 6 个首领身份。Rules.load_projection 复核 M9 波表，按 m67_special.gd 补战术版，再经 s7_2_mechanics.gd 的 boss_spec 读取。G100 在区域突破模式下取 spec.hp 610，关表配置为 560，依据 s5_combat_v2.gd 的 spawn 优先级。接入后应复核实际快照的 regional_boss_block_revision。G125 不沿用 G200 的低雾描述。形象按身份使用 s7_campaign_discovery.gd、s7_5b_regional_boss.gd 及 s7_5a_frost_ram.gd 第一阶段静态图，新增节点用同身份图，不代表每个关卡有独立美术。网页 frost.js 为项目矢量绘制的静态移植。
5. 关卡专招来自 tools/m67_effective.py 的 PATTERNS 和 m67_combat.gd 的 tick_bosses。专招预警期间累计净失血达到阈值或满足控制判定可打断。G250 寒域只推迟出手，G300 雷暴另有伤害。以下为 M9 投影。

|节点|身份|专招|出场波 / 清尾波|
|---|---|---|---|
|G025|厚壳石犰|震地·远程避开近圈|7 / 8|
|G050|厚壳石犰|回春·蓄力时集火|7 / 8|
|G075|荆篱召集者|鼓舞·优先清援军|8 / 9|
|G100|犁沟滚团|飞石·保护远端|8 / 9|
|G125|萤灯伏壳|护幕·清除近卫|9 / 10|
|G150|荆篱召集者|汲取·先清小怪|9 / 10|
|G156|犁沟滚团|落岩·分散站位|9 / 10|
|G178|冻原碾角|冰震·远程接应|9 / 10|
|G200|萤灯伏壳|外环·贴身避开|9 / 10|
|G225|犁沟滚团|十字·错行布阵|11 / 12|
|G250|冻原碾角|寒域·分开输出|11 / 12|
|G266|荆篱召集者|疾行·控住领队|11 / 12|
|G285|古根召集者|共生·清怪断疗|11 / 12|
|G300|古根召集者|雷暴·分散或集火|12 / 13|

6. 300 关主目标互斥统计为守仓 88、多路 49、前哨 29、反攻 24、护送 26、水闸 20、双筐 24、普通收获 5、订单 21、首领 14。以 m67_frozen 的 goal、M9 覆盖和 campaign_s7/s7_3 原生 mechanics.orders 交叉区分。寻宝点位 297、封禁守位 150、进化范围 298 是叠加索引。实际寻宝取决于启用条件，进化机会受波次、容量和阵容约束。对照 m67_special、m67_session、treasure_model、rework_campaign_model、s7_grain_pads、m45_outpost_banner 和 M9 规则。

## 接入建议，待 M10 完成

- 仅在新版主线已确认的上下文，由主线宿主统一打开独立全屏模态。战外无有效对局时根据入口所属版本路由，避免靠空 battle 猜测。将新版 show_codex 和 _battle_reference 两条调用汇入同一开册函数。后者记录 back 和 BattleReference 的焦点，退出时复用 _restore_battle_info。不要给 800 宽旧卡片网格直接塞入整册。旧模式仍走原路径。
- 在宿主已有遮罩里挂载下面的 Control，建议按 1280 × 720 设计尺寸留 18 像素边。宿主负责暂停、输入隔离、返回键去重、合上后释放节点和恢复原焦点。book.gd 不接收业务模型，不写设置。下例中的 dismiss 为宿主提供的无参 Callable。

~~~gdscript
var book = preload("res://tests/campaign_codex/book.gd").new()
book.reduced_motion = reduced_motion
book.close_requested.connect(dismiss, CONNECT_ONE_SHOT)
overlay.add_child(book)
book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
~~~

- 目前引用 tests 下的隔离模型、图集与签名波表。正式部署前由整合方确认运行路径、资源白名单、JSON 可读性、签名及许可检查，勿将整套 tests 加入导出。M10 冻结后重跑 build.py 比对数据，规则变化时复核 notes.json 的策略文字。无新增第三方依赖。已有资产权利状态沿用项目记录，未做发行授权判断。

## 文件清单与复验

game/tests/campaign_codex/ 下 catalog.gd 为只读数据适配，book.gd 为界面，vignette.gd 绘制底景，notes.json 放战术解读，index.json 是离线生成的关卡关系及专招索引，preview.tscn 与 preview.gd 是独立场景和可选自检。

design/garden-guard/campaign-codex/ 下 README.md 为本记录，build.py 检查模型源和图集并投影，preview.js 为自动生成的网页快照，index.html、view.js、frost.js 为离线展示，checks.inc、check_preview.py 为浏览器专项，handbook.png 为截图。网页快照不能反向写回模型。生成器只以 --write 显式更新本专项 index.json 和 preview.js。

在根目录执行以下静态与网页检查。浏览器脚本使用 Windows Edge、新临时用户目录和独立环境，成功后刷新本目录截图。

~~~powershell
python -X utf8 design/garden-guard/campaign-codex/build.py
python -X utf8 design/garden-guard/campaign-codex/check_preview.py
python -X utf8 design/garden-guard/validate_plan.py
~~~

本轮单人自审。静态投影核对 300 份原始关卡及 M9 源哈希、2652 波、52442 条直接出怪、14 个首领的波次和入口、32 套图集的待机和出手哈希及切片边界。计划检查 21 项通过。浏览器首轮沙箱启动失败，隔离环境外部启动后首次等待图片解码未得回执，改用图片加载事件和 naturalWidth 校验。最终 89 个页面状态、103 个请求图片路径、路线搜索和猫文案检查无报错，截图人工复看。此项检查不覆盖逐帧时序、所有屏幕密度或真人操作。

**待验**  尚未得到 DOT 测试资源空闲的明确确认。未启动 Godot，未跑 tools/check.ps1，未验证原生脚本解析、资源导入、中文布局、动画、滚动与焦点、暂停与恢复、性能、存档回归或正式入口。未进行独立 QA。确认空闲后先按 AGENTS 隔离新建 APPDATA、LOCALAPPDATA、TEMP、TMP，每次独立，串行运行并核实退出。引擎参数为 --headless --path game res://tests/campaign_codex/preview.tscn -- --test-user --codex-check。检查日志错误与退出码，再另开新隔离环境做有窗预览，去掉 --headless 与 --codex-check。工程检查另按项目要求运行 powershell -NoProfile -File tools/check.ps1，冲突和旧失败单列。
