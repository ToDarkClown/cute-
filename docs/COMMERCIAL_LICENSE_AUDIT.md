# Steam 商业发行版权与素材授权审查

> 2026-11-28 更新：本文件是 2026-11-24 的审查记录，保留原始结论与证据。之后的全项目第三方许可审计、许可归档和发行门禁见 `docs/third-party-license-audit.md`、`THIRD-PARTY-NOTICES.txt` 与 `licenses/manifest.json`。本文件描述的大肥鱼／Claude 角色 P0 针对当时资产；这些资产已在 2026-11-24 的守卫刷新中替换为篮球鸡／萝卜猫，旧 `duet.png` 也已删除。当前状态以新报告为准。

审查日期 **2026-11-24（Asia/Shanghai）**。项目为《守住萝卜田与桌边团子兔》，检查对象是 `main` 的 `fff9c14` 加审查时已有的未提交改动，包括萝卜卡包、小院、果壳投筐怪。下文路径相对于项目根目录。风险评级用于决定本体、DLC、付费皮肤、试玩版及宣传素材能否采用，属于发行证据核查。

## 1. 总体审查结论

**当前版本尚无充分授权依据用于闭源商业发行。** 已找到针对大肥鱼和 Claude 原型作品的公开非商用声明，当前运行资产保留了两套作品有辨识度的组合特征。大肥鱼的限制还涉及两款伪装的共同设计来源。另有品牌名称和标识、四张卡包图的水印处理、部分代码移植声明及安装包许可证缺口。Godot、Noto 字体和已核实的 MIT 移植允许闭源游戏在履行许可义务后发行。

### 文件与素材覆盖

| 审查对象 | 数量与方法 |
| --- | --- |
| 工作区递归盘点 | **98,033 个普通文件路径**，统计时点在新增本报告前。含 `game/` 2,242、`research/` 1,090、`design/` 215、`tools/` 174、`backup/` 13、`tmp/` 71,368、各级 Godot 导入缓存 22,920，其余根文件和隐藏配置 11。物理 `.git` 索引和 pack 作为版本库元数据另外检查。Git 索引 3,552 路径，另有 107 个未跟踪且未忽略的文件；均与工作区口径重叠。 |
| 活跃图像 | **848 张全部视检**，包括 545 PNG、303 SVG。解码或渲染，每个文件保留视图。按 `.tres` AtlasTexture 裁区、补以规则条图拆格检查约 **1,836 个画格**，包含蒙版、重复姿势及未绑定条图，不等同于发布帧数。打开角色贴图、肖像、相册、植物、路线、场景模型、UI、特效和不同分辨率皮肤。 |
| 活跃声音与字体 | **34 WAV + 1 OTF** 全部打开检查。读取 PCM 数据、时长、采样率、频谱及哈希，核对合成代码。字体读取内部版本、版权和授权字段。活跃工程内实际检查 **883 件图像、声音和字体**，另解析 51 个 .tres。 |
| 源码、场景与历史 | 活跃运行 `game/scripts/` 有 79 GDScript、6 Shader，另有 62 个测试脚本、3 个场景及 119 个非缓存 JSON。对活跃文本及开发来源记录作内容级检索，阅读命中的适配片段、引用和授权文件。覆盖 32 个本地 refs/reflog 可达提交（其中 31 个从 refs 可达），对象清单 4,609 条；只在归档中的旧阶段含于下项。 |
| 研究及非运行文件 | 选定的研究与参考区域共有 962 个图像后缀文件。按 SHA-256 与活跃图及彼此去重 349 个，解码并查看 **547 张**额外图像（研究 435、设计截图 46、临时源文件 66）。另 66 个 `._*` 是 AppleDouble 元数据，按系统附属文件记账。还查看了归档中独有的 **26 张**历史截图及 4 段机台视频的抽帧（3 MP4、1 MKV）。本项目内活跃图和额外源图合计 **1,421 张经视检图像**（活跃逐路径计，非运行去重计）。另查看了项目外相邻 `../art pic/` 中 75 张有追溯关联的图，不计入工作区总数。涵盖 Brown Bunny 未用角色、S3 至 S5 的源图和候选、两幅输入设定板、伪装一二版、卡包原图与街机参考。5 份 PDF 共 81 页抽取文本。 |
| ZIP、历史包和模板 | 盘点到 83 个物理 ZIP 路径。成功读取 82 个外层 ZIP 与 14 个内层 ZIP 的目录，共 19,970 个条目（包括重复副本），15 种不同清单；解析其中 16 份 PCK 目录记录（有重复）。代表性旧 Godot 包 S1、Full、S3、S4 分别有 174、234、305、509 条 PCK 记录，名称均未检出 Claude、DeepSeek、研究目录。历史 `Breakout.pck` 为开发参考。活跃 `builds/` 为空。 |
| 内容核查边界 | 22,920 个 Godot 导入文件和 `tmp/` 中大量回归重复副本、屏幕录制/预览缓存、浏览器配置文件、日志、故障样本完成路径盘点，未逐个解码、运行或人工比对。PCK 解析文件索引及通知，EXE/DLL 依文件、版本或伴随声明审查，未做反编译。ZIP 的目录统计不意味着逐件人工开启。临时副本 `tmp/checker-tests/tmpbw_hczah/tools/tests/s2_runtime_fixture.zip` 在扫描间已消失，其正式副本可读。外部私有购买、作者私信、完整生成任务记录、最终 Steam app/depot、全域商标登记未获得。 |

### 发行范围

- `game/project.godot` 入口为 `scenes/garden_guard/app.tscn`。Windows S5 配置在 `game/export_presets.cfg` 使用 `all_resources`，排除模式只有 `tests/*`，还显式包含 JSON、Noto OFL 和 Skill Tree Kit LICENSE。因此游戏未在 UI 中调用的旧 PNG、HD 前版本、换装蒙版、演示场景及冻结资源仍需按可能随包分发处理。隐藏商店入口不改变资源是否随包发出。
- `game/scripts/garden_guard/{s2_frozen,s3_frozen,s4_frozen}/` 和匹配的 `game/data/`、继承动画属于存档兼容范围。缩小发行清单时保留真实迁移所需闭包，并用已存档作回归。调试预览和 `game/scenes/card_pack/{card_pack_demo,demo}.tscn` 应核对实际依赖再从商业包排除。
- `research/`、`tmp/`、`backup/`、`tools/`、`design/` 位于导出项目根以外。现有历史打包脚本会另外复制制作名单、登记和部分截图，Steam depot 需指定干净安装目录并逐一核对，勿整仓、整份临时目录或旧 ZIP 上传。当前没有可供认证的 Steam 候选 depot 或 DLC；历史包的检查只用于核实既往内容。
- `tools/package_s5.py` 聚合引擎、Brown Bunny、OFL 及阶段登记，`tools/package_s5_multilane.py` 另可复制街机来源登记。现有 preset 文本白名单漏列 Slot、Pinhead 及街机/卡包的部分许可。以本次发现为依据另制最终安装目录清单，逐条检查实际 EXE、PCK 和外置文本。

### 风险统计口径

按第 2 节的独立发现编号计数。同一 PNG 可同时承载角色版权和品牌风险，或通过数据库反复出现。发现数不作文件数使用。P0 依据为适用作品存在明确非商用条件及当前内容与其表达的实质对应。确切参考板来源和司法上的侵权结论仍有证据边界。P1 表示高相似或标识风险，P2 表示证据待补，P3 表示已知条款下的履约事项，PASS 只对已核实的范围成立。

