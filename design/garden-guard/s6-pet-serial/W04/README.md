# W04 · 能否安全取得桌面图标矩形？

2026-12-14，Win10，b5cbafce 加 P01–P12、T01–T15c、W01–W03。**部分通过：自建列表可以读到完整矩形，真实桌面图标继续不可用。** 即使列表报告“可见”，另一扇窗也能把它整个挡住。没有可靠的桌面露出、图标显示和遮挡证明时，不应读取或使用候选，更不能从网格间距推算。

## 1. 支持范围与取舍

|证据|可得到什么|不能据此做什么|
|---|---|---|
|微软 [IFolderView::GetItemPosition](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nf-shobjidl_core-ifolderview-getitemposition)|需先有项目标识，结果是左上角点|不是整项矩形，不含标签边界或遮挡。未访问 Shell 项目|
|微软 [GetCurrentFolderFlags](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nf-shobjidl_core-ifolderview2-getcurrentfolderflags) 与 [FWF_NOICONS](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/ne-shobjidl_core-folderflags)|视图标志可表达图标不显示|没有该标志也不能证明当前用户桌面露出，更不能证明单个图标可见|
|微软 [UI Automation 元素属性](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-automation-element-propids) 与 [忽略不支持属性的默认值](https://learn.microsoft.com/en-us/windows/win32/api/uiautomationclient/nf-uiautomationclient-iuiautomationelement-getcurrentpropertyvalueex)|BoundingRectangle 是物理屏幕范围；IsOffscreen 能反映列表滚出或折叠，但不反映其他窗口遮挡|矩形不等于可点击，缺属性或来源不明要拒绝。没有查询用户的 UIA 树|
|微软 [LVM_GETITEMRECT](https://learn.microsoft.com/en-us/windows/win32/controls/lvm-getitemrect)、[ClientToScreen](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-clienttoscreen) 与 [IsWindowVisible](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-iswindowvisible)|在自有列表中，分别取整项和图标区域，两角转到屏幕坐标；可见样式不排除完全遮挡|本卡仅限同一线程创建的列表。[SendMessageW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendmessagew) 对这类自定义消息不提供自动跨进程数据封送，不对 Explorer 发送消息|

本地只读核查 `game/scripts/garden_guard` 同层 174 个 GD 和 `tools/native` 1 个 C 文件，在 [检索词与散列](audit.json) 范围内没有找到现成图标几何入口。这不是对所有平台的结论。`s6_desktop_space.gd` 只处理工作区和坐标；[W02](../W02/README.md) 已说明旧桥没有完整遮挡数据。未修改游戏、公共桥、存档或用户设置。

## 2. 自有隔离列表验证

[入口](run.py) 复用 W02 的自有窗口工具，在新建、未切换到前台的 Win32 桌面创建宿主和无文字列表，放入 12 个空白图像槽位的列表项，位置由控件自身排布。仅初始化用本进程自有数据；探测不移动、不排序、不点击、不取文字、不读像素。遮挡、隐藏、销毁均只操作专用夹具，不枚举其他窗口，不切换用户桌面。每轮均恢复线程 DPI 和桌面关联并释放桌面，4 个顶层测试窗、1 个子列表和空白图像列表均释放，自有线程 22 次焦点检查无激活。**这不是用户桌面或系统图标实测。**

两轮 PMv2 下均为 192 DPI。第一项整框 (159,101) 至 (285,179)，图标区域仅至 y=145；即使空白项目也相差 34 像素，必须保护整框。两轮 12 个矩形一致，前后无位移。首次采样先不提供候选，476 ms 后同一份几何才有效。自有遮挡窗只盖一角或整个列表时，原列表的可见样式仍为真，但测试拒绝了两种情况，读取项目次数均为零。子列表隐藏、父面隐藏、列表销毁也没有取项目；重新显示须重新确认。

|每轮 48 次，单位 μs|未遮挡 12 项 p50 / p95 / 最大|已遮挡 p50 / p95 / 最大|
|---|---:|---:|
|[第一轮](round1.json)|148.3 / 190.1 / 491.4|10.9 / 13.3 / 35.0|
|[第二轮](round2.json)|150.9 / 670.5 / 958.7|29.6 / 45.5 / 111.2|

这是同线程空白控件加 Python 过滤的短采样，未计入建窗、稳定等待或跨应用开销，不是正式性能承诺。48 次紧循环只用于隔离测量，不是刷新频率。另有 [46 种拒绝和失效对照](synthetic.json)，含负原点、遮挡证明丢失、未授权、权限错误、超时、半截、重复、错位、换屏、过期和时间倒退；两轮逐字节相同。权限错误、超时及桌面变化是受控输入，不是人为制造系统权限故障。没有把拒绝样本算作可用候选。

## 3. 给 W05 的边界

- 只用 [虚拟项目矩形](fixture.json) 或新建的同等自有测试面。记录中没有有效许可、当前时间或可复用的系统标识，不能作为实时快照直接注入。仅隔离测试可以用它重新生成带本轮版本、时刻和短期编号的受控输入。不得把测试序号当作跨帧 Shell 身份。
- 只有在陪伴、明确允许、确有需求、桌面露出且覆盖信息完整时才允许低频采样；隐藏、专注、打字、权限不明、缩放或屏幕身份不确定即清空。两次一致读数至少间隔 450 ms，超过 750 ms 未续即失效；几何变化、删除、遮挡或鼠标接近应主动撤销，不能等下一次定时查询。这里的阈值仅为夹具约定。
- 用 [W01 站位](../W01/rectangles.gd) 对全部整项边界和其他障碍验算。要让透明画布和整个移动路径都避开目标，不能只判脚点。虚拟命中只能证明几何，不代表原图标能单击、双击、框选或拖动。正式入口仍应走普通漫游。
- 未测：Explorer、实际系统图标隐藏、真实桌面操作与穿透、前台应用焦点、全屏、混合 DPI、跨屏拔插、真实权限和开销。未接 W05 行为。继承 [W03 正式检查记录](../W03/audit.json) 中两张旧推车 SVG 和三份历史数据差异，未重跑全工程门禁。

项目根目录逐次执行，等待上次退出，隔离桌面不可用时直接退出，不回落到用户桌面。两轮均退出 0。

```powershell
python -B -X utf8 design/garden-guard/s6-pet-serial/W04/run.py --private --test-user
python -B -X utf8 design/garden-guard/s6-pet-serial/W04/run.py --private --test-user
```
