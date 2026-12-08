# 守住萝卜田 · UI 与素材设计包 v2「小院手账 · 萌芽版」

这是「小院手账」的萌系升级版。v1 的切图和图标**文件名、尺寸、九宫格参数全部不变**，可以直接覆盖；这一版另外新增 7 个场景素材包（`07-art/`）：游乐园大厅、萝卜小院、连珠小径（祖玛）、花园弹珠台、弹球消砖、泡泡龙、接种子。

> 内容依据：在线阅读 GitHub 仓库 ToDarkClown/cute- 的 main 分支（未下载到本地）。界面文字、尺寸、坐标都来自代码；与需求描述不一致时以代码为准，并在各模块 README 里写明。

## 这一版改了什么

| 部分 | 变化 |
| --- | --- |
| UI 组件 `02-ui-kit` | 112 张切图 = v1 的 98 张（同名、同尺寸、同九宫格，逐项比对过）+ 新增 14 张。更圆的角、贴纸式双描边、果冻高光、手账点阵纸、和纸胶带、小花钉、开关上的表情球、小花滑块。 |
| 图标 `03-icons` | 68 个同名重绘：更圆润饱满，左上果冻高光，萝卜 / 种子 / 花盆 / 吐司带小脸。仍是纯色路径，Godot（ThorVG）可直接导入。 |
| 游乐园大厅 | 改成「田园游园会」：木招牌、木箭头路牌、遮阳篷摊位、暖木相框 + 奶油便签、彩旗花环、纸质门票卡片、价签状态、白栅栏锁罩。 |
| 萝卜小院 | 三种地貌的小岛底图、小路、木牌、苗床、宠物坐垫和整套道具重画，详见 `07-art/garden/README.md`。 |
| 连珠小径（祖玛） | 内外几乎全部重做：草地台面、可平铺的卵石小路、糖果珠 + 色弱符号、树桩终点洞、木筒发射器 + 小花盆底座、顶栏与底栏。 |
| 花园弹珠台 | 新外壳、草地台面、花朵弹柱、胡萝卜挡板、风车、苗圃轨道、奶油纸侧栏，碰撞几何逐项核对无偏移。 |
| 弹球消砖 | 水果篮 / 木箱 / 辣椒小脸等砖块、木框外壳、纸质顶栏，底栏重新排布（解决按钮压木栏、中心线不齐）。 |
| 泡泡龙 | 池塘荷叶台面、6 色晶透泡泡 + 色弱符号、特殊泡、带小脸的木炮台、下压藤蔓、底栏双面板。 |
| 接种子 | 保留原有果园插画、竹篮和种子，只统一外壳：细木相框、顶栏卡片、丰收丝带、底栏。 |
| 界面稿 `04-screens` | 48 张全部用 v2 样式重新渲染；大厅、小院、5 个小游戏是新画的稿。 |

## 已经接入 v1 的项目：直接替换

1. `02-ui-kit/png/@1x/` 里与 `game/assets/garden_guard/ui/cute_kit/parts/` 同名的 80 张 PNG 覆盖过去。
2. `03-icons/svg/color/` 覆盖 `cute_kit/icons/color/`（38 个），`03-icons/svg/mono/` 覆盖 `cute_kit/icons/mono/`（10 个）。
3. `game/data/s8_cute_ui.json` 不用改；跑一遍 `game/tests/s8_cute_ui_test.gd`。

详细说明见 `02-ui-kit/godot-integration.md` 第 0 节。场景素材（`07-art/`）需要改绘制代码，按 `06-codex-handoff.md` 的 v2 阶段逐个接入。

## 先看这几张

1. `04-screens/arcade/lobby.png`：游乐园大厅「田园游园会」。
2. `04-screens/garden/island.png`：萝卜小院。
3. `04-screens/arcade/marble.png`：连珠小径重做。
4. `04-screens/arcade/pinball.png`、`breakout.png`、`bubble.png`、`seed.png`：其余四个小游戏。
5. `02-ui-kit/ui-kit-sheet.png`、`03-icons/icon-sheet.png`：组件与图标总表。
6. `04-screens/index.html`：所有界面稿和素材包的索引，用浏览器打开。

## 目录

