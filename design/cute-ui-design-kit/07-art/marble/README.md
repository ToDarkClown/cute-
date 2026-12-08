# 连珠小径（play_marble）· v2 萌芽版美术

蜂蜜胡桃木机框、HUD 底板、横幅、危险光晕、3 套草地底图、轨道条、起点土洞、终点树洞、萝卜发射器、6 色珠子 + 固定高光层、3 个特殊珠标记、特效帧。图里没有任何文字和数字，文字全部由引擎画。

- `png/@1x`、`png/@2x`：49 张，同名。坐标都是 @1x 逻辑像素（窗口 480×400），用 @2x 文件时缩放 0.5 绘制。
- `manifest.json`：尺寸、anchor / pivot、放置坐标、九宫格 slice / pad / content、动画帧、图层顺序、HUD 文字框、主题对应。
- `sheet.png`：@2x 总览。
- 源：`src/games/marble.js`（SVG），`src/games/marble-export.html`（导出页，`#名字1,名字2` 只导出列出的）。导出：`node src/render.js elements src/games/marble-export.html 07-art/marble/png 1,2`（生成的 manifest.raw.json 不放在这里）。
- 合成稿：`04-screens/arcade/marble.html` / `marble.png`（第 1 关「青草小径」）。

## 资源表

| 编号 | 文件 | @1x 尺寸 | 锚点 / 放置（@1x） | 用途 · 取代的程序绘制 |
|---|---|---|---|---|
| MAR-UI-01 | cabinet_frame | 480×400 | (0,0)；窗口 FIELD (13,56,454,283) r12 全透明 | 机框：取代 draw_backdrop 的外框、头部栏、底部托盘、场地深色边和暗角线 |
| MAR-UI-02 | hud_plaque | 162×50（可见 158×44，pad 2,2,2,4） | 可见框 (16,5)；slice 16,16,34,16 | 名牌：标题 + 「第 X 关 · 地图名」（新增） |
| MAR-UI-02 | hud_notice、hud_notice_loud | 164×48（可见 160×44，pad 2） | (179,5)；slice 16 | 提示凹槽：取代 guide 的 label_plate；loud 用于 feedback / 警告 |
| MAR-UI-02 | hud_score | 124×50（可见 120×44，pad 2,2,2,4） | (344,5)；slice 34,16,16,16；金币杯中心 (360,27) | 计分窗（新增），金币杯是飞金币目标 |
| MAR-UI-03 | hud_progress | 90×33（可见 86×29，pad 2） | (228,342)；slice 12 | 底栏进度凹槽：取代 draw_level_chip 和状态文字里的「x/y 波 · 余 n」 |
| MAR-UI-03 | wave_pip_done、wave_pip_now、wave_pip_todo | 12×12 | 中心 (252 + 10.5·i − 5.25·(n−1), 356.5) | 波次圆点：已清空 / 当前 / 未到 |
| MAR-UI-03 | hud_count_icon | 18×12 | 中心 (283,356.5) | 剩余珠数图标（新增），数字在右侧 |
| MAR-UI-04 | banner_leaf、banner_wheat、banner_rose、banner_sky、banner_lilac | 260×56 | (110,98)；slice 46,0,46,0；文字基线 (240,130) | 横幅底板：draw_banner 原来只有字 |
| MAR-UI-05 | danger_glow | 454×283 | (13,56) | 场地边缘暖光：取代 draw_live 随 heat 变大的热光 |
| MAR-ART-01 | meadow_spring、meadow_moss、meadow_dusk | 454×283 不透明 | (13,56) | 春日草坪 / 苔藓林地 / 黄昏花坡：取代 draw_backdrop 的草地色带、光斑、阳光、暗角和 draw_meadow |
| MAR-ART-02 | track_strip | 128×48，横向无缝 | Line2D width 48 | 轨道：取代 draw_track |
| MAR-ART-03 | start_burrow | 52×52 | anchor (26,27) → point_at(0) − tangent·10 | 起点土洞：取代 draw_grotto |
| MAR-ART-04 | end_hole_0、end_hole_1 | 56×56 | anchor (28,25) → point_at(length) + tangent·6 | 终点树洞（平静 / 危险带眼睛）：取代 draw_hollow 和 draw_live 的树洞暗圈、热光、藤蔓 |
| MAR-ART-05 | launcher_base | 64×64 | pivot (32,30) → launcher() | 萝卜墩底座（带脸）：取代 draw_base |
| MAR-ART-05 | launcher_barrel | 52×76 | pivot (26,60)，枪口朝上为 0° | 炮管：取代 draw_barrel |
| MAR-ART-05 | launcher_muzzle | 52×76 | 与炮管同一变换 | 枪口圈：取代 draw_muzzle 的圈（闪光保留） |
| MAR-ART-05 | launcher_cup_back、launcher_cup_front | 52×28 | anchor (32,8) → cradle_point() | 下一颗的玻璃杯：取代 draw_cradle / draw_lip |
| MAR-ART-05 | launcher_next_tag | 36×16 | anchor (5,11) → cradle_point() + (28,0) | 「下一颗」纸签（新增） |
| MAR-ART-06 | marble_red、marble_blue、marble_green、marble_yellow、marble_purple、marble_orange | 32×32（球径 31） | anchor (16,16)，随 roll 旋转 | 珠面：取代 bead_surface / _bake / motif |
| MAR-ART-06 | marble_gloss | 32×32 | anchor (16,16)，不旋转 | 固定高光层：取代 gloss_texture |
| MAR-ART-07 | marble_bomb、marble_freeze、marble_retro | 32×32 叠加层 | anchor (16,16)，不旋转 | 特殊珠标记：取代 _bake / motif 的特殊分支 |
| MAR-ART-08 | fx_pop_0 … fx_pop_3 | 40×40 ×4 帧 | anchor (20,20)，24 fps | 消除闪光：取代 burst 的 flash + ring |
| MAR-ART-08 | fx_blast_0 … fx_blast_3 | 80×80 ×4 帧 | anchor (40,40)，20 fps | 爆裂冲击环：取代爆裂珠的 wave |
| MAR-ART-08 | fx_frost_0、fx_frost_1 | 48×48 ×2 帧 | anchor (24,24)，10 fps | 冰封雪花：取代 draw_freeze 的放射短线 |

