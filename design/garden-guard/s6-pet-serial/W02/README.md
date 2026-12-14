# W02 · 可见窗口边界的只读可行性

2026-12-14，Win10，b5cbafce 加 P01–P12、T01–T15c、W01。**部分通过，仅验证受控自有窗口；不能据此打开真实桌面感知。** 两次隔离样本都能取到稳定的物理边界，但当前桥没有提供可信的可用目标、遮挡完整性和时效信息。W03 可先接纯测试快照，不应把自有合成窗测试外推为任意应用都可靠。

## 1. 既有能力与缺口

以下只读项目源码，没有启动正式应用、老板键或打字捕获器。[源文件指纹和原始记录索引](audit.json)

|已有入口|实际提供|为什么不能直接当候选|
|---|---|---|
|`game/scripts/garden_guard/s6_desktop_space.gd`|本地与桌面坐标互换、按点找显示器、工作区与窗口约束。找不到点所在屏时退主屏，工作区不可用时返回空矩形|不提供其他窗口。跨屏、拔屏、退回主屏或转换不可信时应放弃目标，不能把旧脚点夹到另一屏|
|`s5_app.gd:1563–1624,2491–2499`|原有覆盖窗约每 0.75 秒检查工作区；全屏隐藏有开关和样本确认；按覆盖窗所在屏订阅|这是覆盖窗维护与特定全屏隐藏，不是窗口候选协议。不能让环境动作依赖用户是否开启全屏隐藏|
|`s5_boss_key.gd:52–69,103–145,195–223`|Windows 辅助程序尝试按显示器感知 DPI，开启订阅后约每 450 ms 检查前台全屏；返回 F/N 单字节，另有热键、移动状态|某些接口失败和最大化也返回否。没有几何、来源、遮挡、代次或有效期；N 不等于安全。未改它的用途、管道或原有权限|
|`s5_typing_input.gd`、`tools/native/typing_capture.c`、`game/native/windows/typing_capture.gdextension`|Windows x86_64 打字输入与消息窗，独立启停|不能借此读取窗口环境，更不能为陪伴开启打字输入|

本卡不加载这些桥，不提权、不改 DLL、公共脚本、设置或存档。[EnumWindows](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-enumwindows)在 Windows 8 以后有桌面应用顶层窗的范围限制，不能推导所有可见表面。这次没有调用枚举或查询前台窗口，没有读取用户窗口、标题、文件、正文、进程、键鼠、剪贴板或屏幕像素。

## 2. 只查自建空白窗口

[离线规则](policy.py)和[原生夹具](lab.py)分开。在独立线程创建临时、随机命名、不切换到前台的 Win32 测试桌面。只向本线程新建且仍在自有表内的空白窗口读取属性。创建、变化与销毁仅针对这些测试窗，不操作其他程序、不发模拟输入。隔离桌面或 DPI 策略不可用即停止，不回退到用户桌面。这个桌面对象与用户桌面切换器中的虚拟桌面不是同一种测试。[CreateDesktopW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-createdesktopw) · [SetThreadDesktop](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setthreaddesktop)

每轮新建并销毁 14 个自有窗口，关闭测试桌面成功。显隐用非激活方式，移动带 NOACTIVATE；仅以 [GetActiveWindow](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getactivewindow) 和 [GetFocus](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getfocus) 检查本线程消息队列，38 次均无激活/焦点。没有读取或比较用户前台应用，因此不声称证明了真实应用焦点不变。[SetWindowPos](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowpos)

[第一轮](round1.json) · [第二轮](round2.json) · [合成边界条件](synthetic.json)

