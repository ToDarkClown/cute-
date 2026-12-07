# 美术风格圣经 Style bible

全部出图提示词都以这一页为准。各模块的提示词在同目录的 `main.md`、`garden.md`、`pet-shop.md`、`arcade.md`、`pinball.md`、`ui-kit.md` 里。每个提示词都可以直接使用，因为都已经包含下面的「通用风格段」。

## 1. 风格定位

**温暖的田园绘本感。** 画面像手绘水粉（gouache）画在奶油色纸上，形体圆润，角色是软乎乎的团子造型，画面安静、有生活感。

参照游戏里已经通过的「接种子 / 丰收果园」素材：一样的笔触、一样的暖光、一样的暖棕描边。

## 2. 通用风格段（每条提示词都带）

```
cozy hand-painted pastoral storybook illustration, soft gouache texture on warm cream paper,
gentle light from the top-left, warm brown outlines (never black), rounded chubby shapes,
low-saturation leaf greens, clay oranges, wheat yellows and sky blues, subtle paper grain,
calm and friendly mood, no text, no letters, no watermark
```

## 3. 统一规则

| 项目 | 规则 |
|---|---|
| 光源 | 左上方 45°，阴影落在右下。所有素材一致，拼在一起才不穿帮 |
| 描边 | 暖棕 #4a3221 至 #6e4527，线宽随物体大小变化。禁止纯黑描边 |
| 色板 | 只用设计系统色板（`01-design-system/tokens.json`）及其明暗变化。饱和度宁低勿高 |
| 视角 | 战场和小院用 3/4 俯视（约 35°）；弹珠台、弹球、泡泡龙这类机台场地用正俯视；角色立绘用正面略侧 |
| 角色 | 团子造型：大头小身体、圆眼、腮红。不同伙伴靠配色和标志物区分（见 main.md 的 P-CHR） |
| 文字 | 图里一律不出现文字，文字由引擎绘制 |
| 背景 | 需要抠图的精灵用纯品红 #ff00ff 底；整张背景图不抠 |

## 4. 出图与抠图流程（沿用 `tools/build_seed_art_v2.py`）

1. **出图。** 用 ImageGen 出 1024×1024 源图。精灵用 #ff00ff 底，一张只放一个物件；序列帧画成横排等距网格。
2. **抠图。** 用现有脚本的 key `min(R,B) - G` 去掉品红背景，收边 1px，去掉品红溢色。
3. **裁切。** 按规格表的 @1x 尺寸 ×2 出 @2x、×3 出 @3x。用 Lanczos 缩放，缩放后轻微锐化。
4. **登记。** 按 `素材调用与登记规范.md` 和对应的 policy json 登记，在 `licenses/` 写明来源（AI 生成、生成日期、提示词编号）。
5. **验收。** 把图放进对应界面稿（`04-screens/`）的 ART 位置，同时检查三点：
   - 光源方向是否一致
   - 描边颜色是否一致
   - 缩到 @1x 后轮廓是否还清楚

## 5. 负面提示（negative prompt）

```
photorealistic, 3D render, glossy plastic, neon, harsh black outlines, pure black shadows,
anime screentone, pixel art, text, letters, numbers, logo, watermark, signature, frame, border,
busy background clutter, oversaturated colors, cold blue lighting
```

## 6. 编号规则

格式是 `P-<模块>-<两位序号>`。界面稿里每个「ART P-xxx」标签都对应规格表（`asset-list.csv`）的一行，以及某个提示词文件里的一节。

| 模块 | 含义 |
|---|---|
| UI | 界面材质（纸纹、木纹，可选升级） |
| BTL / MAP / MAIN | 战场、地图、主线界面插画 |
| CHR / ENM | 8 位守卫伙伴、来客（敌人） |
| GDN / FOOD | 小院、作物与料理 |
| PET / SHOP | 桌宠与家具、商店 |
| ARC / CARD | 游乐园大厅、卡包与卡面 |
| PIN / SEED / BUB / MAR / BRK / SKY / FRT / SLT | 各小游戏 |
