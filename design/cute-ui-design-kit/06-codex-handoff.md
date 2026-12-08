# 交给 Codex：UI 与视觉打磨任务书（含 v2 萌芽版）

> 用法：把这一页全文复制给 Codex，并把整个 `cute-ui-design-kit/` 文件夹放进仓库根目录的 `design/`，路径为 `design/cute-ui-design-kit/`。设计包本身不进游戏运行时；要用到的切图、图标和字体，按第 3 节复制到 `res://ui/kit/`。

## 0. v2「萌芽版」本轮任务（先做这一节）

v1 的主题与切图已经接入游戏。本轮只做外观，不改玩法、数值、碰撞和节点名（第 3 节的硬性约束全部照旧）。每个阶段一个 PR，附默认窗口下的改前 / 改后截图，并跑现有测试。

| 阶段 | 内容 | 依据 | 验收 |
| --- | --- | --- | --- |
| V2-0 直接替换 | 覆盖 80 张 parts 与 38 + 10 个图标 | `02-ui-kit/godot-integration.md` 第 0 节 | `s8_cute_ui_test.gd` 通过；设置页与 `04-screens/main/settings.png` 观感一致 |
| V2-1 游乐园大厅 | 背景、招牌、返回路牌、最近 / 金币小牌、精选摊位（遮阳篷、木相框、便签）、分隔带花环、门票卡、价签、栅栏锁罩 | `07-art/lobby/README.md` | 与 `04-screens/arcade/lobby.png` 并排一致；9 张封面原图不变；悬停、点击、键盘焦点、「最近游玩」跳转都照旧；大字号下标题不溢出 |
| V2-2 萝卜小院 | 小岛底图（三种地貌）、小路、木牌、苗床、宠物坐垫、道具、HUD 小牌 | `07-art/garden/README.md` | 与 `04-screens/garden/island.png` 一致；窗口形状 / 点击区域 / 透明区与原来相同 |
| V2-3 连珠小径 | 台面、可平铺小路（Line2D）、起点洞与终点树桩、糖果珠三层（底色 / 特殊标 / 固定高光）、发射器、顶栏与底栏 | `07-art/marble/README.md` | 与 `04-screens/arcade/marble.png` 一致；各关路径、发射角、换珠和消除判定完全不变 |
| V2-4 花园弹珠台 | 外壳、台面、互动件精灵、按键样式、奶油纸侧栏文字配色 | `07-art/pinball/README.md` | 调试绘制叠加 WALLS / SLINGS 与新底图对齐；与 `pinball.png` 一致 |
| V2-5 弹球消砖 | 外壳、砖块、挡板三段式、球、道具胶囊、顶栏纸槽、底栏新布局 | `07-art/breakout/README.md` | 碰撞仍为 46×18 砖、76 px 挡板；底栏按钮不再压木栏，间距 ≥ 8 px；与 `breakout.png` 一致 |
| V2-6 泡泡龙 | 机框、池塘台面、泡泡与色弱符号、特殊泡、炮台、藤蔓、底栏面板 | `07-art/bubble/README.md` | 网格半径 18、危险线位置不变；与 `bubble.png` 一致 |
| V2-7 接种子 | 细木相框、顶栏卡片、丰收丝带、底栏 | `07-art/seed/README.md` | 原有果园插画、竹篮、种子贴图不变；与 `seed.png` 一致 |

通用做法：

- 每个 `07-art/<模块>/README.md` 都写了「图层顺序」和「每张图替换哪段 `draw_*` 代码」。先按图层顺序把贴图画上，再删掉对应的程序绘制，最后核对文字颜色。
- 九宫格参数一律读 `manifest.json`：slice → texture_margin（已含 pad），pad → expand_margin，content → content_margin，tile / tile-x → TILE_FIT。
- 各模块 README 的「与需求不同处」以代码为准；如果作者想按需求改代码里的尺寸，另开 PR，不和美术混在一起。
- 若某处 README 与界面稿冲突，以 README 写明的坐标为准，并在 PR 里说明。

## 1. 背景

这是 Godot 4 游戏「守住萝卜田」，包含塔防主线、萝卜小院、桌边团子兔，以及 9 个小游戏。游戏逻辑已经完成，现在只做 UI 和视觉。

