# S5 游乐园与主线 UI 交接

## 页面与窗口

- 主线的「游乐园」按钮调用 `open_arcade_hub()`。大厅挂在同一个 1280×720 主画布上，通过 `enter()` 和 `leave()` 控制独立的显示、滚动与焦点。主战场保留 960×540 逻辑坐标。
- 活跃波次进入大厅前置为暂停，并清除时钟余量。战斗状态继续使用同一份模型，包括守卫、粮食、波次、来敌和待选改良。回主线后用既有「继续」动作恢复。打开的改良或结果弹层优先接收输入。若从对应阶段进入大厅，返回主线时重新显示原弹层。
- 大厅、旧主窗菜单、小院和桌宠分别使用 `hub`、`main_menu`、`garden` 和 `pet` 来源。来源只在当前会话里保存。场景内大厅开启由 `arcade_hub_open` 管理，`small_mode()` 继续负责当前窗口判定。
- 分数挑战和金币机台使用伙伴窗口。启动时沿用原有窗口定位、内容比例、尺寸记忆和焦点逻辑。退出时由既有活动接口处理本局，再按来源回大厅、主战场或原伴侣模式。卡包沿用主窗全屏界面，小院与桌宠从卡包返回原小游戏菜单。
- 退出大厅或关闭活动可重新选游戏。活动来源、卡包加载锁和既有结算防重共同覆盖连点、重复关闭及异步加载取消。保存结构仍使用 `camp.activity`、`camp.activity_result`、各游戏纪录与卡包待处理数据。主线来源启动活动时持久化模式仍是 `main`。重启可从主线大厅显式恢复已保存的活动。

## 注册新游戏

`s5_arcade_registry.gd` 提供 `entries()`、`categories()`、`game(id)`、`enabled()`、`cover()`、`statistics()` 和 `canvas_for()`。大厅和紧凑菜单读取同一批条目。现有条目覆盖接种子、泡泡龙、连珠小径、弹球消砖、花园弹珠台、萝卜空战、摇杆老虎机、跑灯水果机和萝卜卡包。桌宠陪伴玩具依旧由原菜单处理。

以下示例使用弹球消砖的实际设置，展开了注册默认值。

```gdscript
"play_ball": {
    "title": Arcade.NAMES.play_ball,
    "description": "用挡板反弹破砖。",
    "category": CHALLENGE,
    "order": 70,
    "cover": ["alias", "s5_camp_ball"],
    "levels": true,
    "resume": "checkpoint",
    "entry_fee": false,
    "economy": "score_reward",
    "handler": "launch_arcade_activity",
    "window": Vector2i(480, 400),
    "stats": ["score", "breakout_stage"],
    "unlock_after": "",
    "available": true,
}
```

- 名称和简介通过 Godot 翻译接口显示。封面支持既有别名、角色肖像和空战贴图。排序先按 `order`，再按 ID。`enabled()` 根据可用状态及 `unlock_after` 查询已通关记录。解锁关卡为空时即可进入。最高分能力从统计项派生。
- 新游戏先接入业务启动、已有窗口承载和对应的保存校验，再在注册表登记。分数活动可复用 `launch_arcade_activity(entry, stage, source)`。独立界面可在注册条目声明其他处理器，保留相同参数契约。注册后大厅按分类自动发现，无需修改主线 UI。
- 有真实持久化活动时才呈现「继续本局」。弹球消砖读取存档关卡检查点，萝卜空战恢复航线与装备入口，飞行画面内的实时敌机与弹幕由现有飞行模块在重新出发时生成。卡包可继续已购买未完成的开包。金币机台使用现有会话规则，注册条目没有续玩动作。
- `entry_fee` 表达开场门票。当前条目没有固定门票。机台通过原接口使用会话筹码，卡包通过原接口使用金币钱包。`economy` 用于描述类别。大厅读取现有钱包余额，开始和退出经过既有玩法层，金额、概率、倍率和结算幂等由业务层负责。

## DeepSeek 的 UI 修改边界

### 可改的表现与布局

- 在 `s5_main_view.gd` 调整 `build_global_navigation()` 的顶部导航。保留游乐园按钮与 `app.open_arcade_hub` 的绑定，保留 `ArcadeMenuButton` 节点名供聚焦和测试定位。
- 在同一文件调整 `build_battlefield()` 及地图、角色、演出绘制函数的表现。维护 `board_input()` 到现有布阵接口的事件路径、960×540 局部坐标转换、战场裁切、摆放命中和输入层次。
- 在 `build_sidebar()`、`build_farm()` 和 `build_battle_controls()` 调整右侧守卫／主田面板和底部控制栏。保留 `refresh()` 所使用的控件引用及按钮回调。需要挪动地图容器时同步验证绘制、拖放、设施与技能的坐标转换。
- 在 `s5_arcade_hub.gd` 修改大厅布局、分类、封面卡片、字号、样式和焦点顺序。保留 `enter()`、`leave()`、`refresh_header()`，以及 `back_requested`、`game_requested(id, stage)`、`easy_mode_requested` 信号。卡片从 Registry 读取封面和统计，保留 `Arcade_<id>` 命名。
- 如需同步紧凑菜单外观，可调整 `s5_menus.gd` 的 `build_arcade_cards()`、`game_card()`、分类与间距。小院／桌宠仍经这条路径，卡片需兼顾原小窗口和大字号。

### 业务接口由原实现持有

视觉任务禁止修改 `s5_app.gd` 的导航状态、暂停时钟、窗口模式、异步加载和焦点切换；`s5_companion_view.gd` 的游戏窗口退出及结算调度；`s5_model.gd`、`s5_companion.gd`、`s5_save_store.gd` 的战斗、活动和存档契约；以及经济目录、各游戏规则、机台概率、卡包价格、结算、关卡数据与场地坐标。封面视觉可替换已登记的资源引用。稳定 ID、处理器、续玩能力、可用性及窗口规格属于注册契约。

## 复验入口

```powershell
python -X utf8 tools/run_s5_runtime.py s5_arcade_hub_test --visible
python -X utf8 tools/run_s5_runtime.py s5_polish_test --visible
$godot = 'E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
powershell -NoProfile -File tools/check.ps1 -RequireGame -Godot $godot
python design/garden-guard/validate_plan.py
```

隔离测试使用临时档案。窗口验证以本机 Windows 宿主为准，原生 DPI 切换需在不同系统缩放的显示器上补测。
