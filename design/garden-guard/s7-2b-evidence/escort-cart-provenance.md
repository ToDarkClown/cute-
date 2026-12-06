# 运菜车素材来源

- 工具为 OpenAI ImageGen。输出为 1536 × 1024 原生 RGBA。
- 风格参考为现有 S7M02 实际战场，包含木仓、道路和绿地。参考图见 S7-2 证据的 `04-escort-stations.png`。
- 原图为 `escort-cart-source.png`。以 alpha ≥24 的内容界限裁切，四边增加 12 像素留边，LANCZOS 等比缩至 320 × 226。运行图放在 `game/assets/garden_guard/s7_2b/escort_cart.png`。
- 第一批 Forge 环境检查报告 Python 多版本路径和 GBK 文件／输出以及含空格路径的告警。最终裁切显式读取原生透明通道。校验记录见资产登记。项目发行用途仍待审核。

## 生成提示

Create one game sprite on true transparent RGBA, no ground plane. The supplied game screenshot is STYLE AND CAMERA REFERENCE ONLY. Draw the new compact farm escort wagon in the same cozy hand painted rustic storybook painterly style as the timber warehouse and wooden crate, with softly bevelled warm dark outlines, toasted honey wood, golden daytime rim light, lightly worn plank grain, and clear high local contrast at 85 pixels wide. Three-quarter orthographic view from above, showing the long near side and the front facing RIGHT, with a short thick rightward tow handle. The payload is clearly identifiable harvested cream and blush daikon radishes, orange carrots, and some rich leafy green tops packed inside low wooden walls. Sturdy compact old-world agricultural wagon, no rider. One prominent circular warm wooden spoked near-side wheel, to be overlaid by the engine with rotating spokes, and a partly visible far wheel. Full prop isolated, completely within frame with clear alpha margins. No painted floor or shadow, no landscape, no words or interface. Compose a single sprite, no extra items or parts. Keep the silhouette appealing, broad and clean in miniature.
