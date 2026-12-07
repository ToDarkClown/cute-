# 守住萝卜田 · UI 与素材设计包

这是一套完整的视觉方案，名为「小院手账」，覆盖全部窗口：塔防主线、萝卜小院、桌边团子兔、萝卜游乐园 9 款小游戏。每个界面都同时给出 **HTML 源稿**和 **PNG 渲染图**，所有切图都带 Godot 九宫格参数。

> 内容依据：在线阅读 GitHub 仓库 ToDarkClown/cute- 的 main 分支（未下载到本地）。界面文字、尺寸和区域都来自代码。

## 先看这几张

1. `01-design-system/design-system.png`：方向、色板、字体、材质、规则。
2. `02-ui-kit/ui-kit-sheet.png`：全部组件和状态。
3. `04-screens/main/settings.png`：设置页改造示范，对应「模块分好了却很空」的问题。
4. `04-screens/arcade/pinball.png`：花园弹珠台重做，对应「什么都有但粗糙」的问题。
5. `04-screens/index.html`：所有界面稿的索引，用浏览器打开。

## 目录

```
README.md                  本文件
01-design-system/          design-system.md / tokens.json / design-system.html+png
02-ui-kit/
  png/@1x @2x @3x/         98 张透明切图（面板、按钮四态、开关、滑条、页签、进度条、输入框、滚动条、胶囊、角标…）
  ui-kit-manifest.json     每张切图的 texture_margin / expand_margin / content_margin / 拉伸方式（@1x 像素）
  ui-kit-sheet.html+png    组件总表
  godot-integration.md     接入 Godot 的方法、主题映射、主题生成脚本示意、现有代码替换点
03-icons/
  svg/color, svg/mono      68 个图标（24 栅格，暖棕描边）
  png/@1x @2x @3x/         24 / 48 / 72 px，彩色 <name>.png 与单色 <name>_mono.png
  icon-sheet.html+png      图标总表
04-screens/
  index.html               界面稿索引（共 48 张，每张都有 HTML + PNG）
  main/                    主线：战场（布阵 / 交战）、设置、选关、出征简报、高级出征、结算、选卡、天赋、波次、守卫、战报、图鉴、帮助
  garden/                  小院、管理中心 8 页、萝卜小铺
  pet/                     桌宠、桌宠菜单、设置、装扮、家具、换伙伴、打字模式
  arcade/                  游乐园大厅、9 款小游戏、共用结算、工具栏、弹珠台分层图
05-asset-specs/
  asset-list.csv / .md     素材规格表（167 项：P0 40 · P1 75 · P2 52）：编号、尺寸、透明、切法、用在哪、优先级、流程
  prompts/                 出图提示词：style-bible.md（统一风格）+ 各模块
  pinball-layout-guide.*   弹珠台碰撞参考图（逐项取自 s5_pinball_layout.gd 常量）
06-codex-handoff.md        交给 Codex 的任务书（分阶段、带验收标准）
src/                       生成以上内容的源码
```

## 怎么看 HTML 稿

- 直接用浏览器打开 `.html` 文件即可。字体来自 Google Fonts（思源黑体、站酷快乐体），需要联网；离线时会退回系统字体。
- 每张稿的画布等于游戏的逻辑分辨率：主线 1280×720、管理中心 900×640、小游戏 480×400 等。用浏览器开发者工具量出的像素，就是 Godot 里的逻辑像素。
- 标有 **ART P-xxx** 的区域是待出图的位置，编号在 `05-asset-specs/asset-list.csv` 里能查到。圆滚滚的团子兔是角色头像的占位。

## 怎么在 Godot 里用

- 切图、主题和字体：见 `02-ui-kit/godot-integration.md`。最快的做法是用 @1x 切图配 StyleBoxTexture；要更锐利时，可以用自定义 StyleBox 读 @2x。
- 想让 Codex 一步步改：把 `06-codex-handoff.md` 全文复制给它。

## 重新生成

需要 Node.js、Playwright 和 Chrome。脚本默认使用本机的 Playwright 和 Chrome 路径，可以用环境变量 `PLAYWRIGHT_PATH`、`CHROME_PATH` 覆盖。在本目录下运行：

```
node src/render.js elements src/kit-export.html 02-ui-kit/png 1,2,3
node src/build-manifest.js 02-ui-kit/png
node src/gen-icon-svgs.js 03-icons/svg
node src/render.js elements src/icon-export.html 03-icons/png 1,2,3
node src/render.js page 04-screens/main/settings.html 04-screens/main/settings.png 1280 720 2
```

## 说明与限制

- **切图是可上线的终稿，界面稿是目标稿。** 切图由 HTML/CSS 渲染，纸纹用的是 SVG 噪声。界面稿里的插画是占位，需要按规格表出图。
- **`godot-integration.md` 里的 Godot API 名称未经官方文档核对**，接入前请对照你的 Godot 版本检查。
- **字体：** 思源黑体和站酷快乐体都是 SIL OFL，可以免费商用并随游戏分发，但要附带授权文件。
- **部分细节代码里没读到，界面稿按合理推断补全，并在 `06-codex-handoff.md` 第 5 节列出：** 心愿全表、访客名字、成就列表、装扮价目表。
