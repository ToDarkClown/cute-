# KuroCat 源码引用与许可

## 键盘布局与弹簧算法

上游为 [qianyiai/kurocat](https://github.com/qianyiai/kurocat)。项目使用的上游提交为 `3279a8af377c33149f9cd0318da0025a8d1427be`。

- [keyboardLayout.ts](https://github.com/qianyiai/kurocat/blob/3279a8af377c33149f9cd0318da0025a8d1427be/src/keyboardLayout.ts) 的布局数据改编为项目的 [`s5_typing_keyboard.json`](../game/data/s5_typing_keyboard.json)。
- [catEngine.ts](https://github.com/qianyiai/kurocat/blob/3279a8af377c33149f9cd0318da0025a8d1427be/src/catEngine.ts) 的二阶弹簧算法改编为 [`s5_typing_view.gd`](../game/scripts/garden_guard/s5_typing_view.gd) 中的 GDScript 实现。

Copyright (c) 2026 KuroCat Contributors

MIT 要求在软件的所有副本或实质部分中保留版权及许可声明。项目内的[完整 MIT 许可证](../game/assets/garden_guard_s5_typing/KUROCAT-LICENSE.txt)与[该提交的上游许可证](https://github.com/qianyiai/kurocat/blob/3279a8af377c33149f9cd0318da0025a8d1427be/LICENSE)文本一致。

## 许可范围

本条目只覆盖本项目实际改写的 KuroCat 代码：

- `game/scripts/garden_guard/s5_typing_view.gd`：视线夹取、弹簧跟随和蜷爪姿态的实现思路。
- `game/scripts/garden_guard/s5_typing_gaze.gdshader`：瞳孔保持在眼内的绘制约束。
- `game/data/s5_typing_keyboard.json`：由 `keyboardLayout.ts` 改编的键盘布局数据。

KuroCat 仓库根许可与其 `src/assets/dafeiyu/LICENSE-MIT.txt` 对运行帧的表述存在范围冲突。本项目没有把 KuroCat 的角色图像或动画帧纳入游戏资源，因此不依赖那些素材条目。本条目只覆盖代码；当前角色美术是项目自己的篮球鸡和萝卜猫，与 KuroCat 角色无关。

## 角色美术使用情况

当前运行角色是项目自己的篮球鸡和萝卜猫，依据用户确认的概念图生成，制作记录见 [S5 美术执行修订](../research/garden-guard/s5/art_direction.md) 与 [守卫刷新记录](../research/garden-guard/guardian_refresh/generation.json)。早期参考形象已停用；运行时旧图 `garden_guard_s5_typing/duet.png` 已于 2026-11-28 删除。`deepseek`／`claude` 只作为存档兼容的内部 ID 保留，玩家可见名称为篮球鸡／萝卜猫。KuroCat 的角色图像、动画帧均未纳入游戏资源。上文的 MIT 许可只对应项目引用的 KuroCat 源码。