|检查|两轮结果|上线时的保守取舍|
|---|---|---|
|静止、变化、关闭|初读等待，476 ms 后连续两次一致才稳定。移到 (339,127,840,509) 后首次再读为 changed。销毁后先删自有令牌，旧请求为 gone|不追随拖动或沿用旧站位。代次、类型、矩形、工作区、DPI、遮挡集合任一变化即弃用。不能靠单次 [IsWindow](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-iswindow) 防止句柄复用|
|自身、家具、菜单|由夹具已知角色在读取边界前排除；不需要进程或标题识别|真实实现必须完整掌握自有窗口集合；自身也可能挡住别的目标。归属不明或遮挡几何不足则跳过|
|隐藏、最小化、最大化|分别返回 hidden、minimized、maximized|[IsWindowVisible](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-iswindowvisible) 只说明样式，不代表没被盖住；同时查 [IsIconic](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-isiconic)、[IsZoomed](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-iszoomed) 和 [DWM 遮蔽状态](https://learn.microsoft.com/en-us/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute)。任一不确定则放弃|
|遮挡、屏外、全屏|两个真实自有窗口相交时拒绝。把真实空窗放到测试坐标，分别对虚拟 1280×800 屏与 1280×752 工作区验证超出、跨边界、铺满，全部拒绝|未知上下层、透明或异形窗不猜。候选矩形有任意重叠就不采纳，宁可错过。测试屏不是实测显示器边界，也不是全屏视频|
|重复与丢失|纯模拟 48 个筛选样例。同令牌同内容合并；同令牌冲突、超过 64 个条目、集合不全、全屏状态未知均拒绝|不能只取前 64 个并宣称无遮挡。不同令牌占同一矩形也视为遮挡。不用窗口名或进程信息拼身份|
|工作区、桌面代次、权限|纯模拟 17 类失效，包括任务栏调整、换桌面、DPI 改变、遮挡、消失及非活动模式；连续 39 次移动未变稳定|切换时先清空，重新稳定才可用。真实虚拟桌面归属可另核 [IsWindowOnCurrentVirtualDesktop](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nf-shobjidl_core-ivirtualdesktopmanager-iswindowoncurrentvirtualdesktop)，这里未连接；失败或归属不明即不使用|

### DPI 对照

本机空窗 [GetDpiForWindow](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getdpiforwindow) 返回 192。线程在 PMv2 下，空白无边框窗的 DWM 扩展边界和 GetWindowRect 均为 (325,116,826,498)。只将**测试读取线程**临时改为不感知 DPI，GetWindowRect 变成 (163,58,414,249)，DWM 仍是原物理矩形；夹具拒绝混用，恢复后原坐标一致。两轮均恢复线程上下文。另有 96/120/144/192 × 正负原点 8 个纯坐标样例，不代表四台设备。

[GetWindowRect](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getwindowrect) 可能被 DPI 虚拟化并包含不可见缩放边。应在确定的物理坐标系读取 [DwmGetWindowAttribute](https://learn.microsoft.com/en-us/windows/win32/api/dwmapi/nf-dwmapi-dwmgetwindowattribute) 的 EXTENDED_FRAME_BOUNDS，不对它再乘显示倍率。原始矩形与扩展边界相等仅是本次无边框夹具的对照条件，**不是**普通有边框窗的通用判断。接口失败、未知 DPI 或与 Godot 工作区无法可靠换算时，没有拿原始矩形顶替的分支。[线程 DPI 上下文](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setthreaddpiawarenesscontext)

## 3. 延迟、成本与降级

每轮 64 次单窗、32 次八窗小批。下表是 Python/ctypes 读取已知自有空窗并做筛选的一次墙钟时长，单位微秒，非每帧成本，不含发现、外部应用响应、跨线程通信、路径或渲染。

|轮次|单窗 p50 / p95 / 最大|八窗 p50 / p95 / 最大|
|---|---:|---:|
|1|6.7 / 18.3 / 18.9|57.8 / 122 / 123.4|
|2|31.8 / 395 / 619.6|60.6 / 133.5 / 225|

小样本抖动大，不能据此承诺真实应用速度。450 ms 是试验采样间隔，750 ms 是试验过期阈值，不是已经上线的保证。两帧确认会增加至少一次采样间隔；异步变化在下一次采样前仍可能发生。重复包不能续期，过期、倒序时间、缺失或非工作态均清空。若无法在行动前复核、行动中及时取消，保持关闭；不在每个游戏帧调用系统探测。

|场景|后续可接受条件|未满足时|
|---|---|---|
|本机受控空窗|已知归属、物理边界、完整输入、连续一致、无遮挡|仅输出几何证据|
|真实 Win10/11 桌面应用|须先确认独立只读接口、授权与关闭入口，准确排除全部自有窗口，证明可见性与集合完整性|默认不启用；普通陪伴照常|
|混合 DPI、跨屏、虚拟桌面、托盘、显示器拔插|工作区和候选同屏同坐标，时效与桌面代次可靠，真实焦点/命中已验|全部失效，不借用主屏坐标|
|无 DWM、无可验证边界、受限环境、其他平台|没有本机证据|跳过，不提权、不降级为屏幕识别|

## 4. 交给 W03 的最小契约

仅考虑明确允许、可见、自由陪伴、当前需要候选且无玩家操作的场合；隐藏、专注、安静、休息、锁定、减动、打字、拖动、菜单和无请求都应先停用。**本卡没有生产入口。** 纯测试可把本次已知矩形从 (L,T,R,B) 转成 W01 的 (x,y,R-L,B-T)，只交当前工作区、临时代次、本轮令牌和边界。必须再按完整透明画布预留、侧边安全站位、实际可达路线及玩家意图优先级复核。W01 返回上/下沿不能直接当侧面动作。移动、失效、离屏或关闭时撤销，不跟着窗口甩动。W03 只验证走到侧边看看，不做图标。正常运行若没有可信数据源则返回空集；不接入真实窗口枚举，不偷用已有桥。

## 5. 复测与保留失败

从项目根运行以下命令，每次新建独立测试目录，原生两轮串行。无 Godot 运行或真实存档读写。仅需离线规则时，把 --private 换成 --synthetic。若私有测试桌面不可用，退出 3，禁止改接交互桌面。

```powershell
python -B -X utf8 design/garden-guard/s6-pet-serial/W02/run.py --private --test-user
python -B -X utf8 design/garden-guard/s6-pet-serial/W02/run.py --private --test-user
# GARDEN_GUARD_REPORT_DIR 指向另一全新目录后执行
python -B -X utf8 design/garden-guard/validate_plan.py
```

[入口](run.py) · [记录与散列](audit.json)。初次 14 窗均销毁，但 CloseDesktop 返回失败，进程退出 1；没有当作通过。改为先销毁自有窗、恢复工作线程原桌面关联，再释放测试桌面；下一次已释放成功，但测试统计漏引入 math，退出 1。修正后两轮均退出 0，所有自有窗销毁、线程关联和 DPI 恢复、桌面释放均通过。[CloseDesktop 使用限制](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-closedesktop)

本次只写工程外调查文件，未重跑全工程门禁；[上一卡 W01 记录](../W01/audit.json)仍是两个旧推车 SVG 与三份历史数据偏差，不能当本卡全检通过。未测真实应用、系统虚拟桌面、真实全屏、多台显示器、焦点保持与原生穿透、真实场景开销或发行包。下一项 W03 只在可撤销的隔离测试场景验证侧边动作。