## Godot 接入

**图层（下 → 上）**：meadow → draw_pond（保留）→ track_strip → start_burrow、end_hole → danger_glow → 珠子链 → 发射器 → 特效 / 连击字 / 横幅 → cabinet_frame → HUD 底板 → Label、按钮、工具栏、缩放手柄。

**机框与 HUD**
- cabinet_frame 用 TextureRect (0,0)，mouse_filter = IGNORE，放在 backdrop / live / bead_layer / rig / front 这几层之上、HUD 之下。draw_backdrop 里画 panel、草地色带、光斑、阳光和暗角的部分不再画（draw_pond 照旧调用）。
- HUD 底板用 NinePatchRect 或 StyleBoxTexture：texture_margin = slice，expand_margin = pad，content_margin = content。
- 新文字框：title (26,7,124,24) 19 px；status (26,30,124,16) 12 px，文本改为 `"第 %d 关 · %s" % [level, str(cfg.get("name", "小径"))]`；guide (185,9,148,36) 11 px 两行居中；score_label (378,8,78,24) 19 px 右对齐；detail (378,31,78,15) 12 px 右对齐；剩余数 Label (293,349,16,15) 12 px 粗体右对齐，值 = beads.size() + pending（≤ 2 位）。
- 波次：n = 波数，i < 当前波 − 1 或关卡完成 → done，i = 当前波 − 1 → now，其余 → todo。draw_level_chip 不再画。
- TARGET 改为 Vector2(360, 27)（金币杯中心）。
- 按钮「换珠 X」「发射 Enter」、底栏工具栏（最小化 318、音量 360、退出 402，y 342，高 29）和缩放手柄 GRIP (446,370,24,22) 位置都不变；机框在这些位置只有素面木板 / 凹槽。

**场地**：按 cfg.template 选底图——s_curve、wave → meadow_spring；moss_loop、spiral → meadow_moss；double_arc → meadow_dusk。生成关卡同样看模板。池塘 draw_pond 照旧画在底图之后。

**轨道**：Line2D，points = track.points，width = 48，texture = track_strip（@1x 或 @2x 平铺周期都是 128 px），texture_mode = TILE，texture_repeat = ENABLED，joint_mode = ROUND，两端 cap = NONE（被土洞和树洞盖住）。Line2D 挂在 backdrop 下（画在草地之后），所以土洞和树洞改到 live 层开头画（或用 Sprite2D 放在 Line2D 之后）。