```
README.md                  本文件
cute-game-ui-handoff.md    交接文档（英文：项目背景、设计包结构、重新渲染方法，原样附上）
01-design-system/          design-system.md / tokens.json / design-system.html+png
                           cute-v2-style.md：v2 的方向、配色、形状与九宫格硬规则
02-ui-kit/
  png/@1x @2x @3x/         112 张透明切图
  ui-kit-manifest.json     每张切图的 texture / expand / content margin 与拉伸方式（@1x 像素）
  ui-kit-sheet.html+png    组件总表
  godot-integration.md     接入 Godot 的方法；第 0 节是 v2 直接替换
03-icons/
  svg/color, svg/mono      68 个图标（24 栅格，暖棕描边）
  png/@1x @2x @3x/         彩色 <name>.png 与单色 <name>_mono.png
  icon-sheet.html+png      图标总表
04-screens/
  index.html               索引（48 张界面稿 + 7 个素材包）
  main/ garden/ pet/ arcade/   每张都有 HTML 源稿 + PNG
05-asset-specs/            v1 的素材规格表与出图提示词（仍可参考；v2 已交付的部分见 07-art）
06-codex-handoff.md        交给 Codex 的任务书：v1 阶段 + v2 阶段（带验收标准）
07-art/                    v2 场景素材包，每个目录都有 png/、manifest.json、README.md（接线与坐标），多数带 sheet.png
  lobby/    游乐园大厅          garden/   萝卜小院
  marble/   连珠小径（祖玛）    pinball/  花园弹珠台
  breakout/ 弹球消砖            bubble/   泡泡龙
  seed/     接种子
src/                       生成以上全部内容的源码（kit.css、art.js、icons.js、games/*.js、render.js 等）
```

## 怎么看 HTML 稿

- 直接用浏览器打开 `.html`。字体来自 Google Fonts（思源黑体、站酷快乐体），需要联网；离线时会退回系统字体。
- 画布等于游戏的逻辑分辨率：主线 1280×720、管理中心 900×640、小游戏 480×400 等。开发者工具量出的像素就是 Godot 里的逻辑像素。
- 大厅稿直接引用游戏里的封面图：放在仓库的 `design/cute-ui-design-kit/` 下打开走相对路径，否则从仓库的公开地址加载。
- 标有 **ART P-xxx** 的区域是 v1 规格表里的待出图位置；团子兔是角色头像占位。

## 怎么在 Godot 里用

- 切图、主题和字体：`02-ui-kit/godot-integration.md`。
- 场景素材：各 `07-art/<模块>/README.md` 写了图层顺序、每张图替换哪段 `draw_*` 代码、坐标和九宫格参数；`manifest.json` 是同样信息的机器可读版。
- 让 Codex 一步步改：把 `06-codex-handoff.md` 全文复制给它。

## 重新生成

需要 Node.js、Playwright 和 Chrome（可用环境变量 `PLAYWRIGHT_PATH`、`CHROME_PATH` 指定）。在本目录下运行：

```
node src/render.js elements src/kit-export.html 02-ui-kit/png 1,2,3
node src/build-manifest.js 02-ui-kit/png
node src/gen-icon-svgs.js 03-icons/svg
node src/render.js elements src/icon-export.html 03-icons/png 1,2,3
node src/render.js elements src/games/lobby-export.html 07-art/lobby/png 1,2,3
node src/render.js page 04-screens/arcade/lobby.html 04-screens/arcade/lobby.png 1280 720 2
node src/gen-gallery.js .
```

各小游戏的导出页是 `src/games/<模块>-export.html`，命令和倍率写在对应 README 里。

## 说明与限制

- **切图是可上线的终稿，界面稿是目标稿。** 全部由 HTML / SVG 渲染，可以随时改源码重出。
- **`godot-integration.md` 和各 README 里的 Godot API 名称未经官方文档核对**，接入前请对照你的 Godot 版本检查。
- **以代码为准：** 各模块 README 的「与需求不同处」一节列出了代码里的真实尺寸（例如泡泡半径 18、连珠球 31px、砖块碰撞 46×18）。
- **字体：** 思源黑体和站酷快乐体都是 SIL OFL，可以免费商用并随游戏分发，需附带授权文件。
