# 主线地图素材生成与处理记录（2026-11-28）

本目录记录 S5 主线地图环境美术的原始生成图、生成提示词、选用件与离线处理流程。
运行库只包含 `game/assets/garden_guard_s5_scene/` 下的成品；原始生成图与候选保留在这里，不进入游戏包。

## 文件结构

- `raw/`：图像生成工具直接输出的 1024×1024 原始 PNG（未裁切、未去底）。
- `selected/`：本轮实际采用的 13 张原始图，用稳定名称保存，作为 `tools/build_s5_scene_art.py` 的输入。
- `../policy_garden_guard_s5_scene_art.json`（在 `tools/`）：41 张成品的目标路径、画布、SHA-256、来源图哈希与提示词摘要。批准后不再自动刷新。

## 选用的原始图

| 选用名 | 原始输出 | 用途 |
| --- | --- | --- |
| grass_01 | Seamless_hand_painted_spring_m_2026-11-28T07-29-50.png | 初春草甸底色 / 拼接层 |
| grass_02 | Seamless_hand_painted_meadow_g_2026-11-28T07-30-04.png | 深一档草色叠加 |
| grass_03 | Seamless_hand_painted_meadow_g_2026-11-28T07-30-20.png | 带裸土的草地变体 |
| soil | Seamless_hand_painted_bare_soi_2026-11-28T07-30-38.png | 裸土贴片 / 土坪 |
| moss | Seamless_hand_painted_moss_gro_2026-11-28T07-34-14.png | 苔藓与湿地底色 |
| dirt | Seamless_hand_painted_dirt_roa_2026-11-28T07-33-58.png | 道路泥土 |
| wheat | Seamless_hand_painted_golden_w_2026-11-28T07-38-27.png | 金色麦田底色 |
| trees | A_sprite_sheet_of_four_separat_2026-11-28T07-32-41.png | 4 种树 |
| bushes | A_sprite_sheet_of_six_separate_2026-11-28T07-33-01.png | 6 种灌木/花草 |
| props | A_sprite_sheet_of_six_separate_2026-11-28T07-33-32.png | 石块/树桩/树枝/木桶/木箱 |
| farm | A_sprite_sheet_of_four_separat_2026-11-28T07-33-46.png | 栅栏/草垛/路标/木桶 |
| wetland | A_sprite_sheet_of_six_separate_2026-11-28T07-38-45.png | 蘑菇/芦苇/睡莲/湿地石/沼泽草/苔藓木 |
| granary | A_charming_fairy_tale_countrys_2026-11-28T07-31-57.png | 萝卜仓 |

## 提示词

统一风格句（所有植被、道具、建筑共用）：

> Cozy storybook cartoon illustration for a premium 2D indie game, clean simplified shapes, soft warm painted shading with subtle brush texture, thin warm dark-brown outline, matte colors, no 3D render, no photorealism. Elevated top-down three-quarter orthographic view, consistent upper-left warm sunlight, restrained palette of meadow green, olive, warm cream, ochre and muted terracotta. Each object fully separated, transparent background, generous padding, no ground, no cast shadows, no text, no watermark, no labels.

地面/道路：

> Seamless hand-painted … ground texture, directly top-down view, low contrast, evenly lit, no objects, no baked shadows, no borders, perfectly tileable on all four edges.

具体逐项提示词保存在 `tools/policy_garden_guard_s5_scene_art.json` 的 `prompts` 字段，与成品一起冻结。

## 离线处理

`python -X utf8 tools/build_s5_scene_art.py` 完成以下步骤（确定性，不联网）：

1. 近白背景抠图：亮度 > 208 且饱和度 < 26 判定为背景，边界 0.8px 高斯软化，再按 alpha 反解白边颜色。
2. 256px 连通域分析定位拼图元素，回投到 1024px 原图切分，按行/列排序对应名称。
3. 裁切透明边、按 3% 留边、等比缩放到目标画布、底部居中锚点。
4. 地面纹理：裁 960×960 避开右下角水印，低频亮度平坦化（去除重复感），半偏移混合做成无缝，缩放到 512。
5. 泥土额外做对比度 1.55、亮度提升、细颗粒与锐化，保证在 232px 世界 UV 下仍能看见砂砾。
6. 棋盘格测试：2×2 平铺检查接缝；包装前后边缘差值 ≈ 内部差值。
7. 地面贴片：用 7×10 低频随机场生成有机 alpha，套在土壤/苔藓/草地纹理上。
8. 守卫落点：草地与土壤按 56% 混合、压平对比度、加干黄偏色与一圈凹陷阴影，导出 200px 带 alpha 贴片。

## 来源与许可

这些图由项目的图像生成工具生成，再由上表脚本离线处理；没有使用任何第三方游戏截图、贴图或角色素材。它们在 `tools/policy_garden_guard_s5_scene_art.json` 中以"项目原创、AI 辅助生成"登记，不声明为 MIT、CC0 或其他第三方许可证。