**起点 / 终点**
- start_burrow 固定朝向、不旋转（光向保持左上），draw_texture 于 (point_at(0) − tangent_at(0)·10) − (26,27)。入场暖光（draw_live 的 entry 部分）保留。
- 树洞：heat = smoothstep(0.72, 1, danger)。先画 end_hole_0，再以 alpha = heat 叠 end_hole_1。draw_status 的危险进度弧可保留。
- danger_glow：modulate.a = heat × (0.75 + 0.25·pulse)，pulse = 0.5 + 0.5·sin(clock·2.1)。

**珠子**（链上的珠子和 draw_bead 共用）

```gdscript
# 纹理用 @2x（64 px，球径 62）；size 是代码原来的 31 / 31·swell / 31·(0.6+0.4·appear)
func draw_marble(canvas, at: Vector2, color: int, special: int, size: float, alpha: float, roll: float) -> void:
	var k := size / 62.0
	var mod := Color(1, 1, 1, alpha)
	canvas.draw_set_transform(at, roll, Vector2(k, k))      # 特殊珠和装填 / 下一颗 roll = 0
	canvas.draw_texture(SURFACE[color], Vector2(-32, -32), mod)
	canvas.draw_set_transform(at, 0.0, Vector2(k, k))
	if special > 0:
		canvas.draw_texture(SPECIAL[special - 1], Vector2(-32, -32), mod)
	canvas.draw_texture(GLOSS, Vector2(-32, -32), mod)
	canvas.draw_set_transform(Vector2.ZERO)
```

- 颜色顺序 = COLORS：0 red 圆环、1 blue 菱形、2 green 三叶、3 yellow 四角星、4 purple 月牙、5 orange 三点。SPECIAL：1 bomb、2 freeze、3 retro，叠在本色珠面上（保留颜色），SPECIAL_TINT 不再需要。
- 珠子影子（+1.2,+4.4，r ≈ 14，α 0.22）和装填珠的接触影保留程序绘制。

**发射器**：launcher_base（pivot 对 launcher()）→ cup_back → 下一颗（cradle_point() + (0,2)）→ cup_front → next_tag + 「下一颗」文字（基线 cradle_point() + (28,0)，9 px）→ launcher_barrel（pivot = launcher() − dir·recoil_offset()，rotation = dir.angle() + PI/2）→ 装填珠（pivot + dir·38）→ launcher_muzzle（同炮管变换）。下一颗比原代码提前到炮管之前画，极右瞄准时由炮口压住杯子。炮口闪光保留。

**横幅**：level、stage → banner_leaf；clear → banner_wheat；warn → banner_rose；freeze → banner_sky；retro → banner_lilac。NinePatchRect（左右 46，上下 0），宽 = max(260, 文字宽 + 100)，高 56，以 x = 240 居中，top = 98；文字照旧画在基线 (240,130)，底板与文字用同一个 alpha。

**特效**（白色，用 modulate 上色）：fx_pop 每颗被消的珠子一个，modulate = tint(color)；fx_blast 用于爆裂珠，modulate #ffe9a8（连击 wave 可继续程序画，或复用 fx_blast 调成 GOLD）；fx_frost 在冰封触发时于 (240,196) 以 2 倍播放，场地淡蓝罩色保留。粒子、金币、飞字、连击字、瞄准点、池塘涟漪保持程序绘制。

## 与需求的差异

- 珠子 30×30 → 32×32：代码按 31 px 画珠，球径做成 31。
- 轨道条 128×36 → 128×48：代码轨道约 47 px 宽。
- 炮管 56×64 → 52×76，pivot (26,60)：装填位在 pivot 上方 38 px，枪口圈半径 19.4，上方要留 60 px；枪口圈单独为 launcher_muzzle（与代码一样画在装填珠之后）。
- 透明杯拆成 cup_back / cup_front，另加 launcher_next_tag。
- 特殊珠做成叠加标记，不是整颗珠：特殊珠保留自身颜色、按颜色消除。
- 起点土洞固定朝向（原 grotto 也不旋转）。
- 本游戏工具栏在底栏右侧，所以顶部是名牌 + 提示凹槽 + 计分窗；波次和剩余数移到底栏 hud_progress（发射 Enter 与工具栏之间）。新增 hud_notice_loud、wave_pip_*、hud_count_icon。
- 横幅按 banner_kind 出 5 色。
- 绿色珠符号用三叶草（代码 motif 是倒三角）。
- 飞金币目标 TARGET (341,24) → (360,27)。
