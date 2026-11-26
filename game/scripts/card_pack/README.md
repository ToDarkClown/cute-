# 开包 / 翻卡 / 全息卡牌模块

独立可迁移的拆卡包演出模块。只负责"演"传入的结果，不抽卡、不扣费、不结算奖励。

## 运行

```bash
godot --path game res://scenes/card_pack/card_pack_demo.tscn
```

演示自带金币与卡池，不读写存档。调试参数：

| 参数 | 作用 |
|---|---|
| `--shot` | 自动走完一遍并截图到 `user://cardpack_shots/`，Windows 上为 `%APPDATA%/GardenGuardS1/cardpack_shots/` |
| `--stress` | 连续开 20 包，打印帧率、节点数、静态内存 |
| `--click` | 用真实输入事件逐张点击，验证 5 张都能翻开 |

## 文件

```
game/scripts/card_pack/
├── card_data.gd            卡牌数据（星级 1-5、演出档映射、星级配色）
├── pack_payload.gd         开包输入（结果 + 展示用 meta）
├── card_view.gd            单卡：SubViewport 透视 + 内层 foil
├── tearable_pack.gd        可撕卡包：双片 Polygon2D 共享 UV
├── card_pack_opening.gd    演出状态机
├── rarity_reveal.gd        四档稀有度演出
├── result_panel.gd         结果页
├── card_demo.gd            演示入口（卡包货架 + 调试按钮）
├── card_preview.gd         单卡调试预览
└── shaders/
    ├── perspective.gdshader        外层透视（flip_deg / tilt_deg）
    └── holographic_foil.gdshader   内层镭射（README §材质）
game/scenes/card_pack/
├── card_pack_demo.tscn     完整演示
└── demo.tscn               单卡预览
```

## 接入方式

```gdscript
const OpeningScript = preload("res://scripts/card_pack/card_pack_opening.gd")
const PayloadScript = preload("res://scripts/card_pack/pack_payload.gd")
const CardDataScript = preload("res://scripts/card_pack/card_data.gd")

var opening = OpeningScript.new()
add_child(opening)                       # 建议挂全屏层
opening.opening_finished.connect(_on_finished)
opening.opening_closed.connect(_on_closed)

var payload = PayloadScript.new()
payload.pack_id = &"pack_20261122_01"    # 同一次开包只 emit 一次 finished
payload.pack_style = "normal"            # 只影响标题，不影响概率
for entry in rolled:
	var card = CardDataScript.new()
	card.card_id = StringName(entry.id)
	card.display_name = entry.name
	card.star = entry.star               # 1..5，决定卡框与演出档
	card.kind = entry.kind               # "guard" / "monster"
	card.role_text = entry.role
	card.front_texture = art.portrait(entry.art)
	payload.cards.append(card)
payload.meta = {"coin_total": 71, "new_ids": [...], "title": "豪华卡包 · 5 张"}

opening.open_pack(payload)               # 空闲时返回 true；忙时返回 false 并保持原结果
```

模块不重新随机：`cards` 的顺序与内容原样呈现，结果页顺序也不随翻卡顺序变化。

正式入口位于「小游戏 → 金币机台 → 萝卜卡包」。主窗演出和小窗机台之间切换时保留原来的游戏模式。点选卡包时保存扣费、图鉴和待翻卡包，全部翻开后再存入五张卡按星级计算的金币。中途退出后重新进入机台可继续打开原卡包。结果页的「返回选包」只打开货架。图鉴从成就页进入，用来查看收藏进度。

## 星级与演出

| 星级 | 卡框 | 演出档 | 时长 |
|---|---|---|---|
| 1-2 | 白 / 绿 | NORMAL | 轻微冲击波 |
| 3 | 蓝 | RARE | 双环扬起 |
| 4 | 紫 | SR | 紫色光束和短暂拉近 |
| 5 | 金 | SSR | 金光蓄力、爆发和收束 |

改配色：`card_data.gd` 的 `STAR_COLORS`；改档位映射：`REVEAL_TIERS`。
改全息强度：`card_view.gd` 的 `FOIL_PRESETS`（四档，索引 = 演出档）。

## 材质分层（关键约束）

```
CardView (Control)
├ Glow (Panel)                      外发光，只在正对时显示
└ SubViewportContainer             perspective.gdshader ← 外层，只管几何
  └ SubViewport
    └ Canvas
      ├ BackFace (Control)         卡背
      └ FrontFace (Control)
        ├ Base (Panel)             底色 + 星级色边框
        ├ Art (TextureRect)        立绘
        ├ Foil (ColorRect)         holographic_foil.gdshader ← 内层，只管镭射
        └ Frame / Labels
```

两层不能合并到同一个 CanvasItem。每张卡各自 `new()` 一个 ShaderMaterial，参数互不影响。

`SubViewportContainer.stretch = true` 会把 SubViewport 的 size 强制同步成容器尺寸，所以容器按 `CARD_SIZE * 2` 建、再用 `scale = 0.5` 缩回，才能拿到 2 倍超采样。

## 替换卡图

`CardView` 只用 `Texture2D`，来源随意。项目内直接用 `ArtLibrary.portrait(id)`：它会按角色返回专属立绘或 idle 动画首帧，不需要额外切图。

`foil_mask` 可选：留空时用程序化遮罩（中央插画区 + 边框）。给了灰度图就按 `r` 通道取全息区域。

## 已知限制

- 触屏依赖 Godot 默认的 `emulate_mouse_from_touch`，多点只认首个触点。
- 卡片翻到 90° 附近会变成一条窄线（物理正确），持续约 0.1 秒。
- 透视是顶点位移 + UV 线性插值，卡面文字靠近边缘会有轻微剪切，文字建议居中排。
- 粒子用 Tween 驱动的精灵实现，`CPUParticles2D` 在本工程兼容渲染器 + 一次性触发的组合下没有稳定出图。
- Demo 与正式入口共用卡池、售价、权重和星级金币金额。截图模式额外固定一张五星，用来稳定拍到传说演出。
