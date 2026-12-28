# 小院重绘素材 yard_v3

- 内容：院门招牌、小屋、信箱、远岸栅栏、圆按钮、信息标签、管理中心顶栏与标题牌、伙伴舞台，共 17 张 PNG。
- 来源：2026-12-28 应项目方要求，由 Claude 为本项目从零绘制的矢量图；没有使用第三方素材或参考图。
- 源文件：`svg/` 为矢量源图，`lib.js`、`yard.js`、`centre.js` 为生成脚本。
- 运行图：`game/assets/garden_guard/ui/yard_v3/`，由 Godot 4.7.2 按 1:1 栅格化，画布为逻辑尺寸的 2 倍。
- 调用入口：`game/scripts/garden_guard/s6_yard_art.gd`。缺图时招牌、按钮和标签退回原 cute_kit 图。
- 登记：草案见更新包的 `registration-draft/`，经项目方确认后再合入 `tools/`。原 cute_kit 图与登记未改动。
