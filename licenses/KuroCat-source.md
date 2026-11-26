# KuroCat 源码引用与许可

## 键盘布局与弹簧算法

上游为 [qianyiai/kurocat](https://github.com/qianyiai/kurocat)。项目使用的上游提交为 `3279a8af377c33149f9cd0318da0025a8d1427be`。

- [keyboardLayout.ts](https://github.com/qianyiai/kurocat/blob/3279a8af377c33149f9cd0318da0025a8d1427be/src/keyboardLayout.ts) 的布局数据改编为项目的 [`s5_typing_keyboard.json`](../game/data/s5_typing_keyboard.json)。
- [catEngine.ts](https://github.com/qianyiai/kurocat/blob/3279a8af377c33149f9cd0318da0025a8d1427be/src/catEngine.ts) 的二阶弹簧算法改编为 [`s5_typing_view.gd`](../game/scripts/garden_guard/s5_typing_view.gd) 中的 GDScript 实现。

Copyright (c) 2026 KuroCat Contributors

MIT 要求在软件的所有副本或实质部分中保留版权及许可声明。项目内的[完整 MIT 许可证](../game/assets/garden_guard_s5_typing/KUROCAT-LICENSE.txt)与[该提交的上游许可证](https://github.com/qianyiai/kurocat/blob/3279a8af377c33149f9cd0318da0025a8d1427be/LICENSE)文本一致。

## 角色美术使用情况

本项目依据参考图生成了自己的角色图。S5 的 DeepSeek 角色依据用户提供的设定板生成，制作记录见 [S5 美术执行修订](../research/garden-guard/s5/art_direction.md)。KuroCat 的猫咪和大肥鱼原始图像、动画帧均未纳入游戏资源。上文的 MIT 许可对应项目引用的 KuroCat 源码。
