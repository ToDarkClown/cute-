# 小游戏代码参考

- [LeanEntropy/godot_bubbleshooter](https://github.com/LeanEntropy/godot_bubbleshooter/tree/3d38de85c9f9a915b30abc71a5a6625041318e4d)（MIT）。消除时放大并淡出、浮动计分、悬空球分开播放。按本项目事件与画布接口改写。
- [mads-fs/godot-breakout](https://github.com/mads-fs/godot-breakout/tree/c9b7e84c6e6e52b55d6c9c578ca057313f68a834)（MIT）。待发球时随挡板移动、击中挡板后加速、清场后推进。按本项目的固定物理步与角度控制改写。
- [dbisdorf/professor-pinball](https://github.com/dbisdorf/professor-pinball/tree/07d050d519a5ca9881df6e28dd1d62c0d02234c5)（MIT）。参考独立挡板、弹簧发球器、触发装置与灯光反馈的分工。本项目独立实现场地和规则。

随附原授权。美术、音乐和关卡由本项目绘制和组织，运行不依赖外部项目。

## 花园弹珠台重构参考

- **Professor Pinball’s Castle**。阅读 Table.tscn、Ball.tscn、Flipper.gd、Plunger.gd、DropTarget.gd、Rollover.gd 和 Table.gd。球体开启形状 CCD，发球器把拉出与复位分开，跌落靶同步切换碰撞，单向压线检查入射方向。多球数回到一颗时结束。场景从 graphics/ 和音频文件装配。仓库授权为 MIT。[固定版本](https://github.com/dbisdorf/professor-pinball/tree/07d050d519a5ca9881df6e28dd1d62c0d02234c5)
- **nipunbatra/pinball**。阅读 index.html 的碰撞、挡板表面速度和 buildDeck，以及 Swift 版 Physics.swift、GameEngine+Update.swift、Playfield.swift 和程序化绘制组织。小步长处理碰撞，静置接触与冲击使用不同的摩擦，台板底图单独生成。固定版本未找到明确的仓库许可证，本次仅记录实现思路。[固定版本](https://github.com/nipunbatra/pinball/tree/2ed01861bf68bf3eaecc12cb29949114a75e2a6c)
- **JotJunior/space-pinball**。阅读 src/config/table.ts、PhysicsEngine.ts、Flipper.ts、MissionManager.ts 和 SoundSynth.ts。物理命中事件驱动任务，接触冷却与碰撞分离，台面配置、渲染、精灵与合成音效各有入口。仓库授权为 MIT。[固定版本](https://github.com/JotJunior/space-pinball/tree/cd39a2fd9e1f8798d249798cd547eb87f296c061)
- **Pinhead**。阅读 core/playfield.tscn、flipper.tscn、FlipperBody.gd、SolenoidSpring.gd、Kicker.gd 和 spinner.gd。参考挡板的快速加力与回位、旋转累积触发计分，以及几何和灯罩材质的分工。仓库代码授权为 MIT。目录里的商业台面图片和 HDR 保持原处。[固定版本](https://github.com/GandalfDG/pinhead/tree/1640378bd03504e809887990ed94fc3bd4a99fde)
- **SpaceCadetPinball**。阅读 control.cpp 的任务、计分与多球状态、TFlagSpinner.cpp 的旋转计时、THole.cpp 的捕获与释放，以及 loader.cpp 的数据资源入口。仓库逆向实现注明 MIT，原版游戏资源及其权利另计。花园弹珠台只参考任务推进、洞穴和多球的玩法节奏。[固定版本](https://github.com/k4zmu2a/SpaceCadetPinball/tree/cb9b7b886244a27773f66b0b19fdc2998392565e)

本轮规则、坐标、绘图和 PCM 音色均在当前 Godot 工程中原创实现。以上参考项目的源码、素材、台面和运行环境均未引入。台面与音色在运行时生成，对现有素材登记无新增条目。

## 田园弹球重构参考

- Juicy Breakout 和演讲逐层展示入场缓动、撞击形变、短寿命碎片和音高变化。检查了原项目的 Zlib 许可、撞击粒子和 Godot 教学版的 MIT 许可与挡板脚本。田园弹球的形变只更新绘制节点，挡板宽度和位置由规则层直接计算。 [原项目](https://github.com/grapefrukt/juicy-breakout) · [演讲](https://www.youtube.com/watch?v=Fy0aCDmgnxg) · [Godot 教学版](https://github.com/shermy99/06-Juicy-Breakout)
- SparrowWorks 使用击点控制反弹、独立关卡资源和带图标的落下道具。参考其数据分工和玩法，使用本项目自己的圆扫掠算法和八列关卡数据。 [MIT 仓库](https://github.com/SparrowWorks/Brick-Breaker) · [反弹脚本](https://github.com/SparrowWorks/Brick-Breaker/blob/main/src/Game/Ball/ball.gd) · [关卡定义](https://github.com/SparrowWorks/Brick-Breaker/blob/main/data/Level/Level.gd)
- Una1n 的 Arkanoid 以不同布局为加宽、减速、连射和磁吸创造用途。查看了 GPL 项目的掉落权重和效果启用流程，田园弹球使用可并存的计时强化与关卡指定幸运掉落。 [源码](https://github.com/Una1n/Arkanoid) · [玩法页](https://unain.itch.io/arkanoid-clone)
- Rusty Breakout 的石砖与爆炸砖展示了耐久反馈和连锁对路径的作用。本项目独立设计砖阵，并让爆炸按照砖位和半径在同一规则步内结算。 [MIT 仓库](https://github.com/rajandiappan/rusty-breakout) · [机制说明](https://github.com/rajandiappan/rusty-breakout/blob/main/docs/gameplay-mechanics.md)

台面、砖块和道具在 Godot 中绘制，音效由 PCM 合成。本次重构只使用这些来源的设计思路，代码和素材均为本项目原创。
