# S5 1.3.2 桌宠窗口修复

针对“桌宠动一下就不动、右键无响应、左键无法拖动”的反馈，本次修复 Windows 原生窗口可见性与拖动输入。存档结构、战斗规则、美术和冻结审核基线保持原值。

## 复现与原因

- 原生右键打开菜单后，Godot 的 `Window.visible` 仍为 true，Windows 的 `IsWindowVisible(HWND)` 已为 false，Computer Use 也无法再选中该窗口。因此先前仅用 `push_input` 和内部 visible 检查会错误通过。
- 对照 Godot 4.7 Windows 官方实现：刷新置顶、无焦点等窗口样式时，borderless / no-focus 路径重建样式会丢失 `WS_VISIBLE`；重新设置 borderless 的路径则会调用 `SW_SHOWNOACTIVATE`。修复在必要的样式变更后恢复同一个原生窗口的显示，保留不抢键盘焦点的行为，并避免重复设置相同属性。
- 先前拖动仅在每帧轮询鼠标。真实 SendInput 快速拖动的按下、移动、松开可能集中在两帧之间，旧实现记录了按钮却没有移动窗口。现在同时直接处理鼠标移动事件。
- 原先随动画帧变化的原生接收区域，改为覆盖完整伙伴及轻微自主位移的稳定范围，菜单另外扩展接收范围，取消运行时逐帧读取纹理 alpha。角色脚部也纳入可点击范围。

官方实现依据：[Godot 4.7 Windows DisplayServer](https://github.com/godotengine/godot/blob/4.7/platform/windows/display_server_windows.cpp)。

## 验证与范围

- 使用玩家实际存档的隔离副本启动桌宠，原存档只读；通过 Computer Use 的 Windows SendInput 验证右键菜单、伙伴管理打开及关闭、小院和桌宠往返、快速拖动。
- 原生窗口持续运行超过 140 秒，采集 277 次状态、观察 19 个动作与帧组合；100 秒后再次真实拖动得到 25×20 像素位移，随后右键仍显示菜单。
- 新增桌宠回归测试 70 项全部通过，检查每种生活动画各帧的接收区域、同一帧内快速拖动、反复右键、模态管理窗口焦点切换、持续动画。关键节点直接调用 Windows `IsWindowVisible` 检查实际 HWND，避免再次只验证引擎内部状态。
- 另重跑反馈交互 36 项、原生视图 135 项、400 图 / 35 资源 / 191 动画 689 帧 / 34 WAV 的 Godot 加载检查及方案验证。具体断言与结果见发布包 `validation/`。
- 导出包需通过源码与 EXE/PCK 哈希绑定、新档及 S4 中途档独立启动、解压 ZIP 独立启动、CRC/SHA 与冻结旧包检查。

这是自动回归和代理原生交互检查，没有人工试玩；未宣称覆盖其他电脑、显卡和多显示器热插拔。

## 运行

完整解压 `builds/garden_guard_s5_fix2_windows.zip`，运行 `garden_guard_s5_fix2/GardenGuard.exe`，版本 1.3.2。EXE 与同目录 PCK 必须一起使用；S5 原版及 fix1 原发布包保留。
