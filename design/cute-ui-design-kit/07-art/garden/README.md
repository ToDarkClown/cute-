# 萝卜小院 · 场景美术（萌芽版 v2）

挂机小院窗口（480×300 逻辑像素）的整套场景图与 HUD 皮肤。风格与套件 v2 一致：暖棕描边 #5b3d27、奶油色内高光、左上来光、柔和粉彩。图里没有任何文字；标题、胶囊文字仍由引擎 Label 绘制。

- `png/@1x`、`png/@2x`：38 张；UI 皮肤另有 `png/@3x`（9 张）
- `manifest.json`：每张图的尺寸、放置坐标、脚点、九宫格边距、对应别名与替换对象（坐标、边距都是 @1x）
- `sheet.png`：总览图
- 效果图：`04-screens/garden/island.png`（草地）、`island-wetland.png`、`island-wheat.png`

## 资源一览

| 文件 | @1x 尺寸 | 放置 | 说明 |
|---|---|---|---|
| `island_base_meadow` / `_wetland` / `_wheat` | 480×300 | (0,0) | 整岛底图：投影、土坡、草顶、草地斑块、小路、六块踏脚石、轮廓与顶缘高光。轮廓与 `smooth_outline()`、`_offset_outline()` 完全重合，岛外透明 |
| `island_path` | 480×300 | (0,0) | 只有小路（路肩、路面、踏脚石），保留旧草地网格时叠加用 |
| `sign` / `sign_hover` | 110×122 | (14,10) | 告示牌整图：木板、两根木桩、三个挂护符的小铜环、花钉、萝卜小伙伴。图内 label 框 (21,8,72,25)，铜环 (19.2,40) (48.2,40) (77.2,40) |
| `plot_bed` | 112×56 | `PLOT_SLOTS[i].position` | 田地（`scene_plot` 默认皮肤）：木框高床、松土、三条软垄沟（y=23.5/30.2/37），作物脚点 (56,37) |
| `plot_ripe_glow` | 112×56 | 同上 | 成熟时的暖黄光晕，叠在田地上、作物下 |
| `plot_hover` | 112×56 | 同上 | 悬停描边 |
| `pet_cushion` | 92×44 | (346,202) | 伙伴坐垫：方形蓬松坐垫、四角流苏、簇绒扣。奶白中性色，由 `THEME_SCENERY[5]` 的 modulate 着色；伙伴脚点在图内 (46,36) |
| 19 个道具 | 见下表 | 脚点 = 图片底边中点 | 与现有 `s5_scene_*` 同名 |
| `chip_garden_*` / `chip_visitor_*` | 可见 64×25（图 70×33） | 九宫格 | 田地胶囊（嫩芽标签）/ 访客胶囊（爱心标签），normal / hover / pressed |
| `btn_round_garden_*` | 可见 34×34（图 40×42） | 整张 | 小院圆钮，normal / hover / pressed |

### 道具

道具不带投影，接触阴影继续由代码画。高度 = 宽 × 图片宽高比，所以只换图即可。

| 道具 | 尺寸 | 用处（脚点 · 宽） |
|---|---|---|
| `tree_fruit` `tree_round` `tree_old` | 112×112 | (358,135) · 112 |
| `tree_tall` | 103×112 | (358,135) · 103 |
| `bush_round` | 52×40 | (22,256) · 52 |
| `bush_flower` `bush_dark` | 46×36 | (318,258) · 46 |
| `fern` | 40×32 | (338,270) · 40，翻转 |
| `prop_fence` `prop_stump` `prop_haystack` `prop_boulder` `prop_barrel` | 58×44 / 40 / 46 / 40 / 48 | (414,190) · 58 |
| `prop_bucket` `prop_crate` `prop_branch` | 34×30 / 28 / 20 | (300,150) · 34（`THEME_SCENERY[4]`，也可能是石子或草垛）；水桶另在 (36,186) · 26 |
| `prop_stones` | 30×20 | (106,98) · 30；(330,232) · 24 翻转 |
| `flower_patch` | 38×26 | (250,268) · 38；(74,266) · 32 翻转 |
| `grass_tuft` | 26×18 | 岸边 15 处 · 14–26 |