现状问题有三处：

- **设置页模块分好了，但很空。** 原因是一个设置占一张 StyleBoxFlat 平卡、复选框写「已开启 / 已关闭」、字体是合成粗体。
- **花园弹珠台很粗糙。** 原因是场景全用 `draw_*` 程序绘制。
- **接种子观感好。** 它走的是「AI 出图 → 抠图 → 引擎摆放」流程，这次要把这条流程推广到全部场景。

## 2. 设计包里有什么

| 路径 | 内容 | 你怎么用 |
|---|---|---|
| `01-design-system/` | 色板、字体、材质、规则（design-system.md / tokens.json） | 颜色和字号以 tokens.json 为准 |
| `02-ui-kit/png/@1x @2x @3x` | 98 张界面切图（面板、按钮四态、开关、滑条、页签、进度条等） | 做成 Theme，见 `02-ui-kit/godot-integration.md` |
| `02-ui-kit/ui-kit-manifest.json` | 每张切图的 texture/expand/content margin 和拉伸方式 | 生成 StyleBoxTexture 时直接读取 |
| `03-icons/svg/{color,mono}`、`03-icons/png/@1x..@3x` | 68 个图标 | 替换按钮和标签上的程序图标 |
| `04-screens/<组>/<页>.html/.png` | 每个界面的目标稿，逻辑分辨率与游戏一致 | **布局、尺寸、层级以 HTML 为准**，可以在浏览器开发者工具里量像素 |
| `05-asset-specs/` | 素材规格表 asset-list.csv、出图提示词 prompts/、弹珠台碰撞参考图 | 出图和摆放的依据 |
| `src/` | 生成以上全部内容的源码（kit.css、icons.js、render.js 等） | 修改样式后可重新导出 |

界面稿里有两类占位：

- 标着「ART P-xxx」的色块是待出图的位置，P-xxx 对应 `asset-list.csv` 的一行。
- 团子兔剪影 `[data-bun]` 是角色头像的占位，用真实的伙伴头像（P-CHR-xx）替换。

## 3. 硬性约束

1. **不改游戏逻辑和数值。**
   - 不改存档格式、关卡数据、经济数值。
   - 不改 `s5_pinball_layout.gd` 等碰撞和物理常量。
   - 美术只能贴合现有坐标。
2. **不改被引用的节点名**，例如 `Setting_<key>`、`BossKey`、`VolumeSlider`、`LevelPlaque`、`ArcadeCTA`、`BattleSidebar`、`PrimaryAction`、`ArcadeToolbar`、`ArcadeResizeGrip`。改布局前先 grep 这些名字在哪里被用到。
3. **保留现有功能入口和文字。** 界面稿是重新排版，不是删功能；稿里出现的文字都来自游戏现有字符串。
4. **兼容现有辅助选项：**
   - 「大字号」：字号整体 +2，长内容滚动。
   - 「减少动作」：去掉上浮、滑入和彩纸动画。
   - 「透明兼容底板」：不受影响。
5. **素材登记：**
   - 新素材按 `素材调用与登记规范.md` 和对应 policy json 登记。
   - 字体（Noto Sans SC、ZCOOL KuaiLe，都是 OFL）放进 `licenses/`。
6. **一阶段一个 PR，小步提交。**
   - 每个 PR 附默认窗口（1600×900，即 1.25 倍）下的改前、改后截图。
   - 每个 PR 跑一遍现有测试和自动化脚本。

## 4. 分阶段计划与验收

### 阶段 0：导入

- **做什么：**
  - 把 `02-ui-kit/png/@1x/`、`ui-kit-manifest.json` 和 `03-icons/svg/` 复制到 `res://ui/kit/`。
  - 导入字体 Noto Sans SC Regular / Medium / Bold 和 ZCOOL KuaiLe。
- **验收：** 编辑器里能预览所有切图；字体能渲染中文；`licenses/` 已登记。

### 阶段 1：主题

- **做什么：**
  - 按 `godot-integration.md` 第 4、5 节，从 manifest 生成 StyleBoxTexture 和 Theme，包括类型变体 PrimaryButton / AccentButton / DangerButton / CtaButton。
  - 在 `s5_ui_kit.gd` 里接入。
  - 去掉 `variation_embolden`，改用真实字重。
