# 萝卜空战设计参考与素材来源

实际引用、改写、移植或集成的第三方项目文件为 **0**。下列仓库用于考察结构和玩法。它们的 LICENSE 未纳入运行库。共享的 Noto CJK 仍使用游戏已有的 OFL 全文与署名。

- **BulletUpHell**，Dark Peace，Demo-V4.4，`750d816c3b86655e53ea12d711333f9a8fb69e9b`。根许可证为 MIT。评估了模式发射、自定义弹道、追踪示例、Godot 4 编辑器入口和发射器。独立 Godot 4.7.2 工程可启动弹道示例，540 次逻辑帧采样的第 95 百分位是 0.67 毫秒，子弹池峰值 41。Godot 报告旧版属性列表接口和退出时残留 RID。此样本的负载与渲染条件不同于空战实机压力测试。采用项目内的限量池和自绘弹道以适配现有窗口和碰撞边界。 [源码](https://github.com/Dark-Peace/BulletUpHell/tree/750d816c3b86655e53ea12d711333f9a8fb69e9b) · [MIT](https://github.com/Dark-Peace/BulletUpHell/blob/750d816c3b86655e53ea12d711333f9a8fb69e9b/LICENSE.md)
- **Space Shooter**，M4rdine，`e97e3db57448450bc3418341d4b77fce1aca2354`。README 声明源码采用 MIT，审阅的版本未找到根 LICENSE。Kenney 等素材另有许可。参考角色成长和敌机职责，采用六档主炮、可并行副武器及逐步解锁。 [README](https://github.com/M4rdine/space-shooter-godot-game/blob/e97e3db57448450bc3418341d4b77fce1aca2354/README.md)
- **MiniShooter-Godot**，orimizu，`ded99d0fe39f1e581da6aef57a22659d2fdd650d`。审阅版本未发现独立根许可证。参考阶段表和血线触发的节奏。 [README](https://github.com/orimizu/MiniShooter-Godot/blob/ded99d0fe39f1e581da6aef57a22659d2fdd650d/README.md)
- **Star Raider**，hupingin，`534b32c5b06e80af8136057245cddaa35fbd5b8a`。README 声明 MIT。参考数据配置中的敌机池和波次表，采用原创 GDScript 配置和种子生成规则。 [README](https://github.com/hupingin/fight/blob/534b32c5b06e80af8136057245cddaa35fbd5b8a/README.md) · [波次样例](https://github.com/hupingin/fight/blob/534b32c5b06e80af8136057245cddaa35fbd5b8a/data/levels/level_01.json)
- **Pew Pew Pew: Danger Zone!**，Gina Häußge，`930ab15d2097cd32b55b8e7588b675cf57261b8d`。源码采用 MIT，音乐、字体、插件具有单独来源。参考按键触发炸弹和拾取强化的体验。 [MIT](https://github.com/foosel/pew-pew-pew-danger-zone/blob/930ab15d2097cd32b55b8e7588b675cf57261b8d/LICENSE.txt) · [音乐许可](https://github.com/foosel/pew-pew-pew-danger-zone/blob/930ab15d2097cd32b55b8e7588b675cf57261b8d/assets/music/LICENSE.txt)

原创美术母版、派生文件的 SHA-256 和画布信息见 `tools/policy_garden_guard_s5_sky.json`。独立来源随源码保存在 `research/garden-guard/sky/`，实际运行贴图保存在 Godot 的 `garden_guard_s5_sky` 资源目录。
