# UI 材质（可选升级）

`02-ui-kit/` 里的切图已经能直接使用：HTML 渲染，纸纹用 SVG 噪声。下面这几张手绘材质图可以把纸纹和木纹替换成真画笔质感。替换后要重新导出切图：把图片作为 CSS 背景放进 `src/kit.css` 里的 `--grain`、`--fiber`、`--woodgrain`，再运行 `render.js elements`。优先级都是 P2，等场景和角色出完再做。

每条提示词前面都加 `style-bible.md` 里的「通用风格段」。

---

## P-UI-01 纸纹平铺 paper tile
- **用途：** 所有纸面板的底纹，替换 `--grain` 和 `--fiber`。
- **尺寸：** 512×512，无缝平铺，不透明。
- **提示词：**
  ```
  seamless tileable texture of warm cream handmade paper, very subtle fibers and soft mottling,
  even lighting, no shadows, no objects, flat top-down scan, color around #fff8e9
  ```

## P-UI-02 木纹平铺 wood tile
- **用途：** 木牌、栏杆、关闭钮，替换 `--woodgrain`。
- **尺寸：** 512×128，横向无缝平铺，不透明。
- **提示词：**
  ```
  seamless horizontal tileable texture of light honey-colored painted wood plank, soft gouache brush
  grain running left to right, gentle knots, warm brown tones from #e8c08a to #a96d3e, flat even lighting
  ```

## P-UI-03 标题木牌 wooden plaque
- **用途：** 弹窗标题牌 plaque_wood。用作九宫格：左右各留 28px 不拉伸，铜钉要落在不拉伸区内。
- **尺寸：** 源图 1024，导出 @1x 168×60（含投影）。透明底，用品红底抠图。
- **提示词：**
  ```
  a single small rounded wooden sign plaque, wide horizontal shape, two tiny brass nails at the left and right ends,
  soft painted wood grain, warm brown outline, front view, centered, on a solid magenta #ff00ff background
  ```

## P-UI-04 珐琅计分窗 enamel score window
- **用途：** 游乐园机台的计分窗 plate_enamel。用作九宫格：四角各留 16px。
- **尺寸：** 源图 1024，导出 @1x 124×68。透明底，用品红底抠图。
- **提示词：**
  ```
  a small rectangular deep green enamel display window with a polished brass rim, rounded corners,
  soft inner shadow, storybook painted style, front view, centered, on a solid magenta #ff00ff background
  ```

## P-UI-05 弹窗角花 modal corner sprig
- **用途：** 弹窗纸面板左上和右下角的小装饰（一枝萝卜叶），可选。
- **尺寸：** @1x 64×64，透明底。
- **提示词：**
  ```
  a tiny decorative sprig of two radish leaves and a small sprout, corner ornament, delicate,
  hand-painted gouache, warm brown outline, on a solid magenta #ff00ff background
  ```