- **验收：** 搭一个测试场景，摆出按钮四态、开关、滑条、页签、进度条、输入框、滚动条，截图与 `02-ui-kit/ui-kit-sheet.png` 对比，观感一致。

### 阶段 2：弹窗外壳和提示

- **做什么：**
  - `s5_menus.page()` / `open_content_modal` 统一为：
    - 纸面板 panel_paper_stitch
    - 木牌标题 plaque_wood
    - 木质关闭钮 btn_close_*
    - 虚线分隔的底部动作栏
    - 38% 背景压暗
  - toast 改用 panel_toast，tooltip 改用 panel_tooltip 加尾巴。
- **验收：** 帮助、战报、天赋等所有弹窗外壳一致；与 `04-screens/main/settings.png` 的外壳对比一致。

### 阶段 3：两个设置页

- **做什么：**
  - 把 `s5_app.gd` 的 `open_settings()` 和 `s6_manage_pages.gd` 的 `settings()` 改成「设置行」布局。每行是：36px 图标块、名称、一行说明、右侧控件。
  - 开关改用 CheckButton 加 toggle 图标。
  - 布局见：
    - `04-screens/main/settings.html`：两栏，底部放帮助和退出
    - `04-screens/garden/manage-settings.html`
- **验收：** 所有设置项还在，并且能用；节点名不变；大字号下不溢出；截图与稿件对比一致。

### 阶段 4：逐页打磨

按以下顺序，每页对照 `04-screens/` 的 HTML 稿：

1. **主战场：** battle-prep、battle-wave，包括顶栏、右侧营帐、菜地、底栏技能槽、开始守护。
2. **结算：** result-*；奖励选卡：reward-cards。
3. **主线其他弹窗：** 选关、出征简报、高级出征、天赋、波次详情、守卫属性、战报、图鉴。
4. **小院：**
   - island（小院本身）
   - 管理中心 8 页 manage-*
   - 萝卜小铺 shop-modal / manage-shop
5. **桌宠：** pet-window、pet-menu、pet-settings、pet-outfit、pet-furniture、pet-roster、typing-mode。
6. **游乐园：**
   - 大厅 lobby
   - 共用结算 result-page / result-popup
   - 工具栏 toolbar-sheet
   - 各机台 HUD

**验收：** 每页截图与稿件并排对比；交互、快捷键、提示文字不变。

### 阶段 5：美术替换

- **出图：**
  - 按 `05-asset-specs/asset-list.csv` 的优先级出图，先做 P0。
  - 提示词在 `05-asset-specs/prompts/`，统一风格见 `style-bible.md`。
  - 抠图沿用 `tools/build_seed_art_v2.py` 的品红底流程。
- **花园弹珠台重做：**
  - 场地底图按 `05-asset-specs/pinball-layout-guide.png` 绘制。
  - 碰撞常量不动，互动件做成独立精灵，摆在原坐标上。
  - 分层方式见 `04-screens/arcade/pinball-layers.html` 和 `prompts/pinball.md`。
  - 烘焙尺寸 480×400 / 720×600 / 960×800 / 1200×1000。
- **验收：**
  - 弹珠在新底图上的碰撞与旧版完全一致：回放同一局，或用调试绘制叠加 WALLS、SLINGS 检查。
  - 观感与 `04-screens/arcade/pinball.png` 一致。

## 5. 不确定的地方，请先核实

- `godot-integration.md` 里的 Godot API 名称没有对照官方文档核对，请对照你所用的 Godot 版本检查。
- 以下几处是读代码时就有疑问的点，改之前先确认：
  - 三个游戏在大厅和 HUD 里名称不一致：接种子 / 丰收果园、泡泡龙 / 田园泡泡龙、弹球消砖 / 田园弹球。界面稿沿用了代码里的现状，是否统一由作者决定。
  - 大厅的「6 项」是写死的字符串。
  - 弹球消砖底栏的工具栏与道具栏在代码坐标上重叠；萝卜空战的暂停键与工具栏重叠。
  - 布阵草案页（`presets`）在 S5 主界面找不到入口。
