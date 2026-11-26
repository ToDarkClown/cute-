# 第三方参考与许可

本模块的代码为自行实现，没有直接复制下列项目的源码；以下仅记录设计与算法参考来源，以备核查。

## 透视翻卡

- **faux-3d-perspective-shader-godot** — https://github.com/codevogel/faux-3d-perspective-shader-godot
- 许可：MIT
- 参考内容：`SubViewportContainer` 上对整张 2D 卡片做透视变换、翻转经过 90° 时切换正反面并翻转 UV 的思路。
- 本工程实现：`shaders/perspective.gdshader` 自行编写，拆出 `flip_deg` 与 `tilt_deg` 两个独立参数，避免翻牌与检视倾斜争用同一值。

## 全息卡面

- **2D Holographic Card Shader** — https://godotshaders.com/shader/2d-holographic-card-shader/
- 许可：CC0
- 参考内容：`foil_mask` 灰度遮罩、角度驱动的彩虹渐变、扫光带、细闪点的组合方式。
- 本工程实现：`shaders/holographic_foil.gdshader` 自行编写，作为卡片**内层**材质独立于外层透视，不与其合并。

## 全息与光束材质（v2 起）

- **Card Shop Simulator Kit — Card Shop Lite v1.0** — MIT License, Copyright (c) 2026 Shapita
  - 参考文件：`addons/card_shop_kit/cards/csk_foil.gdshader`、`csk_rays.gdshader`
  - 使用方式：**算法移植**（spatial → canvas_item），没有直接复制文件。
    - `shaders/holographic_foil.gdshader`：thin-film 彩虹、8 次幂锐利扫光带、按朝向闪烁的细闪、边缘辉光；
      把 `VIEW·TANGENT / BINORMAL` 换成 2D 的 `tilt_xy`，把 `ALBEDO` 混合换成 `blend_mix` 覆盖。
    - `shaders/rays.gdshader`：放射光束。
  - 许可全文见素材包内 `LICENSE.txt` 与 `LICENSE_FOIL_MIT.txt`。

- **Ben's Booster Pack 3D Model** — 个人/商用免费，禁止转售、重传或声称原创（见包内 `Read Me.txt`）
  - 使用方式：**仅作造型参考**（立式卡包比例、锯齿状撕口、四角铆钉、封口带、底部铭牌位）。
    其自带的 `Default Texture.png` 是 UV 展开模板（只有 Front/Back/FTop 网格线），不含成品图案。
  - 未导入任何网格、贴图或代码；卡包美术是自行生成的 2D 图片，不构成对该模型的再分发。

## 演出节奏

- **react-cards-opening** — https://github.com/BetterTyped/react-cards-opening
- **card-pack-animations** — https://github.com/samoyedscript/card-pack-animations
- 两者为 Web/React 项目，仅参考开包、飞卡、稀有度揭示的节奏与层次划分，未移植任何代码或素材。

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
- 未引入任何第三方模型、代码或美术素材；风格参照本工程已有的萝卜/菜园美术方向，属于项目原创生成内容。
- 缺失时自动退回程序化贴图（`tearable_pack._make_pack_texture()`、`card_view._build_back()`），
  所以删图不会崩，只会变回纯色版本。