## 放进 Godot

**1. 整岛底图（`s6_garden_scene.gd` 的 `_draw()`）**
- 去掉：`shadow_mesh`、`soil_mesh`、`grass_mesh` 三个 `draw_mesh`，`patches` 循环，路肩 `draw_polyline(path_centers…)`，`path_mesh`，`_draw_path_stones()`，轮廓 `draw_polyline(island_points…)` 和顶缘 crest 高光。
- 换成一次：`draw_texture_rect(art.texture("s6_garden_island_" + ground), Rect2(0, 0, 480, 300), false)`，`ground = theme_settings[0]`（默认 meadow）。
- 接触阴影循环保留，放在底图之后。
- 底图不是平铺纹理，不能顶替现有 `s5_scene_base_*`（那是草地网格的纹理），请注册新别名。只想换小路时用 `island_path`（`s6_garden_path`）。

**2. 告示牌（`draw_sign()`）**
- 换成：`holder.draw_texture_rect(art.texture("s6_garden_sign_hover" if sign_hovered else "s6_garden_sign"), Rect2(14, 10, 110, 122), false)`。
- 木桩、桩脚草丛、铜环、木纹都已画在图里；`theme_settings[6]` 的木色不再使用。
- 标题 Label 位置不变 (35,18)、72×25，字号 16/18 都放得下；三枚护符照旧挂在 (24 + i×29, 50)，正好对着铜环。
- 主题小三角旗（`theme_accent`）会压在右桩和第三枚护符上，建议去掉或另找位置。

**3. 田地（`s6_plot_bed.gd`）**
- `plot_bed` 作为 `scene_plot` 的默认图（替换 `field_default.svg`），`paint()` 照旧整格绘制。
- 空田垄线（`paint_furrows`）与图中垄沟重合，留着或删掉都可以。
- 成熟时在田地图之后叠 `plot_ripe_glow`（`s6_garden_plot_ripe`）；悬停时叠 `plot_hover`（`s6_garden_plot_hover`，可代替代码里的黄色椭圆）。

**4. 伙伴坐垫**：同名替换 `s5_pet_cushion`，尺寸就是 `REST_MAT.size`。若这张图别处也在用，可另注册新别名。

**5. 道具**：直接覆盖 `res://assets/garden_guard_s5_scene/<名字>.png`（别名 `s5_scene_<名字>` 不变）。别的场景若也用这些别名会一起换新；只想改小院时，另注册 `s6_garden_<名字>` 并改 `build_decor()` 里的别名。

**6. HUD 皮肤**（`s5_companion_view.gd`，`StyleBoxTexture`）
- 胶囊：`texture_margin` = 左19 上16 右17 下16，`expand_margin` = 左3 上4 右3 下4，`content_margin` = 左10 上3 右10 下3（与现在代码里写的一致）。在 `dress_garden_chip()` 中 normal/disabled 用 `chip_garden_normal`（原 `pill_wheat`），hover/focus 用 `_hover`，pressed/hover_pressed 用 `_pressed`（原都是 `pill_leaf`）。访客胶囊想区分时套 `chip_visitor_*`。
- 圆钮：不切片整张拉伸，`expand_margin` = 左3 上3 右3 下5；在 `dress_garden_round_button()` 中代替 `btn_round_secondary_*`（它的投影向下伸出 16px，会被窗口形状裁掉）。右上的快捷栏开关 (402,8)、管理中心 (436,8) 和展开后五枚 31×31 的入口都走这里；disabled 沿用 normal。
- 边距都是 @1x；用 @2x/@3x 图时 `texture_margin` 乘以倍率，`expand_margin` 与 `content_margin` 不变。

## 窗口形状

窗口只保留凸包、`REGIONS` 和可见控件四周 4px，所有图都按这个范围画：岛图、告示牌、树冠（含摇摆）、田地与 HUD 都在窗口内。现有布局里有两处会被窗口边缘切掉：
- `(22,256)` 的圆灌木左侧约 4px 伸出窗口左边，脚点改到 x=26 可完整显示；
- 岸边 `(214,70)` 的草丛叶尖高出岛顶约 5px，可移到 `(214,76)` 或删去；`(268,70)` 只差 1px。
