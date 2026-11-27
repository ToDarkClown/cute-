# 第三方参考与许可

当前「萝卜卡包」通过 `s5_app.gd` 加载 `card_pack_opening.gd`。开包界面用 `card_view.gd` 创建卡片，用 `rarity_reveal.gd` 播放稀有度效果。以下记录这些实现使用的代码与设计参考，核对日期为 2026-11-26。

## 透视翻卡

- **faux-3d-perspective-shader-godot** — https://github.com/codevogel/faux-3d-perspective-shader-godot
- 许可：MIT
- 参考内容：`SubViewportContainer` 上对整张 2D 卡片做透视变换、翻转经过 90° 时切换正反面并翻转 UV 的思路。
- 本工程实现：`shaders/perspective.gdshader` 独立实现顶点投影、透视插值和翻面，使用 `flip_deg` 与 `tilt_deg`。与 CodeVogel 和其上游 [Hei 的 2D-perspective](https://godotshaders.com/shader/2d-perspective/) 对照，未发现移植的着色器代码段。

## 全息卡面

- **2D Holographic Card Shader**（AquaBaby）— https://godotshaders.com/shader/2d-holographic-card-shader/
- 页面将代码标注为 CC0，并注明示例图片和视频的授权另计。页面引用了 Hei 的透视和 [thebasdagger 的 foil 效果](https://godotshaders.com/shader/simple-dynamic-holographic-card-effect-foil/)。
- 本工程参考全息遮罩和随角度变化的反光。当前实现使用独立的内层着色器。与帖子代码对照，未发现从该帖或其引用示例移植的代码段。当前内层着色器保留的 Shapita 代码见下节。

## 全息与光束材质（v2 起）

- **Card Shop Simulator Kit — Card Shop Lite v1.0**（Shapita）— [官方发布页](https://shapita.itch.io/card-shop-simulator-kit)
  - `shaders/holographic_foil.gdshader` 保留 `csk_foil.gdshader` 的 `hash(vec2)` 函数，用于纸纹、闪点和镭射刻面，由 `card_view.gd` 加载。
  - `shaders/rays.gdshader` 从 `csk_rays.gdshader` 移植到 `canvas_item`，保留放射光束公式，由 `rarity_reveal.gd` 用于稀有度揭晓。
  - Copyright (c) 2026 Shapita。随工程保存的 [MIT 全文](Shapita-Foil-MIT.txt)直接取自免费版 ZIP 中针对这两份着色器的 `LICENSE_FOIL_MIT.txt`。

- **Ben's Booster Pack 3D Model** — 个人/商用免费，禁止转售、重传或声称原创（见包内 `Read Me.txt`）
  - 使用方式：**仅作造型参考**（立式卡包比例、锯齿状撕口、四角铆钉、封口带、底部铭牌位）。
    其自带的 `Default Texture.png` 是 UV 展开模板（只有 Front/Back/FTop 网格线），不含成品图案。
  - 未导入任何网格、贴图或代码；卡包美术是自行生成的 2D 图片，不构成对该模型的再分发。

## 演出节奏

- **react-cards-opening** — https://github.com/BetterTyped/react-cards-opening
- **card-pack-animations** — https://github.com/samoyedscript/card-pack-animations
- 两者是交互参考，上游均为 MIT。游戏的开包、飞卡与稀有度揭晓由 Godot 原生脚本实现。当前工程未发现来自两项目的代码或素材。

## 引擎与字体

- Godot Engine 4.7.2（MIT）
- Noto Sans CJK SC — `game/assets/fonts/noto_sans_cjk_sc_regular.otf`，SIL Open Font License 1.1，见同目录 `OFL.txt`

## 素材

卡面立绘全部复用工程内已有素材（`ArtLibrary.portrait()`）。结果页背景为运行时程序化生成。

### 卡包与卡背图片（v3 起，AI 生成）

| 文件 | 用途 | 尺寸 |
| --- | --- | --- |
| `game/assets/garden_guard_s5/card_pack/pack_normal.png` | 普通卡包 | 480×680 |
| `game/assets/garden_guard_s5/card_pack/pack_premium.png` | 高级卡包 | 480×680 |
| `game/assets/garden_guard_s5/card_pack/pack_deluxe.png` | 豪华卡包 | 480×680 |
| `game/assets/garden_guard_s5/card_pack/card_back.png` | 卡背 | 560×784 |

- 来源：WorkBuddy 内置 **ImageGen** 文生图，提示词与 `sha256` 见 `tools/policy_garden_guard_s5_card_pack.json`。
- 后处理：生成图右下角带工具水印带，由 `--headless --script` 离线脚本裁掉，再按目标比例居中裁切、LANCZOS 缩放，
  存为 RGB8。仓库里的文件是**后处理之后**的版本，hash 以上述 policy 为准。
- 这四张图片沿用项目的萝卜和菜园美术方向。卡包造型参考见上文 Ben 条目。
- 缺失时自动退回程序化贴图（`tearable_pack._make_pack_texture()`、`card_view._build_back()`），
  所以删图不会崩，只会变回纯色版本。