**P0 3 项 · P1 3 项 · P2 9 项 · P3 6 项 · PASS 3 项，共 24 项。**

## 2. 风险资源明细

### P0、P1

| 编号及等级 | 本地路径和数量 | 资源及游戏位置 | 来源、协议及证据 | 判断及处理 |
| --- | --- | --- | --- | --- |
| 01 P0 | `game/assets/garden_guard_s5/{battle,life,life_hd}/deepseek/` 6、14、14 张 PNG；`game/assets/garden_guard_s5/{portraits,album}/deepseek.png` 各 1 张；`game/assets/animations/garden_guard/s5/{battle,life}/deepseek.tres` 各 1 件，6+14 段、26+52 帧位；`game/assets/garden_guard_s5_typing/duet.png` 1 张共享 | 大肥鱼／潮汐引路员。主战场、桌宠、小院、相册、招募、图鉴、卡牌、打字机 | 上善无形的鲸鱼娘（下游称溟月）→ ZipZipPipe 的 DeepSeek 女仆版 → 用户提供 Q 版设定板 → 项目再绘。上善原帖明确从未授予商业化，ZipZipPipe 声明 CC BY-NC-SA 4.0；见第 3 节。 | 当前资产保留签名式组合，商业包暂停；取得上善和 ZipZipPipe 的书面许可，外加所用参考板的独立权利，或用独立定稿重新出图。内部 `deepseek` ID 可延续存档。 |
| 02 P0 | `game/assets/garden_guard_s5/{battle,life,life_hd}/claude/` 6、14、14 张 PNG；`game/assets/garden_guard_s5/{portraits,album}/claude.png` 各 1 张；`game/assets/garden_guard_s5_shop/skins/claude/` 20 张；`game/assets/garden_guard_s5_shop/masks/claude/{default,claude_garden}/` 各 20 张蒙版（各含战斗 6、生活 14）；`game/assets/animations/garden_guard/s5/{battle,life}/claude.tres` 2 件与 `game/assets/animations/garden_guard/s5_shop/claude_{battle,life}.tres` 2 件，每套 20 段、78 帧位；`game/assets/garden_guard_s5_typing/duet.png` 1 张共享 | Claude／纸叶结界师、商店整套换装。与 01 相同的主要展示入口 | ZipZipPipe《AI娘化》作品说明明确要求署名及不可商用。作者的 B 站合辑第 6 图和本地 Q 版参考板及运行立绘可逐项对应。Claude 使用该帖子的一般非商用声明，专门标出的 CC BY-NC-SA 只用于帖子所述 DeepSeek 改编。 | 原作者声明与比较支持列为发行阻断项。补授权或重做组合轮廓、橙花缎带及裙装；同步更新派生画面。 |
| 03 P0 | `game/assets/garden_guard_s5_shop_disguises/{deepseek_gamini,deepseek_gqt}/` 各 20 PNG；`game/assets/animations/garden_guard/s5_shop_disguises/` 对应 4 件 .tres，共 40 段、156 帧位；`game/data/s5_shop_disguises.json`、`research/garden-guard/shop_disguises/` | 大肥鱼两款伪装皮肤，商城、衣柜、战斗和桌宠 | 项目 README 和提示词明示保留蓝色双叶鱼尾，以大肥鱼待机画面为输入，商品名直接指向其角色，商城预览沿用本体。尾巴单独属于普通形状，叠加这条生产链与商品识别形成发行阻断。 | 按同一商业授权链清理本体与伪装。在已摆脱本体衍生表达后，按 05 独立处理紫猫和白龙的各自设计。 |
| 04 P1 | `game/data/{content,s5_rules,s5_balance_v2,s5_shop_catalog,s5_shop_disguises,s5_shop_expansion}.json` 及图鉴/伙伴/打字/卡牌的显示调用；01、02 涉及的参考板和运行图 | 玩家可见 DeepSeek、Claude、克劳德、大肥鱼，围裙鲸鱼标、橙色花饰；宣传和拟收费皮肤 | DeepSeek 官方名称和蓝鲸，Anthropic 官方 Claude 名称与放射品牌图形。原参考板有品牌指涉。运行 DeepSeek 局部有风格化鲸鱼图示，低分辨率处无法确认官方源文件；Claude 头饰可辨为有花瓣和花心的变体，未确认直接嵌入官方矢量。 | 名称既可在一定场景指称产品，也可因商城和角色标题让人误认合作。改玩家可见营销名及图示，内部存档 ID 可保留。书、海浪、通用花朵有独立使用空间。品牌许可与同人作者授权须分别判断。[Anthropic 商标规范](https://assets.claude.com/f7874b435aabdaee5f836e888b4439b9b56a934b.pdf) · [DeepSeek 官方条款](https://cdn.deepseek.com/policies/en-US/deepseek-terms-of-use.html) |
| 05 P1 | 03 两套 40 PNG 的附加造型；`game/assets/garden_guard_s5_shop_disguises/claude_coco/` 40 PNG（含 20 蒙版），对应 2 件 .tres、20 段、78 帧位 | Gamini、Gqt、可可三套衣柜外观 | 说明记载按用户图保留特征。作者 B 站合辑第 5、7、8 图分别出现高度近似的紫猫耳星饰、白紫龙娘、金发黑哥特持斧设计。未拿到每一份用户图原件及各变体商用许可。 | 逐项补作者与授权。Gqt、Gamini 的拼写变体仍指向 GPT、Gemini 的梗；保留星象、猫耳或龙角主题，换整套轮廓、道具和徽记。可可的双马尾、黑裙、斧和饰件组合值得重设。 |
| 06 P1 | `game/assets/garden_guard_s5_shop_disguises/claude_doubao/` 40 PNG（含 20 蒙版），对应 2 件 .tres、20 段、78 帧位；`game/data/s5_shop_disguises.json` | 豆宝伪装，商城、桌宠、战斗 | 本地记录为深棕短发、黑便装、小橙花，商品名明确指向克劳德并以“豆宝”呼应豆包。ZipZipPipe 的公开 Seed 造型与深棕短发短装并未形成可靠一一对应。参考板来源待确认。 | 现阶段高风险在 Claude 同人共同生产链、联名式命名及橙花搭配。改公开商品名、花饰及服装识别点，索要图 3 右下原链接。短发黑衣本身可保留。 |

### P2、P3、PASS

| 编号及等级 | 本地路径和数量 | 资源及游戏位置 | 来源、协议及证据 | 判断及处理 |
| --- | --- | --- | --- | --- |
| 07 P2 | `game/assets/garden_guard_s5/card_pack/` 4 张 PNG，`tools/policy_garden_guard_s5_card_pack.json`，`game/scripts/card_pack/LICENSES.md` | 三款卡包与卡背，玩法界面 | WorkBuddy 内置 ImageGen 记载明确，生成模型、账号方案和实际采用条款未锁定。登记明示裁去右下水印带，已在 `tmp/card_art/` 找到四张对应未裁原图，右下均有可读的“AI生成 / WORKBUDDY”字样。四成品可见金属/织物、胡萝卜纹章与装饰框，未识别到成品上的第三方品牌。 | 固化四张未裁原图、生成任务及条款，确认标识性质和可用交付方式；优先采用合规出图流程或现成程序贴图。不得将裁去标识作为风险整改。 |
| 08 P2 | `game/scripts/card_pack/shaders/{perspective,holographic_foil,rays}.gdshader`；`game/scripts/card_pack/LICENSES.md` | 翻卡透视、foil/光束，萝卜卡包 | 本地记载 codevogel MIT 思路、AquaBaby Godot Shaders 参考。AquaBaby 明列两份上游，其中 Hei 的透视代码标为 MIT。Shapita 的许可已核实，见 23。 | 核对实际保留的代码片段和许可。若涉及 Hei 的代码表达，附原 MIT。对下游页面标称 CC0 的组件，核实上游是否有独立授权、署名义务及示意图范围。 |
| 09 P2 | `game/assets/garden_guard_s3/` 25 张；`game/assets/garden_guard_s4/` 78 张；`game/assets/garden_guard_s5/` 中未列作 01–02、07 的生成图；`game/assets/garden_guard_s5_shop/`、场景商城/模型、`research/garden-guard/` 对应登记 | 铃铛/蘑菇、怪物、照片、特效、叠加皮肤、建筑和道具，按生成批次确认 | 有 ImageGen 生成、源图、处理和登记证据，部分二次制作引用 Haiyoooo 资源或项目自有原画。项目自署 CC0 或“原创生成”只覆盖可授权部分。 | 把各批的模型/产品、日期地区、合同版本、输入原件与哈希绑定；计算机生成图可用性与排他性分别判断。已核实父素材时保留署名。 |
| 10 P2 | `game/assets/garden_guard_s5/shell_thrower/` 12 张 PNG；`game/assets/animations/garden_guard/s5/shell_thrower{,_harvest}.tres` 2 件，各 6 段 10 帧位；`research/garden-guard/shell_thrower/` 2 张母版及提示词 | 果壳投筐怪、栗壳丰收装，战斗和收藏 | 本地 prompt 指向新设计的田鼠和果壳筐，皮肤直接依自身母版。源图与运行帧可对应；只记内置 ImageGen。 | 可保留奶油色田鼠、领巾和果壳筐路线，补账号、条款、原始任务及输入来源。 |
| 11 P2 | `game/project.godot`、`game/export_presets.cfg`、Steam 商店成品待提交 | 中文游戏名、英文 Garden Guard、商店/宣传及品牌联想 | 当前名称使用萝卜守护的描述性词。开发文档明确参考《保卫萝卜4》路线思路。初步公开检索已有同名游戏和同类近名项目，涉及同一发行行业，需区分实际市场与注册权利。[Garden Guard](https://cloverthemanatee.itch.io/garden-guard) · [Garden Guard ’05](https://monna0.itch.io/garden-guard-05) · [Garden Guard: Pumpkin Defense](https://www.classification.gov.au/titles/garden-guard-pumpkin-defense) | 在预定地区按第 9、41 类做近似商标、实际市场与图形标志排查。有授权主体和最终商店文案后定稿。避用系列风格 Logo、官方联名表述和他作截图。 |
| 12 P2 | `tmp/fruit_reference_{table,second,kwangyi}.mp4` 与 `tmp/fruit_reference_kaga.mkv`（4 段），同前缀及 `fruit_user_reference.wav` 共 5 份参考音轨、`tmp/arcade_references/`、`tmp/card_art/`、`research/` 中非发布参考、`backup/` 内历史包 | 开发参考、历史可执行包、截图、样例内容 | 目录用途为研究、缓存或归档，许可取决于源文件。Godot 项目根外，直接发布整仓/归档仍会将其带出。 | 排除出 Steam 交付清单，用清洁 staging；需要外发参考视频、截图或样例包时，逐件确认原作者许可。 |
| 13 P2 | `game/scripts/`、`game/scenes/`、`game/data/`、设计文档、当前未提交的卡包/小院代码及发行方收据 | 游戏程序、玩法数据、文字和交付权属 | HEAD 及本地工作区见 Git 追溯。无给所有原创代码/美术授予开放许可的根目录 LICENSE。闭源自有代码无需重新开源，需发行方持有相应权利。 | 留存作者/雇员/承包人协议、AI 辅助和代码来源记录，确认没有离线复制片段。其余公开玩法研究条目见第 4 节。 |
| 14 P2 | `game/export_presets.cfg`、`game/tests/engine_licenses.gd`、`tmp/export_templates/templates/` 和最终发行二进制 | 引擎模板、内置库、EXE 与包清单 | 引擎版本写为 4.7.2 Standard，配置指向本地自定义模板绝对路径；历史许可有导出记录。 | 把最终模板下载来源、SHA、构建标志、版权清单和 depot 文件一并记录。没有最终候选时只可证明源码配置与历史证据。 |
| 15 P3 | `game/assets/brown_bunny/` 54 PNG，`game/assets/garden_guard_s5_shop/{skins,masks}/` 中随犰狳、史莱姆、大嘴派生的变体；`research/brown-bunny/SOURCE.md` | 营地兔、怪物、守卫、种植、UI 图标 | Haiyoooo itch.io 原帖允许广泛复用、要求署名链接。自定义许可，无 SPDX；54 原件与原包字节核对见附录。 | 保留原 PNG 和链接作者的署名。对基于原图的新角色姿态、商城皮肤/DLC、宣传图，公开许可的修改与衍生售卖措辞不够具体，建议额外取得书面明确许可。 |
| 16 P3 | `game/assets/fonts/noto_sans_cjk_sc_regular.otf` 1 字体、`game/assets/fonts/OFL.txt` | 全局中文字体 | Noto Sans CJK SC Regular 2.004，内部名表 Adobe 版权及 SIL OFL 1.1，研究副本同哈希。 | 安装目录随附版权声明和 OFL 1.1 全文。可嵌入闭源游戏，字体本体不得单独售卖，修改时遵守 OFL 与保留字体名称规则。 |
| 17 P3 | `game/scripts/garden_guard/{s5_talent_tree,s5_slot_view,s5_arcade_deluxe,s5_arcade_view}.gd` 及同行的 3 份 LICENSE，`research/garden-guard/s5/arcade_sources/` | 天赋树、金币机台、弹珠、打砖和泡泡表现 | BennyTheHeal、CadanoX、GandalfDG、mads-fs、Civax 的 MIT。代码有适配标记，具体文件及安装路径见第 4 节。 | 总许可文件或分文件保留适用 MIT 全文及原版权行，追加基于本地修改的注记。 |
| 18 P3 | `game/tests/engine_licenses.gd`、历史安装包 `licenses/Godot-and-third-party.txt` | Godot 与内置依赖 | Godot MIT，内置组件另有多种许可。历史脚本调用引擎许可 API。 | 与 14 的模板核实并行，随每一平台的实际包发完整清单。游戏可继续闭源。 |
| 19 P3 | `game/assets/` 中最终保留的预生成项目、同角色卡片、Steam 素材 | Steam AI 内容问卷 | Valve 现行 Content Survey 包含 Pre-Generated 和 Live-Generated。[Steamworks Content Survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) | 申报实际随包的预生成图像，审核最终商店、DLC 等素材与申报是否一致。 |
| 20 PASS | `game/assets/audio/` 34 WAV（根 12、S3 4、S4 6、S5 12）；`tools/prepare_audio*.py` 等生成器和 `research/garden-guard/audio_manifest*.json` | 背景音乐、提示、战斗和桌宠音效 | 逐文件读取 PCM，来源记录为项目正弦、包络和五声音阶合成，生成脚本无外部采样输入；当前无独立语音运行资源。 | 保留音频生成与登记。已证实的 34 件合成文件可继续使用。按外部机台声效参考编写的运行提示音另见 24。 |
| 21 PASS | `game/assets/garden_guard/` 31 SVG；`game/assets/garden_guard_s5_scene_models/` 43 与 `game/assets/garden_guard_s5_scene_shop/` 38 张图；S3 至 S5 自制 SVG 见登记；`game/scripts/garden_guard/s5_ground_art.gd` | 原生设施、地形、植物图标、手推车、种子包装、边岸与水面 | SVG 与生成脚本、项目登记对应；视觉为通用农业构件。Blobsmith 有岸线/动效组织参考，运行中所审查相关实现为程序绘制，无对应第三方图块器插件或图集。 | 原生绘制/工程权属成立时可保留。以角色为蓝本的蒙版、照片和可能的品牌符号适用前列对应记录。 |
| 22 PASS | `game/data/campaign100/`、`game/scripts/garden_guard/{s5_route_surface,s5_arcade_deluxe,s5_typing_view}.gd` 的一般玩法概念 | 路线、同色匹配、格子碰撞、翻牌、键盘拍击操作 | 本地方案记录参考玩法，所查看运行图和源资源使用自己的关卡数据、输入、画面。通用游戏机制、同色匹配、按键和稀有度概念通常与受保护表达分开。 | 可继续保留这些机制；视觉派生与实际移植分别适用 01–08、17。 |
| 23 P3 | `game/scripts/card_pack/shaders/{holographic_foil,rays}.gdshader`，`game/scripts/card_pack/LICENSES.md` | 全息卡面与稀有度光束 | Shapita 官方免费下载 `CardShopSimLite_v1.0.zip`（上传 ID 20504796）内的整包 MIT 和专列两份 Shader 的 MIT，Copyright (c) 2026 Shapita。对照确认本地有适配后的扫光、角度闪烁及放射公式。[官方发布页](https://shapita.itch.io/card-shop-simulator-kit) | 随发行保留指定 Shader MIT 的版权行和全文。这项确认只覆盖 Lite 与列出的 Shader，不覆盖其他付费包文件。 |
| 24 P2 | `game/scripts/garden_guard/{s5_slot_view,s5_slot_sounds}.gd`；12 的参考媒体 | 水果转盘机台灯位、中奖提醒、音色和编排 | 本地声部由固定频率、时长、包络在运行时合成，无读取外部 WAV 的调用。源码列两段 B 站样片作为参考，抽帧可见真实机台的环灯、数码窗和录屏标识。是否重建了特定的获奖旋律/节奏或商业外观，原机产品与创作者尚未确认。 | 保留通用转盘、投币与警示音。确认是否照谱/逐事件听写，若有，做独立旋律、音序和机壳图形；继续隔离原始录音和视频。 |

## 3. 角色形象专项审查

### 大肥鱼、鲸鱼娘与溟月的上下游

1. **上善无形**在 2026-09-30 的原帖表示从未授权商业化，欢迎非商业二创。该帖直接证明创作者对鲸鱼娘原型的商业授权立场。“溟月”为原型名的追溯得自 DSH 项目及附独立作者链的 Live2D NOTICE，原命名发布页未定位。[上善无形原帖](https://www.bilibili.com/opus/1253873972180680713) · [DSH 作者声明](https://github.com/PC2005-cloud/dsh-pet#许可) · [Live2D 署名链](https://github.com/A8Chann/dsh-pet-live2d/blob/main/NOTICE.md)
2. **ZipZipPipe**的 2026-09-20 原帖对大肥鱼写明 CC BY-NC-SA 4.0 且不可商业化；周边语境中的全形象声明，与其 Pixiv 作品页所写的非商用及 DeepSeek 二创适用 CC BY-NC-SA 相互印证。允许私人定制、转载或非商业二创的表述没有授予商业发行权。作者 B 站合辑与三视图中，领结、发箍、围裙与尾部的轮廓可并排比对。[大肥鱼授权原帖](https://www.bilibili.com/opus/1247156596114456581) · [作者作品](https://www.pixiv.net/artworks/148186519) · [作者公开作品数据](https://www.pixiv.net/ajax/illust/148186519) · [女仆三视图](https://www.bilibili.com/opus/1238267551429951496) · [AI 形象合辑](https://www.bilibili.com/opus/1233069202138464289)
3. **PC2005-cloud/dsh-pet**的根与插件 LICENSE 是 MIT。README 明确把代码与视觉/动画/提示词/源视频分开，形象许可依从角色原型，列 CC BY-NC-SA 4.0，并要求其下游衍生公开渠道附作者仓库地址。**QCYTSN/dsh-dafeiyu** 的 `ASSET_LICENSE.md` 把 `assets/pet/` 运行帧标作衍生自 dsh-pet 的 MIT，并把 `legacy/dafeiyu/` 归存为受限；**qianyiai/kurocat** 同时在根及 `src/assets/dafeiyu/LICENSE-MIT.txt` 声称 MIT，特别称使用运行帧且排除了 legacy。后三者对运行帧许可的描述存在范围冲突。即便作者有权给新增代码、帧处理或原创部分 MIT，未见针对底层鲸鱼娘与女仆版的商业再授权。GitHub 仓库装帧与声明均不能代替该商业授权链。[DSH MIT](https://github.com/PC2005-cloud/dsh-pet/blob/main/LICENSE) · [DSH 素材条款](https://github.com/PC2005-cloud/dsh-pet#许可) · [QCYTSN 视觉授权](https://github.com/QCYTSN/dsh-dafeiyu/blob/main/ASSET_LICENSE.md) · [KuroCat 根许可](https://github.com/qianyiai/kurocat/blob/main/LICENSE) · [KuroCat 素材许可](https://github.com/qianyiai/kurocat/blob/main/src/assets/dafeiyu/LICENSE-MIT.txt)
4. **本项目直接证据**在 `research/garden-guard/s5/{art_direction.md,references/,concepts/,jobs/,processing.json}`。两个 `*_user.png` 是多视角、表情及叙事场景设定板，DeepSeek 板头写“小鲸鱼”，Claude 板头写“Claude娘”。这两块板的具体制作者、首发链接与授权未记录。实际看过上游女仆立绘/三视图、DSH GIF 样例、KuroCat 无尾立绘、项目的战斗和小院帧条。当前帧重新绘制成奶油高光与棕线的两头身，姿态、像素和体态有调整；主要角色表达保留明显。以 Git blob SHA-1 对照本地 `game/assets/`、`game/scripts/`、`research/` 的 1,873 个候选与三个上游资源树，未发现字节相同的文件。哈希只能识别原样复制，这与视觉改绘证据相容。上游树快照为 KuroCat `3964af15`、dsh-pet `fb38ce62`、dsh-dafeiyu `08432384`。

### 两位守卫与伪装款

- **大肥鱼／潮汐引路员**。深蓝至青蓝的波浪长发、头顶弯翘、白褶帽、侧面蓝蝴蝶结、蓝白女仆裙、白围裙正中小鲸标及背后上扬的双叶鲸尾组成相似识别点。蓝色、水系、鲸鱼、女仆服、圆润画风各自是常见元素。保留“潮汐把敌人推回去”和吃喝睡等梗，可做成短辫海藻色的园圃水闸学徒，使用斗篷/连体雨衣、水滴扣与独立工具；保留鲸类主题时可用圆滚鲸伙伴，重建尾部与衣服剪影，避免女仆套装和鲸徽组合。判定见 01、04。
- **Claude／纸叶结界师**。其橙色长卷发与头顶翘发、右侧橙色花饰和深色缎带、黑白橙层叠裙及小书本与作者公开原型具整体对应；角色参考板还强化这套拟人身份。公开作品说明对整组设非商用，Claude 的许可不等同于其中 DeepSeek 的 CC 专条。橙色、爱看书、结界、发夹单独是通用元素。可以保留爱校对、读书、折页护盾，改成短发或高束卷发、纸折角发扣、围巾或工装马甲，用品换独立原创的菜谱卷夹；从配色分区和剪影入手，再更新相册、商城、卡图及打字。判定见 02、04。[作者合辑第 6 图](https://www.bilibili.com/opus/1233069202138464289) · [作品说明](https://www.pixiv.net/ajax/illust/148186519)
- **Gamini**。紫蓝波浪发、猫耳、双色眼、星形大饰、深紫裙及借自大肥鱼的蓝鲸尾有明确提示词。相近原型见合辑第 5 图，当前造型为二次组合。猫耳和星座可保留，采用短发轮廓、小星盘、同色双眼与原创裤装；优先解除大肥鱼尾巴和商品名的连续性。判定见 03、05。
- **Gqt**。白紫长发、分节龙角、垂饰、层叠白紫裙对应合辑第 7 图的白龙变体；运行版删去翅与原龙尾、叠加项目中的同人鲸尾。可保留龙属性与“反应快”的梗，改成小龙造型、叶芽直角、暖色短斗篷和花盆背包，让轮廓易区分。核对衣物和道具是否含品牌结形，所查看运行图未确认 OpenAI 官方 Blossom 贴图。[OpenAI 品牌指南](https://openai.com/brand/)
- **可可**。金色双马尾、蝠翼黑蝴蝶结、黑裙酒红衬里、金线及黑金斧与合辑第 8 图视觉对应较强，另加 Claude 小橙花。哥特色、双马尾、喜爱砍价的梗可留；可改双丸子头、短外套、金色锅铲或藤剪，换件饰物并去掉联名式描述。
- **豆宝**。本地版为分边深棕短发、黑上衣和裤装、小橙花。与同作者公开 Seed 的蓝紫双马尾和运动风相差较大，未确认图 3 右下具体原型。短发、黑衣和豆类文字游戏普遍；如无法补参考图出处，移除与 Claude 的组合与品牌谐音，以围裙或运动外套配独立配饰来保留朴素造型。[ZipZipPipe 的 Seed 发布](https://www.bilibili.com/opus/1236803362705375305)

### 其他可玩、敌方与陪伴角色

| 角色 | 视觉与来源 | 发行判断 |
| --- | --- | --- |
| 团子兔／营地兔 | Brown Bunny 原包的浅奶油扁团、棕线、短耳和原 idle/sleep 排列；`game/assets/brown_bunny/Bunny Animation/`。典型兔耳/团子可通用，这批线稿和帧为 Haiyoooo。 | 署名保留原图；如另售皮肤或吉祥物周边，确认改编和营销权。 |
| 大嘴守卫 | Haiyoooo BigMouth 的低趴体态、折叠大嘴为可见表达。S5 生活帧和商城围带延续同一轮廓。 | 作为获准复用和自制衍生追溯，确认衍生商业范围及署名。 |
| 叶帽医师 | Haiyoooo Healer 的白团、红叶及分叉树枝与本地帧直接对应，延展 S5 多种生活姿态和服装。 | 同上。叶、树枝、治疗职业可供独立设计。 |
| 长颈哨兵 | Haiyoooo LongNeck 的红色长颈、分叉叶状头和奶油细节在 PNG、相册及生活图延续。 | 同上；不必因头饰属通用元素而舍弃已许可原图。 |
| 雾团守护 | Haiyoooo Fog 的朵状云体和闭眼表情，旧帧与新动作同系。 | 同上，云朵主题和独立云形可继续用。 |
| 蘑菇投手 | S3 新角色，红白圆帽、奶油色团子和小绿袋，与 S5 动作及相册一致。未见与知名蘑菇角色的独特服饰/道具组合对应。 | 保留蘑菇与孢子玩法，补 S3 生成输入和服务证据。 |
| 铃铛团子 | S3 新角色，奶油团、铃铛、小绿袋，S5 持铃与点头帧。铃铛、团子造型属常见组合，未确定外部角色文本或标志。 | 保留，补 S3 生成来源。 |
| 慢悠悠史莱姆 | Haiyoooo slime 的奶油椭圆脸和特定变形帧。史莱姆和简单脸普遍，本项目复制的是该包具体图。 | 署名，改色与服饰留证。 |
| 硬壳史莱姆 | 史莱姆与旧资源重用，壳/护甲功能通过表现区分，具体基础外形归 Brown Bunny。 | 同源署名；独立护甲机制可保留。 |
| 犰狳侦察员 | Haiyoooo Armadillo 的橙棕甲壳和磨圆头部。项目有包带配件、蒙版与皮肤。 | 原包署名及衍生授权确认。 |
| 卷球来客 | 同源犰狳的收卷帧、蜷身球状与唤起动作。卷球行为常见，执行帧归 Haiyoooo。 | 原包署名及衍生授权确认。 |
| 花苞史莱姆 | S4 粉色层叠花苞、叶片和桃色团子。 | 补 S4 生成记录，保留花苞、分裂机制。 |
| 小花苞团子 | 花苞史莱姆分裂后小型变体，使用同系列 S4 表达。 | 随母体确权，勿把同源缩放视作新的权限。 |
| 药篓蜗牛 | S4 螺旋壳、药草筐、桃色身体。动作从原画拆格。 | 通用蜗牛与草药主题，可保留，补生成记录。 |
| 掘地小鼹鼠 | S4 棕色体、叶帽、粉鼻及钻土动画。未辨识出既有角色的专有标志。 | 保留独立造型，补生成记录。 |
| 果壳投筐怪／栗壳丰收装 | 工程当前新增的田鼠背半核桃/栗壳、绿领巾或莓红领巾；内部母版和皮肤关系可核对。 | 无外部造型归属线索，补齐生成平台与输入记录后可发行。 |
| 精英敌人、访客与打字双人 | 精英叠加属性/徽标沿用基础角色；访客、照片与打字双人复用伙伴（`duet.png` 为两位高风险角色同幅）。 | 风险继承底层形象。小说明、造访行为或双人打字不需要随美术一并下线。 |

本次文本和图像检索在运行范围内识别到上述 AI 指涉。未找到独立 Grok、Copilot 运行角色或经核实的官方 Logo 文件。第三方页面里的 “Copilot” 等导航字样、生成作业中的 “OpenAI” 属开发证据。不能据此宣布全地区商标无冲突。对《保卫萝卜4》《植物大战僵尸》、Bongo Cat、Suika Game、VPet 的参考按玩法与实际表达分别看待。已查看的运行图像与这些产品的素材包未建立拷贝关系，桌边按键、双入口、波次和照顾属于一般机制。[保卫萝卜4 发行页](https://apps.apple.com/cn/app/id1123876959) · [EA 官方 FAQ](https://www.ea.com/games/plants-vs-zombies/plants-vs-zombies-replanted/faq) · [Bongo Cat 官方 Steam 页](https://store.steampowered.com/app/3419430/Bongo_Cat/) · [Suika Game 官方 Steam 页](https://store.steampowered.com/app/4572790/Suika_Game/) · [VPet 开发仓库](https://github.com/LorisYounger/VPet)

## 4. 第三方开源与自定义许可清单

### 实际随包许可证和署名

| 组件及证据 | 商业、修改、随闭源再分发 | 最终 Steam 安装目录 | 游戏内说明 |
| --- | --- | --- | --- |
| Godot 引擎 MIT及内置第三方，`game/tests/engine_licenses.gd` | Godot 可商用、修改和闭源分发。不同第三方保留其版权、许可、NOTICE 或其它条件，依实际模板配置。 | `licenses/Godot-and-third-party.txt`，以实际模板及版本核对 `Engine.get_license_text()`、`get_license_info()`、`get_copyright_info()` 和上游 `COPYRIGHT.txt`。 | 版权页可提供引擎和第三方清单入口。Godot MIT 不强制具体显示位置。[Godot 官方合规指南](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html) |
| Noto Sans CJK SC，SIL OFL 1.1 | 可商用、修改、嵌入或随闭源应用分发。字体本身留 OFL，不能当独立商品出售，修改需核对保留名称。 | `licenses/Noto-CJK-OFL.txt` 保留版权及全文；随安装包有可直接阅读文本。 | 可列字体来源，无所在位置的额外义务。[上游 OFL](https://github.com/notofonts/noto-cjk/blob/main/Sans/LICENSE) |
| Brown Bunny，Haiyoooo 自定义 | 原 PNG 的付费游戏内复用有公开依据，条件为署名。授权页未细分原图包转售、改绘、周边及含素材的商品。 | `licenses/Brown-Bunny-source.md` 保留作者、原页、许可原文与使用范围。 | 在用户可见制作名单显示 `Brown Bunny art assets by Haiyoooo` 并链接作者页。[作者发布页](https://haiyoooo.itch.io/art-brown-bunny-sprites) |
| Skill Tree Kit，BennyTheHeal MIT | 天赋树适配，商业、修改、闭源随包允许。 | 现有 `SKILL-TREE-KIT-LICENSE.txt` 中原版权及 MIT 全文。 | 可合并到统一许可入口。[固定提交](https://github.com/BennyTheHeal/godot-skill-tree-kit/tree/ad47763d73f6c4f0e71caa2c6bd40c5e33a8c3a2) |
| Godot Slot Machine，Fabian Bolte MIT | 转轴动画适配，商业、修改、闭源随包允许。 | `GODOT-SLOT-MACHINE-LICENSE.txt`。 | 同上。[固定提交](https://github.com/CadanoX/Godot-Slot-Machine/tree/ce6596fba75221039df0d3fd752cc23607c2371f) |
| Pinhead，MarcPhi MIT | 发射器旋转弹簧算法有明确适配标注，商业、修改、闭源随包允许。 | `PINHEAD-LICENSE.txt`。 | 同上。[固定提交](https://github.com/GandalfDG/pinhead/tree/1640378bd03504e809887990ed94fc3bd4a99fde) |
| LeanEntropy/Civax、mads-fs/Mads、Don Bisdorf | Bubble Shooter 和 Breakout 存在代码/动效改写，完成 MIT 通知义务可商业闭源。Professor Pinball 的当前证据为设计研究。本地已保留三份 MIT，可一同带分项声明。MIT 的代码许可不能授予 Atari Breakout 品牌或其它第三方美术权利。 | `research/garden-guard/s5/arcade_sources/{bubbles,breakout,pinball}-MIT.txt` 按实际适配带入 `licenses/arcade_sources/`。 | 可合并至统一许可入口。[泡泡](https://github.com/LeanEntropy/godot_bubbleshooter) · [打砖](https://github.com/mads-fs/godot-breakout) · [弹珠](https://github.com/dbisdorf/professor-pinball) |
| 卡牌着色器 | Shapita 官方 Lite 的 MIT 已核实，当前属于改写适配。Codevogel 为 MIT。AquaBaby 页面在文内另指向 Hei 的 MIT 透视和 thebasdagger 的 foil；只借思路不引入代码许可义务。若保留相关受保护代码，带各适用作者许可。帖子示意图与作者许可单独核实。 | 带 `Shapita-Foil-MIT.txt`，一并保留 Lite 全文作为来源记录。实际采用 Codevogel/Hei 代码时附其相应 MIT 全文。当前工程只有内部 Markdown 摘要。 | 可合并到统一许可入口。[Codevogel 原仓库](https://github.com/codevogel/faux-3d-perspective-shader-godot) · [AquaBaby 全息页](https://godotshaders.com/shader/2d-holographic-card-shader/) · [Hei 透视页](https://godotshaders.com/shader/2d-perspective/) · [thebasdagger foil 页](https://godotshaders.com/shader/simple-dynamic-holographic-card-effect-foil/) · [Shapita 作者页面](https://shapita.itch.io/card-shop-simulator-kit) |
| 大肥鱼和 Claude 的公开非商用参考 | 当前商用无充分依据。买断字体或引擎许可、为角色署名、免费附送皮肤均无法补足。 | 依实际签署的另行许可载明适用版权、贡献及条款；未获许时商业候选包排除其受保护表达。 | 合同指定则显示。后续商业新定稿按实际权属注明。 |

本地 `tmp/arcade_references/` 有参考工程和上游许可证，`tmp/fruit_reference_tools/` 含 yt-dlp 工具，仅属开发工具目录。Python、Pillow、Git 等本地工具一般不计入游戏分发物。活跃运行源码未见常规 `addons/` 插件目录、GDExtension、Unity/Unreal 或 Steam SDK 二进制。卡牌的 React 项目、Ben 模型、Blobsmith 参考若只是查看、研究并独立编写，不需要仿照代码移植处理。开源许可的实际边界仍以最终包中是否有其派生表达和发行内容为准。

### 追溯到的包外卡牌素材

- `../art pic/Ben's Booster Pack 3D model/` 的包内 `Read Me.txt` 允许个人或商业项目内使用，禁止重传、转售模型或声称是自己原创。实际查看的 `Default Texture.png` 只有 Front、Back、FTop 等 UV 区块，和当前卡包的植物纹章贴图不同。暂存开发记录和工程 `LICENSES.md` 都说只作参考。项目内没有同字节文件或对应 3D 运行模型。保留文件及许可作参考，Steam 无需带原文件。作者发布链接仍未定位。
- `../art pic/Card_Game_Frames_and_Icons_v1.0/` 有 72 个单项 PNG、1 张图集及 1 张示例图。原版星形卡背、宝石、尺寸和卡框与运行萝卜卡背和框线可区分，哈希也未匹配。reodesuxz 自定义许可允许商业项目及修改，署名可选，原文件或改版不可独立／作为素材包转售、转授权或分发，禁止 AI 训练或微调。现有工程未见实际导入证据，因此列为包外参考，不需随游戏添加许可。后续若明确纳入游戏，按许可只作游戏的嵌入使用。[原作者发行页](https://reodesuxz.itch.io/free-card-game-frames-icons)
- `../art pic/CardShopSimLite_v1.0.zip` 和官方样包 SHA-256 一致。对 `../art pic/` 三包解压后的候选代码、图像、模型与活跃工程做精确文件哈希对照，未见原样文件。移植的 Shapita 代码表达仍按 23 补 MIT。

### 协议判断与闭源条件

| 协议 | 商业、修改、再分发 | 闭源与主要义务、授权范围 |
| --- | --- | --- |
| MIT | 三者允许 | 允许闭源；保留原版权、许可及免责声明，通常无源码、NOTICE 单列或署名 UI 要求。无明确全面专利或商标授权。 |
| Apache-2.0 | 三者允许 | 允许闭源；带全文、保留适用声明、标记修改；上游有 NOTICE 时按 §4 传递，含专利授权及终止条件，商标仅限有限的识别性用途。 |
| BSD-2/3-Clause | 三者允许 | 允许闭源，源码/二进制均按条款保留版权、条件和免责声明，3-Clause 另有限制使用名称作背书。 |
| GPL | 三者允许，分发受互惠条款 | 分发所覆盖的整合作品通常需相同许可与对应源码；独立聚合需核实边界、版本和链接方式。 |
| LGPL | 三者允许，分发受条件 | 可闭源链接但需保留许可并满足库对应源码、修改及替换/重新链接等适用条件，确认具体版本。 |
| AGPL | 三者允许，分发及网络条款适用 | GPL 类义务，修改过的网络交互版本另有对应源码提供义务；无此项运行依赖证据。 |
| MPL-2.0 | 三者允许 | 文件级互惠。分发包含所覆盖文件的产品时需要该部分源码和许可通知，独立文件可闭源。 |
| CC0 | 三者通常允许 | 尽最大范围放弃版权并有后备授权，无强制署名。专利、商标、外部权利不自动解除。 |
| CC BY 4.0 | 三者允许 | 保留署名、来源、协议链接和修改记录，不给受许可部分附加限制或有效技术措施；一般不迫使独立程序开源。 |
| CC BY-SA 4.0 | 三者允许 | 分享改编须相同或兼容许可。结合包、衍生作品及 DRM 界限需具体核对，独立代码不会因并列资源自动开源。 |
| CC BY-NC／CC BY-NC-SA 4.0 | 允许受条件的非商业复制、分享及改编 | 商业本体/DLC 不依赖这套授权；带 BY、修改标记，NC-SA 分享改编另要 SA。 |
| CC BY-ND 4.0 | 可按条件商用和分发未改编版本；可私下制作但不能分享改编 | 署名和许可指向，注意合成、剪裁、重绘是否构成衍生。技术格式更换与改编需按条款判定。 |
| OFL-1.1 | 商用、修改和随软件再分发允许 | 字体带版权及全文，字体本身不分拆出售，改字体要符合命名要求；游戏保持闭源。 |
| 自定义许可或未声明许可 | 依明确授予权利；缺证按待确认 | 免费/公开下载没有自动授予修改、商用和再分发，MIT 不覆盖其他作者的素材。 |

表中 Apache/BSD 等应逐个保留实际模板内的声明。未在项目本身的游戏脚本及素材的直接导入中识别出 GPL、LGPL、AGPL、MPL 组件。历史 Godot 引擎第三方清单确有 Apache-2.0、BSD-2/3-Clause、MPL、Zlib、Unicode、OFL、FTL 和公有领域等标注。MPL-2.0 在该历史清单具体对应 Mozilla Contributors 的 `thirdparty/certs/ca-bundle.crt`。最终模板如带此文件，保留其来源、许可并向接收者给出对应 MPL 文件的源形式或取得方式。该文件级义务与游戏源码的闭源方式可以并存。其余分别以最终模板的文件和构建标志为准。CC 条款核对以标注版本和原始声明为准。[OSI 许可目录](https://opensource.org/licenses/) · [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0) · [GNU 许可证](https://www.gnu.org/licenses/) · [MPL 2.0](https://www.mozilla.org/MPL/2.0/) · [CC 许可与工具](https://creativecommons.org/share-your-work/cclicenses/) · [CC BY-NC-SA 4.0 全文](https://creativecommons.org/licenses/by-nc-sa/4.0/legalcode.en) · [SIL OFL](https://openfontlicense.org/open-font-license-official-text/)

## 5. Steam 发行前整改清单

1. **P0** 先决定两位守卫、两套大肥鱼伪装是否能得到商业授权。若授权，书面列出发行主体、付费/免费本体、DLC、皮肤、跨区 Steam、宣传及剪辑、改编/分发、期限、转授权 Valve 所需权限、署名、Steam 技术保护兼容。无法补齐时走独立改稿，先改站姿、侧背轮廓与配饰，只用原创玩法描述和项目内有权使用的参考，再迁移到原图集路径/帧顺序规范。以同一稳定 ID、动作名、战斗结算、存档、锚点和遮罩接口迁移。同步清掉旧版素材、旧 HD 版本、旧宣传、旧预览及两人同图在实际发布目录的残留。
2. **P1** 对商店、招募、图鉴、卡面、相册、键盘舞台、成就、商店宣传、贴标和更新文案统一使用独立角色名和原创标记。设计可保留“很会读书”“水系助攻”“星象猫”“小龙”“哥特晚装”等梗。可可及两套伪装的原型要独立过一轮商用授权或视觉改稿。对现有同人关系的免责声明只能帮助降低误认，仍需作者版权链与商标合规。
3. **P2** 固化实际生成平台、条款、已找到的卡包原图及适用标识规则，确认机台参考与本地美术及声效关系，核实 Brown Bunny 衍生皮肤许可，补项目发行主体权属。以 `game/` 资源白名单或可验证的依赖闭包交付，按实际安装目录和 PCK 路径复核，将 Demo 与不需要的研究素材隔离。锁定最终名称并做商标检索，选择目标地区商标数据库，第 9、41 类为重点；如另做周边按实际商品补类。[WIPO Global Brand Database](https://www.wipo.int/en/web/global-brand-database) · [USPTO 商标检索](https://www.uspto.gov/trademarks/search)
4. **P3** 提供根目录 `THIRD-PARTY-NOTICES.txt` 与 `licenses/`，在现有制作名单入口列 Haiyoooo 及链接，文字适用范围写到具体组件。预生成玩家可见内容按 Steamworks 申报。对新 DLC、皮肤、宣传图和后续模板重新核对。确认付费内容、商店文案、截图及安装物是一套资产版本。

### AI 生成服务、标识和 Steam 问卷

- **Codex / ImageGen 批次。** S3–S5 初期文件有 ImageGen、prompt、源图和后处理证据，模型具体版本、账号地区和所用合同需要开发者确认。OpenAI 个人和商业条款均有向用户分配其享有的输出权益的规定，并要求合法输入，生成结果也可能相似。该分配不前移至参考板、第三方角色或品牌。纯 AI 表达的排他版权和可发行是两项权利核对。美国著作权局侧重人类创作贡献，留存人工设计稿、选配、裁切及多帧编辑记录有助于细化可主张范围。[OpenAI 个人条款](https://openai.com/policies/terms-of-use/) · [OpenAI 商业服务协议](https://openai.com/policies/services-agreement/) · [U.S. Copyright Office AI 报告](https://www.copyright.gov/ai/)
- **WorkBuddy 卡包四图。** 检查工具标识的裁切在适用的账号协议及发行地区的含义。四张原图可读标识为“AI生成 / WORKBUDDY”，成品已裁去；腾讯 WorkBuddy 有个人、企业及不同地区合同；部分企业条款明确限制移除技术标识。留存具体生成日期和版本，确认原水印是出处/权利标记还是生成标识，再决定采用保留标识的原图、平台允许的输出方式、独立重做或退回程序贴图。中国市场适用性需单独核实，公开《标识办法》限制恶意删除法定标识。[WorkBuddy 个人服务协议](https://www.workbuddy.ai/document/term) · [WorkBuddy 企业协议](https://www.workbuddy.ai/document/enterprise-agreement) · [网信办标识办法](https://www.cac.gov.cn/2025-03/14/c_1743654684782215.htm)
- **Steam。** 只要最终包保留玩家可接触的预生成角色、动作、相册、卡包或其他 AI 辅助内容，就申报 Pre-Generated，按实际清单描述。现有运行逻辑为离线规则和已备素材，未找到运行中接入生成服务的证据。将来若运行时生成故事、语音、图像等，填 Live-Generated 与平台要求的防护。Valve 对预生成内容同样审核权利和非法内容合规，申报与许可证分别完成。在发行前登录 Steamworks 确认最终表单，核对预生成素材是否同时用于公开商店素材。[Steamworks Content Survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) · [Steamworks 发布审核](https://partner.steamgames.com/doc/store/review_process)

示例申报文案，按最终交付修订：

> 本游戏使用生成式 AI 辅助制作部分预先完成的插画、角色动画和卡包美术，并由开发者进行筛选、编辑和整合。游戏运行时使用预制资源和本地规则。

## 6. 待人工确认事项

- 提供两张 `*_user.png` 和伪装方案图 1–3 的原作者、完整 URL、原件、生成/转发链及许可。确认是否另外取得上善、ZipZipPipe、参考板制作者和新增变体作者的书面商用许可。由营销团队确认是否使用模型商标、英文识别名或联名文案。
- 提供 S3–S5、高清扩展、场景商店、二次制作与果壳鼠的账号方案、地域、创作日期、生成器/模型、输入许可和输出原件。区分用户自绘、第三方图、提示描述和仅参考的内容。
- 保存四张卡包原图、原生生成记录及去水印说明。提供该工作空间适用的 WorkBuddy 条款。确认生产方是否授权对该标识裁切，以及原图是否带可移除或平台强制保留的显式/隐式标签。
- 提供 Haiyoooo 对改绘、派生动作、付费皮肤与 DLC 的书面许可或对应发布页版本。Shapita Lite 原包和 Ben 的随包 `Read Me.txt` 已核对。补充真实水果机原型及声效创作记录。若游戏采用了额外术语表、代码或媒体等，给出源链接和最终纳入情况。
- 确认 Git 提交者、设计者、插画协作者与 Steam 发行法律主体之间的权利转让或商业授权。提供最终商店标题、区域、Capsule、预告、音轨、字库、DLC 文件清单和导出模板记录，便于最终逐包复核。

## 附录 A. 核查记录与可复核证据

- 源码与 Git 的关键交接点包括 `ca21f68`（来源与登记）、`188a9ff`（原兔包、字体及基础动画）、`48b9e57`（S5 守卫/动画/音频）、`b213680`（高清生活帧）、`9822616`（商城）、`b56564b`（伪装第二版）、`fb34426`（全键盘打字）、`fff9c14`（本次 HEAD）。追溯以本地现存 refs、reflog 与档案为准。旧归档名和早期提交号出现在约定文件，不能据此声称该独立历史已完整存在于当前 `.git`。
- Brown Bunny ZIP 实测 SHA-256 为 `8915db74ff0132653b3f2bdd38645fdee6e13e9ef8714ff5135f824992b7f0bc`，与 `research/brown-bunny/SOURCE.md` 相同。原包运行入选 54 PNG 全部与 ZIP 内原件哈希匹配。参考包还含原版角色/狼、受伤或死亡帧、GIF 预览、烘焙英文 UI 与 AppleDouble，当前项目仅采用上述 54 个源图。源作者授权应与其图像衍生的 SpriteFrames、S5 生活补帧、相册和皮肤记录一起查阅。
- Noto OTF 文件 SHA-256 为 `2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b`，工程、研究副本与上游 `Sans2.004` 的同款 OTF 三者字节相同。工程 `OFL.txt` 与上游都有协议正文，另建议从字体 name 表保留 Adobe 版权行与发行来源一并交付。[Noto Sans2.004 固定版本](https://github.com/notofonts/noto-cjk/tree/Sans2.004/Sans/OTF/SimplifiedChinese)
- 两张用户参考文件 SHA-256：`claude_user.png` 为 `4ead4c81d64f104f6b75907bcc4e97e2e033017284d9c834354570adc7f098ff`，`deepseek_user.png` 为 `a7af7cc394e730a27068d99495c2d94a0b53fc9c11557a3c27573130f39275d0`。Pixiv 部分图片直链返回 403，作品公开数据返回 200，已从作者 B 站合辑、三视图和下游图样做视觉比对。未确认两张 Q 版参考板由何人首次制作或发布。
- Shapita Lite 官方 ZIP SHA-256 为 `f14c8dd8d7808710454cddec806a55475508b839dd35ee3bfd803a85ceaefb7a`。包内 `LICENSE.txt` 明确覆盖该 Lite 下载全部文件，`LICENSE_FOIL_MIT.txt` 点名 `csk_foil.gdshader` 与 `csk_rays.gdshader`。本地 `holographic_foil.gdshader` 与 `rays.gdshader` 对应，MIT 署名与全文可来自该版本。样例图片、贴图与脚本没有作为审查产物加入工程。
- 卡包四张原图位于 `tmp/card_art/`，直接看到原字样。原图名后缀 `13-16-34` 对应豪华，`13-17-17` 对应普通，`13-18-00` 对应高级，`13-18-35` 对应卡背，成品的大小、哈希和提示由 `tools/policy_garden_guard_s5_card_pack.json` 登记。
- 历史 `backup/s4-before-bugfix-20261112/garden_guard_s4_windows.zip` 内 `garden_guard_s4/licenses/Godot-and-third-party.txt` 有引擎文本、各版权记录及许可全文，且与另一 S4 全工作区 ZIP 内同名清单内容相符。S4 外置窗口说明已见 Haiyoooo 文案，当前商业提交仍需在实际安装和运行入口核验。
- 根据运行脚本、场景、资源和 JSON 字面 `res://` 路径做的静态路径统计只是线索，动态组合路径和真实可达性需由运行与最终包复核。当前两个没有被精确字面引用的候选都应按 `all_resources` 检查，分别为 `game/assets/garden_guard_s5/camp/meal_root_bun.svg` 和 `game/assets/brown_bunny/Farming/bambooPlanter.png`。前者同目录另有 `meal_root_bun_fixed.svg`，后者仍在 Haiyoooo 署名范围。
- 已运行 `python -X utf8 design/garden-guard/validate_plan.py`，21 项通过。该检查只限计划与源码事实。本次审查未构建发布包、未改写现有游戏代码、素材、许可或旧归档。
