# M18 装扮商城改版技术方案：抽象皮肤 × 动态 QQ 秀 × 全局整活特效

> **文档状态**：已确认需求方向，可直接用于单 Agent 连续开发、跨 Agent 交接续作，或多 Agent 并行赛马实现与横向对比择优。  
> **适用仓库**：`d:\code\rabbit new art\cute-`（《守住萝卜田与桌边团子兔》）  
> **引擎环境**：Windows、Godot 4.7.2 Standard、GDScript、`gl_compatibility` 渲染器。  
> **命名空间约定**：本专项统一使用 **`m18`** 前缀（`M18` 尚未被占用；`M16` 为旧帽子收窄与柯基修订，`M17` 为经济与长期体验研究）。

---

## 1. 背景、已确认产品决策与硬性红线

### 1.1 问题背景
当前商城（[s5_cosmetics.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetics.gd)、[m16_wardrobe.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/m16_wardrobe.gd)、[s5_shop_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_shop_view.gd)）存在三个体验痛点：
1. 因帽子在多姿态下的头顶贴合成本高，`m16_wardrobe.gd` 仅保留了 `fog` 与 `longneck` 的帽子，其余角色货架只剩体积很小的发夹/耳扣与单调换色。
2. 现有 `aura` 槽在 [s5_cosmetic_rig.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetic_rig.gd) 中只是静态贴图沿正弦波上下微移（`sin(clock * 2.2) * 2.0`），缺少动态氛围和 QQ 秀式层次感。
3. 场景装扮（尤其是 6 大区地标仓库）整体偏正经，缺少强反差、高传播度、让玩家第一眼想买想截图炫耀的趣味商品。

### 1.2 项目方已拍板的核心决策（执行期不得擅自推翻）
1. **首期覆盖全部四大维度（A + B + C + D 都要有落地内容）**：
   - **A**：商城底层槽位扩展、通用老家覆盖槽、试衣间实时预览与随机盲搭、战场清爽降级开关。
   - **B**：抽象皮肤（守卫 + 来客 + 场景/全区通用老家）。
   - **C**：动态 QQ 秀多层挂件（环绕随从 + 前景飘落 + 头顶悬浮 + 脚底背板 + 动态 Shader 涂装）。
   - **D**：全局整活反馈（攻击投射物皮肤 + 敌人 KO 击杀特效 + 抽象全局音效包 + 鼠标点击/拖尾特效 + 桌宠/小院整活道具）。
2. **风格兼容并行**：“可爱抽象反差”与“彻底发癫抽象”两类风格**同时提供**，通过商品标签区分，不做二选一删减。
3. **支持多槽位自由叠穿**：同一角色可同时叠穿主体皮肤、动态材质涂装、环绕随从、前景飘落、头顶悬浮挂件、脚底背板，以及旧有 `head` / `aura` 槽位。
4. **旧商品暂时全部保留**：不删除任何现有商品、不改旧商品价格、不破坏旧存档所有权与穿戴记录；通过新增推荐/分类入口把 M18 抽象与动态内容摆到最显眼位置。

### 1.3 项目铁律与工程红线（任何 Agent 违反即视为验收失败）
- **禁止修改冻结资产与基线**：不得修改 `tools/policy_garden_guard_s5*.json`、既有 `game/data/s5_shop_*.json`、`game/data/s7_4_landmark_homes.json`、`game/data/economy_v3.json` 旧商品基准项，以及既有旧测试的预期断言。
- **隔离激活原则（防破坏旧测试）**：[s5_cosmetics_test.gd](file:///d:/code/rabbit%20new%20art/cute-/game/tests/s5_cosmetics_test.gd) 明确断言基线商品数为 `133`、角色目标数为 `21`。因此 M18 必须沿用 [m16_wardrobe.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/m16_wardrobe.gd) 的激活模式：
  - 正常玩家入口 [campaign.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/campaign.gd) 启动时自动设置了 `Engine.set_meta("garden_guard_player", true)`；
  - `M18FunShop.active()` 在 `Engine.get_meta("garden_guard_player", false) == true` 或命令行同时包含 `--test-user` 与 `--m18-shop` 时启用；
  - 未启用时，旧 `Cosmetics` 商品集合、槽位、校验与渲染行为保持 100% 原样。
- **纯视觉/纯听觉边界**：所有皮肤、动态挂件、投射物、KO 特效、音效包均**不得改变**任何战斗伤害、射程、阻挡、碰撞、出怪时机、仓库入口逻辑坐标 `(164, 410)` 或金币产率。先提交业务状态，再播放表现。
- **S6 桌宠窗口穿透红线**：桌宠窗口使用 `mouse_passthrough_polygon` 实现透明区域穿透（见 [s5_app.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_app.gd#L2742-L2768)）。动态 QQ 秀挂件节点**严禁**参与 `desktop_view.input_polygon()` 轮廓计算，且其下所有 `Control` 必须 `mouse_filter = Control.MOUSE_FILTER_IGNORE`，防止粒子撑大点击区域吞掉桌面操作。
- **版权与原创红线**：严禁搬运网络表情包原图、未授权贴图、未授权音效或第三方 Shader 片段。所有新增图形、Shader、短音效必须 100% 原创自绘、程序化绘制或用 GDScript/Python 脚本合规生成并放于 `game/assets/garden_guard_m18_shop/` 独立目录。
- **测试安全约束**（源自根目录 `AGENTS.md`）：
  - 优先无窗口（`--headless`）验证；可见窗测试严格单实例串行，确认前一个 Godot 进程完全退出后再跑下一个。
  - 所有测试必须通过 `tools/run_s5_runtime.py` 或 `--test-user` + 独立 `APPDATA/LOCALAPPDATA/TEMP` 运行，严禁写入真实用户存档。
  - 本专项不执行 `--export-*`、`tools/export_*.py` 或 `tools/package_*.py`，不生成 EXE/PCK/ZIP。
  - 保护工作区已有未提交改动（当前工作区存在大量 M14 关卡 `.bin` 修改），严禁 `git reset`、`git clean` 或覆盖无关文件。

---

## 2. 现有代码拓扑与接入锚点清单

以下是已逐行核实的现有代码结构与真实 ID，执行 Agent 无需重复全库摸排即可精准定位：

### 2.1 现有全部装扮目标 ID
- **8 位守卫（`guardians`，同时支持塔防 `battle` 与小院/桌宠 `life` 两套动作）**：
  1. `bigmouth` — 菜叶柯基（玩家态显示名源自 [m13_identity.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/m13_identity.gd)，存档与商品 key 始终为 `bigmouth`）
  2. `healer` — 叶帽医师
  3. `longneck` — 长颈哨兵
  4. `fog` — 雾团守护
  5. `mushroom` — 蘑菇投手
  6. `bell` — 铃铛团子
  7. `deepseek` — 鸡太美（篮球鸡）
  8. `claude` — 萝卜猫（火萝卜/纸巾结界）
- **14 位来客（敌人，仅 `battle` 动作）**：
  `slime`（慢悠悠史莱姆）、`armadillo`（犰狳侦察员）、`shell_slime`（硬壳史莱姆）、`roller`（卷球来客）、`sprout_slime`（花苞史莱姆）、`herb_snail`（药篓蜗牛）、`burrow_mole`（掘地小鼹鼠）、`slimelet`（小花苞团子）、`shell_thrower`（果壳投筐怪）、`chestnut_slinger`（烤栗鼠）、`clover_medic`（三叶药果）、`wind_hare`（顺风哨兔）、`brass_beetle`（铜铃甲虫）、`frost_moth`（霜扇蛾）。
- **5 个场景目标（`scene_targets`）**：
  - `scene_home`（仓库·老家，原按 6 大区 `region-01`..`region-06` 分槽）
  - `scene_plot`（田地）
  - `scene_seed`（种子，含 `daikon` / `leafy` / `edamame` 及新作物变体）
  - `scene_cart`（运菜车，含 `default` / `damaged`）
  - `scene_basket`（粮筐，含 `default` / `damaged`）

### 2.2 现有关键文件与必须注意的隐藏细节
- [s5_cosmetics.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetics.gd)：管理 `items`、`by_id`、`slots_for()`、`validate()`、`validate_loadout()`、`purchase()`、`apply_outfit()`、`outfit()`。注意非 `fixed_price` 商品会自动乘以 `economy_v3.json` 的倍率（`standard=300`, `skin=500`）；**M18 商品统一声明 `"fixed_price": true` 并直接写最终金币价格**，避免价格换算歧义。
- [s5_cosmetic_rig.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetic_rig.gd)：挂载在角色的 `AnimatedSprite2D` (`body`) 上，每帧 `sync_pose()` 按 `units = texture.get_width() / 128.0` 做 128 逻辑单元换算，并同步 `flip_h`、`self_modulate`、`presentation_paused` 与 `reduced_motion`。
- [s5_cosmetic_visuals.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetic_visuals.gd)：负责 `frames()`、`item_texture()`、`fitting_icon()`、`apply()`、`apply_palette()` 与场景贴图解析。注意 `apply()` 对无 `default_poses` 的角色也有专门分支（第 323 行），接入 M18 动态挂件与涂装时需确保全部 22 个角色都能正常挂上 M18 动态层，不受 `default_poses.is_empty()` 阻断。
- [s5_pet_life.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_pet_life.gd#L225-L236)：`sync_chicken_art()` 会对 `deepseek` 调用 `app.art.chicken_desktop_frames(skin, source)`。**避坑**：当 `deepseek` 装备 M18 抽象皮肤时，必须直接返回其 M18 `life` 帧资源，不得经过 `chicken_desktop_frames` 覆盖。
- [s7_4_landmark_homes.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s7_4_landmark_homes.gd)：解析战场老家皮肤与绘制区域。所有老家皮肤统一遵循 `texture_size_px = [768, 640]`、`entry_anchor_px = [164, 410]`、`suggested_scale_board_px_per_texture_px = 0.245`，血条自动挂在 `visible_bbox_px_xyxy` 顶部上方。
- [s5_main_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_main_view.gd)：
  - 守卫与来客外观同步在第 3092–3103 行；
  - 投射物与命中特效在第 3295–3360 行（委托 `battle_fx`）；
  - 伤害飘字与漏怪处理在第 3375–3455 行；
  - 老家渲染在第 5850–5882 行；
  - 敌人击败清理与同步位置可精确挂接 KO 特效（仅在敌人 `hp <= 0` 且不是 `leak` 进仓时触发）。
- [s5_battle_fx.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_battle_fx.gd#L325-L370)：`draw_shot()` 统一绘制全部普攻飞行投射物（`leaf / water / paper / spore / mend / mist`），可在此零侵入替换自定义投射物绘制。
- [audio_service.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/audio_service.gd#L202-L216)：`sound(name, active, pitch)` 是全部战斗普攻音效（`GUARD_VOICE`）与 UI 点击音的统一出口，已内置静音判断、窗口总线路由与 120ms 防连发节流。
- [s5_save_store.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_save_store.gd)：
  - 第 160 行调用 `model.cosmetic_shop.validate(p)` 校验 `profile.cosmetics`；
  - 第 177 行遍历 `defaults[section]` 校验必填键，因此**任何新增到 `settings` 的可选字段（如 `battle_cosmetic_fx_compact`）必须列入豁免列表，绝不能要求老档必须包含该键**；
  - 第 45 行 `valid_pet_life()` 校验 `life.furniture` 必须属于 `PetProfiles.FURNITURE.keys()`、`life.toy` 必须属于 `[""] + toys`。
- [s5_shop_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_shop_view.gd) & [s6_pet_menu.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s6_pet_menu.gd)：分别为“主商城 / 小院嵌入式商城（`embedded=true`）”与“桌宠右键紧凑菜单”两套商城入口，需保持同步可用。

---

## 3. 系统架构与数据/存档契约

### 3.1 零破坏存档 Schema 设计
不升级 `schema_version`（保持 `5`），不升级 `profile.cosmetics.version`（保持 `1`），继续复用既有结构：

```json
{
  "profile": {
    "cosmetics": {
      "version": 1,
      "owned": [
        "m18_skin_corgi_stickdog",
        "m18_comp_fairy",
        "m18_weather_stars",
        "m18_over_vip",
        "m18_back_disco",
        "m18_finish_holo",
        "m18_home_word3d",
        "m18_proj_slipper",
        "m18_ko_merit",
        "m18_sfx_muyu",
        "m18_cursor_stars"
      ],
      "equipped": {
        "bigmouth": {
          "skin": "m18_skin_corgi_stickdog",
          "color": "m18_finish_holo",
          "companion_fx": "m18_comp_fairy",
          "weather_fx": "m18_weather_stars",
          "overhead_fx": "m18_over_vip",
          "backdrop_fx": "m18_back_disco"
        },
        "scene_home": {
          "global_skin": "m18_home_word3d",
          "region-01": "s74_landmark_home_spring_pear_glass_bloom"
        },
        "global_fx": {
          "projectile_fx": "m18_proj_slipper",
          "ko_fx": "m18_ko_merit",
          "sfx_pack": "m18_sfx_muyu",
          "cursor_fx": "m18_cursor_stars"
        }
      }
    }
  },
  "settings": {
    "battle_cosmetic_fx_compact": false
  }
}
```

### 3.2 完整叠穿槽位规范
当 `M18FunShop.active() == true` 时，`Cosmetics.slots_for(target)` 按目标类型返回以下槽位：

1. **角色目标（8 守卫 + 14 来客）— 8 槽自由叠穿**：
   - `skin`：主体皮肤（旧皮肤 + M18 抽象皮肤）
   - `head`：旧发饰 / 保留帽槽（向后兼容）
   - `color`：旧局部换色 + M18 动态全身 Shader 涂装（互斥）
   - `aura`：旧静态光环槽（向后兼容）
   - `companion_fx`：环绕随从（3D 感前后绕轨公转）
   - `weather_fx`：前景飘落 / 私人小气候
   - `overhead_fx`：头顶悬浮挂件（称号牌 / 状态条 / 心情气泡 / 光环）
   - `backdrop_fx`：脚底底座 / 背后炫酷背板
2. **仓库目标（`scene_home`）— 7 槽**：
   - `["global_skin", "region-01", "region-02", "region-03", "region-04", "region-05", "region-06"]`
   - 渲染解析优先级：若 `equipped.scene_home.global_skin` 非空且已拥有，则**覆盖全部 6 大区**；卸下后自动恢复各大区原有的分大区地标皮肤或默认地标皮肤。
3. **其他场景目标（`scene_plot`, `scene_seed`, `scene_cart`, `scene_basket`）**：
   - 保持 `["skin"]`。
4. **全局整活目标（`global_fx`）— 4 槽自由叠穿**：
   - `["projectile_fx", "ko_fx", "sfx_pack", "cursor_fx"]`
   - 在 `Cosmetics` 中作为独立 `global_targets`（或合入 `scene_targets` 并标记 `"global": true`），完整复刻 `purchase()`、`apply_outfit()`、`buy_and_equip_cosmetic()` 与钱包 `Wallet.spend(..., "shop", "shop/" + id)` 原子事务。

### 3.3 商品清单数据格式（`game/data/m18_fun_shop.json`）
新增集中配置文件，所有字段采用可读稳定的纯数据描述：

```json
{
  "version": 1,
  "items": [
    {
      "id": "m18_skin_corgi_stickdog",
      "name": "发光火柴狗",
      "tagline": "美术老师看了连夜改行，但攻击时嘴张得特别大。",
      "style": "unhinged",
      "featured": true,
      "kind": "abstract_skin",
      "slot": "skin",
      "targets": ["bigmouth"],
      "price": 12800,
      "fixed_price": true,
      "tier": "epic",
      "render": {
        "mode": "procedural_skin",
        "archetype": "stickdog_neon",
        "accent": "#6bffd4",
        "secondary": "#fff36b"
      }
    }
  ]
}
```

字段约束：
- `id`：全库唯一，必须以 `m18_` 开头。
- `style`：`"cute_absurd"`（可爱抽象反差）或 `"unhinged"`（彻底发癫抽象）或 `"qq_show"`（动感华丽 QQ 秀）。
- `featured`：布尔值，为 `true` 时出现在商城「抽象精选」首推货架。
- `kind`：用于货架筛选与展台底色配色，统一枚举：
  - `"abstract_skin"`（抽象角色皮肤）
  - `"abstract_scene"`（抽象场景/全区老家）
  - `"companion_fx"`（环绕随从）
  - `"weather_fx"`（飘落小气候）
  - `"overhead_fx"`（头顶悬浮）
  - `"backdrop_fx"`（脚底/背板）
  - `"shader_finish"`（动态涂装）
  - `"projectile_fx"` / `"ko_fx"` / `"sfx_pack"` / `"cursor_fx"`（全局整活特效）
- `tier`：`"starter"` / `"standard"` / `"epic"` / `"mythic"`，用于商城角标配色与排序。

---

## 4. 新建文件与最小改动文件清单

### 4.1 推荐新建的模块化文件（高内聚、易维护）
1. `game/data/m18_fun_shop.json` — M18 全部商品配置、文案、风格标签、定价、渲染参数。
2. `game/scripts/garden_guard/m18_fun_shop.gd` — 激活开关（`active()`）、目录加载、槽位扩展、通用老家辅助解析、随机抽象盲搭生成器（`random_loadout()`）。
3. `game/scripts/garden_guard/m18_dynamic_fx.gd` — 动态 QQ 秀 4 层渲染引擎（`BackLayer` + `FrontLayer`，负责 `companion_fx` / `weather_fx` / `overhead_fx` / `backdrop_fx` 实时绘制与降级控制）。
4. `game/scripts/garden_guard/m18_shader_finishes.gd` — 全部动态全身涂装 `Shader` 源码与材质缓存（支持 `gl_compatibility` 与 `reduced_motion`）。
5. `game/scripts/garden_guard/m18_abstract_skins.gd` — 抽象皮肤 `SpriteFrames`、3D 大字老家及抽象场景贴图、货架清晰预览缩略图（Thumbnail）工厂与缓存；支持离线生成静态资产或启动按需构建缓存。
6. `game/scripts/garden_guard/m18_battle_flair.gd` — 战斗投射物替换绘制、敌人 KO 击杀特效控制器、顶层鼠标点击波纹与移动拖尾绘制器。
7. `game/scripts/garden_guard/m18_sound_packs.gd` — 抽象全局音效包（纯程序化合成 16-bit PCM `AudioStreamWAV` 缓存，零第三方版权依赖）。
8. `game/assets/garden_guard_m18_shop/` — （如采用离线脚本生成/自绘 PNG/SVG）所有 M18 静态图片与图标存放目录。
9. `game/tests/m18_fun_shop_test.gd` — M18 逻辑、叠穿、交易、冷读档、旧档兼容、通用老家、桌宠穿透与降级全自动无头测试。
10. `game/tests/m18_fun_shop_visual_test.gd` — 可见窗渲染验证 + 固定 8 张横向对比截图证据包生成脚本。

### 4.2 需小范围挂钩的现有文件（严格控制改动边界）
- [s5_cosmetics.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetics.gd)：激活 M18 时合入商品、扩展 `slots_for()`、`global_targets`、校验与 `outfit()`。
- [s5_cosmetic_rig.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetic_rig.gd)：在 `bind()` / `equip()` / `sync_pose()` / `_process()` 中托管 `m18_dynamic_fx` 实例，传递 `units`、`flip`、`self_modulate`、`reduced_motion`、`presentation_paused` 及战斗上下文（血量比例、紧凑开关）。
- [s5_cosmetic_visuals.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetic_visuals.gd)：
  - `frames()` 支持解析 M18 抽象皮肤帧；
  - `item_texture()` 支持返回 M18 缩略图（绝不返回 `null` 空白图）；
  - `apply()` 将 4 个动态槽传给 `rig`（即使目标无 `default_poses` 也正常挂载）；
  - `apply_palette()` 支持 M18 `shader_finish` 材质切换与安全还原；
  - `scene_texture()` / `home_preview_texture()` 支持抽象场景与通用老家。
- [s7_4_landmark_homes.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s7_4_landmark_homes.gd)：`resolve_battle_skin()` 优先检查 `equipped.scene_home.global_skin`；若命中 M18 通用老家，返回其带标准锚点 `[164, 410]` 与双态纹理的 spec。
- [s5_pet_life.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_pet_life.gd)：`sync_chicken_art()` 遇到 `m18_` 皮肤直接沿用，不被旧篮球鸡拆球帧覆盖；接入 M18 桌宠整活道具互动（木鱼敲击 / 钻纸箱）。
- [s5_companion.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_companion.gd) / [s5_pet_profiles.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_pet_profiles.gd) / [s5_companion_toy.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_companion_toy.gd)：M18 激活时注册新桌宠整活道具（如电子木鱼、猫猫大纸箱）与绘制。
- [s5_battle_fx.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_battle_fx.gd)：`draw_shot()` 支持委派给 `m18_battle_flair.draw_custom_shot()`。
- [s5_main_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_main_view.gd)：
  - 同步 `battle_fx` 的当前投射物皮肤与紧凑模式；
  - 同步角色 `rig` 的 `hp_ratio`（驱动 Wi-Fi / 电量条等联动挂件）；
  - 敌人击杀（非 `leak`）时触发 `ko_fx`；
  - 老家绘制支持通用老家的 `damaged` 动态受损态。
- [audio_service.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/audio_service.gd)：`sound()` 根据已装备的 `sfx_pack` 替换战斗攻击/命中/点击音效流。
- [s5_app.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_app.gd)：挂载全局顶层 `CursorFlair` 节点（仅非透明桌宠模式激活，严格 `MOUSE_FILTER_IGNORE`）；同步音频包状态；设置页增加“战场装扮特效清爽模式”开关。
- [s5_save_store.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_save_store.gd)：豁免新增可选设置键 `battle_cosmetic_fx_compact`，并确保 `valid_pet_life` 兼容 M18 新增桌宠道具。
- [s5_shop_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_shop_view.gd) & [s6_pet_menu.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s6_pet_menu.gd)：货架新页签、分类筛选、叠穿槽位条、随机盲搭按钮、全局特效试打/试听演示舞台。

---

## 5. 各子系统详细技术实现规范

### 5.1 动态 QQ 秀 4 层渲染引擎（`m18_dynamic_fx.gd`）

#### 图层结构与挂载方式
为避免节点爆炸和 Z-order 混乱，每个挂有 `s5_cosmetic_rig.gd` 的角色只挂 **2 个轻量 `Node2D` 子节点**到 `body`（`AnimatedSprite2D`）下：
- `M18BackFX`（`show_behind_parent = true`）：绘制**脚底底座/背后背板** + **当前公转到角色身后的环绕随从**。
- `M18FrontFX`（`show_behind_parent = false`）：绘制**当前公转到角色身前的环绕随从** + **前景飘落/私人小气候** + **头顶悬浮挂件**。

所有绘制均采用 `CanvasItem._draw()` 完成，坐标系严格绑定在 `body` 的 128 逻辑单元空间内（`scale = Vector2.ONE * units`，并反向补偿 `body.flip_h` 使文字类挂件如称号牌、心情气泡、公转汉字**永不左右镜像倒字**！）。

#### 关键视觉算法要求
1. **`companion_fx`（环绕随从 — 真 3D 立体绕圈感）**：
   - 使用参数椭圆/8字轨迹：`x = cos(t * speed + phase) * rx`，`y = base_y + sin(t * speed + phase) * ry + bob`。
   - 深度因子 `depth = sin(t * speed + phase)`：`depth < 0` 绘制于 `M18BackFX`（略微缩小至 `0.84` 倍并略降饱和度），`depth >= 0` 绘制于 `M18FrontFX`（放大至 `1.08` 倍并提亮）；
   - 拖尾：保留最近 4～6 个轨道点绘制渐隐星尘/虚线尾迹，让“绕着飞的小精灵”一秒读出灵动感。
2. **`weather_fx`（前景飘落 / 私人小气候）**：
   - 使用确定性循环相位（无 GC 抖动，无需频繁创建销毁对象）：每个粒子由索引 `i` 生成固定水平偏移、下落速度、自转角速度与尺寸，通过 `fmod(clock * spd + seed, 1.0)` 驱动连续平滑循环；
   - 粒子框严格约束在角色周身 `[-56, 56] × [-78, 52]` 逻辑单元内，避免铺满半张地图；
   - 局部暴雨云（`m18_weather_storm`）：头顶浮一朵带呼吸缩放的小乌云 + 斜向雨丝 + 每 2.5～4 秒一次柔和迷你小闪电。
3. **`overhead_fx`（头顶悬浮挂件 — 彻底替代帽子）**：
   - 统一锚定在 `Vector2(0, -68) * units`（并随角色缩放适配，不依赖每帧头皮像素点！）；
   - **流光称号牌**：圆角暗底描金/霓虹渐变胶囊 + 定时斜向高光扫过条 + 清晰抗锯齿中文（**必须反转 `flip_h` 保证文字永远正向可读**）；
   - **血量联动 Wi-Fi / 电量条**：当 `in_battle == true` 读取 `hp_ratio`，>60% 绿色满格、30%~60% 橙色中格、<30% 红色单格闪烁预警；非战斗状态（小院/桌宠）显示满格满电或缓慢充电动画；
   - **心情气泡**：每隔 4～6 秒平滑弹入弹出一条趣味短句（如 `摸鱼中...`、`别打我`、`下班了吗`、`全村希望`、`今天真稳`、`想吃萝卜`）。
4. **`backdrop_fx`（脚底底座 / 背板）**：
   - 脚底法阵/蹦迪舞池/祥云固定画在角色脚下 `y ≈ +46 * units`（透视压扁 `scale.y = 0.34`）；
   - 圣光/动漫辐射线固定画在角色质心背后，以低不透明度慢速旋转，绝不压过角色主体轮廓。

#### 性能与战场可读性硬预算
- 单角色 4 层全叠穿时，每帧 `_draw()` 图元调用严格控制在 **≤ 45 次**，且**零每帧堆内存分配**。
- 当战场同时存在超过 **14 个实体** 时，自动进入密度抑制（`weather_fx` 粒子数减半）。
- **战场清爽模式（`settings.battle_cosmetic_fx_compact == true`）**：战斗中自动将 `weather_fx` 粒子降至 30%、`backdrop_fx` 透明度降至 0.38、`overhead_fx` 略缩小至 0.82，保证血条、状态图标、敌人预警 100% 一眼清晰；试衣间与桌宠不受清爽模式削弱。
- **低动效模式（`settings.reduced_motion == true`）**：关闭所有高速闪烁、震动与急速旋转，改为静态展示或 `0.2x` 极缓呼吸。

---

### 5.2 动态全身材质涂装 Shader 库（`m18_shader_finishes.gd`）

挂载于 [s5_cosmetic_visuals.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_cosmetic_visuals.gd) 的 `apply_palette()`（当 `id` 属于 M18 `shader_finish` 时，不再走旧 `region_mask` 染色分支，而是加载对应缓存 `Shader` 与 `ShaderMaterial`，并照常记录 `cosmetic_original_material` 以支持卸下还原）。

必须遵守 `gl_compatibility` 着色器规范，统一暴露 `uniform float motion_scale = 1.0;`（`reduced_motion` 时置 `0.0`）：
1. **`m18_finish_holo`（全息彩虹镭射）**：基于 `UV` 与 `TIME * motion_scale` 的斜向虹彩干涉条纹 + 镜面扫光，叠加在角色非透明像素上（类似 SSR 闪卡，保留主体线稿可读性）。
2. **`m18_finish_gold`（24K 纯金雕塑）**：将原色转为暖金渐变高对比金属质感，每隔 2.2 秒一道明亮白色斜向高光扫过全身。
3. **`m18_finish_missing`（紫黑报错格子）**：保留角色轮廓与明暗层次（避免变一团死板黑块！），用 `#ff00ff` 与 `#1a1423` 棋盘格混合叠加，并带细微扫描线。
4. **`m18_finish_fakepng`（抠图失败 PNG 透明底）**：通过 `M18BackFX` 在角色背后紧贴绘制一块固定比例的经典灰白棋盘格方块（带细边框与角落“PNG”微标）跟着角色一起蹦跳倾斜！
5. **`m18_finish_glitch`（赛博 Glitch 故障）**：周期性（每 1.8 秒触发 0.2 秒脉冲，不持续晃瞎眼）进行水平条带微错位 + R/B 通道色散偏移。
6. **`m18_finish_mosaic`（重度马赛克 / 社恐打码）**：像素量化采样（将精灵降采样到约 18×18 粗糙块感），喜剧反差极强。

> **重要实现提示**：对于依赖精灵图集（`AtlasTexture`）的角色，Shader 中使用 `UV` 做格子/马赛克/彩虹扫光时，若直接用整张图集 `UV` 会导致不同图集密度不一致。**必须**在 `ShaderMaterial` 中按当前帧或标准 `VERTEX` 局部坐标（`varying vec2 local_pos; void vertex() { local_pos = VERTEX; }`）计算棋盘格、条纹和扫光坐标！使用 `VERTEX` 局部坐标可确保所有角色、所有高清/普清图集效果完全一致！

---

### 5.3 抽象皮肤管线与美术制作标准（`m18_abstract_skins.gd`）

#### 制作策略（鼓励高视觉完成度！）
Agent 可自由选择以下两种方式之一或混合使用：
- **方式 A（Python/Pillow 或脚本离线生成高精 PNG 图集 + 标准 `.tres` `SpriteFrames`，存入 `game/assets/garden_guard_m18_shop/`）**：优点是绘制细节丰富（如立体 3D 彩虹大字斜面与阴影、手绘笔触外发光、清晰像素/向量纹理、稳定缩略图），运行时零生成耗时！
- **方式 B（GDScript 离线/首次缓存 `Image` + `ImageTexture` 合成 `SpriteFrames`）**：优点是纯代码自包含，但**必须**具备高质量抗锯齿、明确轮廓描边、表情与动作变化，**严禁做成简陋纯色几何块敷衍了事**！

无论采用方式 A 还是方式 B，均须满足以下**视觉与结构硬标准**：
1. **画布尺寸与锚点对齐**：
   - 角色皮肤采用标准 `128×128`（或 `256×256` 高清 2x，与 `s5_cosmetic_rig.gd` 的 `units = width / 128.0` 天然兼容）画布，脚底统一落在局部 `y ≈ 112/128`（即中心向下 `+48` 单元），居中水平对称，确保站在守位、路面上以及桌宠软垫上不飘空、不陷地。
   - **发光火柴狗 / 线条系皮肤**必须有 **3 帧“沸腾手绘抖动线”** + **外发光辉光层（双层画线：外粗半透明荧光 + 内细高白核心）**，攻击动作嘴部张大成夸张荧光 `<` 咬合，受击变成歪扭打结线条，庆祝动作四脚朝天乱晃或高举发光荧光草芽。
   - **3D 大字「仓库」**必须有真实厚重立体挤压（多层次渐变阴影 + 鲜艳彩虹/金红立体字面 + 顶面高光 + 底座光晕）：
     - 画布严格 `768×640`，`entry_anchor_px = [164, 410]`，`suggested_scale_board_px_per_texture_px = 0.245`，`visible_bbox_px_xyxy` 落在 `[110, 140, 620, 560]` 内，确保怪物走到路尾正好撞进「仓库」大字门口，血条稳稳浮在大字上方；
     - 同步提供 `default`（精神抖擞立体「仓库」）与 `damaged`（裂缝+倾斜+闪红大字「危! 仓库」）两态纹理，在战场血量低于 50% 或试衣间切换「受损」时可见！
2. **剪辑完整性要求（绝不缺失动画）**：
   - 所有守卫皮肤必须同时注册 `battle` 与 `life` 两套 `SpriteFrames`：
     - `battle` 必须包含：`idle`、`move`、`attack`、`skill`、`hurt`、`retreat`（且 `attack` / `skill` / `hurt` 必须有肉眼可见的夸张动作帧，不能所有动作一模一样！）。
     - `life` 必须包含：`idle`、`walk`、`play`、`eat`、`celebrate`、`pet_start`、`pet_loop`、`pet_end`、`sleep_start`、`sleep_loop`、`held`、`land`、`wake`、`drowsy`（允许相近状态合理复用动作帧，但待机/走路/摸头/睡觉/庆祝至少要有 5 组明显不同的萌趣/抽象姿态！）。
   - 来客皮肤必须注册 `battle` `SpriteFrames`，包含该来客原有全部动作（如 `idle`、`move`、`attack`、`hurt`、`curl`、`curled`、`burrow`、`emerge` 等，至少覆盖 `idle`、`move`、`attack`、`hurt` 及自身特有剪辑）。
   - **角色朝向约定**：
     - 守卫默认朝右（或匹配原模型朝向，与 `actor_view.gd` 逻辑一致）；
     - 来客默认朝左（[s5_main_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_main_view.gd#L3058) 明确注明 `The directional enemy artwork faces left at its original orientation`）。

---

### 5.4 全局战斗整活特效与音效包（`m18_battle_flair.gd` + `m18_sound_packs.gd`）

1. **投射物皮肤（`global_fx / projectile_fx`）**：
   - 接入点：[s5_battle_fx.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_battle_fx.gd#L325) `draw_shot(shot)`；新增属性 `var custom_projectile_skin := ""`。
   - 仅当 `shot.style != "mend"`（治疗光球保持辨识度，避免误以为打队友；或在治疗时显示绿色善意变体）且 `custom_projectile_skin` 非空时接管绘制：
     - `m18_proj_slipper`：高速旋转的蓝白拖鞋 / 红砖头（不同守卫随机或按类型区分，带残影拖尾）；
     - `m18_proj_words`：旋转飞出的粗体描边汉字弹幕（`打你` / `退！` / `走开` / `吃我一招`），根据发射角微倾但保持正向可读；
     - `m18_proj_coins`：金光闪闪旋转金币 + 铜钱拖尾，击中时爆出几粒小金星。
2. **敌人 KO 击杀特效（`global_fx / ko_fx`）**：
   - 接入点：[s5_main_view.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_main_view.gd) 同步敌人列表发现某敌人被**击杀**（注意：区分“血量归零被击败”与 `leak` 进仓！可通过记录上一帧存活敌人位置字典 + 监听 `leak` 事件排除漏怪，确保漏怪进仓绝不播放“已送走/功德+1”！）。
   - 同时在线 KO 动画上限 **12 个**（超出淘汰最旧），单次持续 `0.75s`～`0.95s`，挂在 `battle_fx` 同层或专用 `ko_layer`（`z_index = 4`，不盖过血条和顶部 HUD）：
     - `m18_ko_merit`：金色禅意光圈 + 向上飘浮的描边大字 `功德 +1`（带轻柔莲花/星光微粒）；
     - `m18_ko_duang`：高对比漫画锯齿爆炸气泡 + 夸张弹出字（`DUANG!` / `寄!` / `KO!` / `咚!` 轮换）；
     - `m18_ko_soul`：一只豆豆眼迷你小幽灵头顶光环摇摇晃晃升天消散；
     - （可选加分）`m18_ko_stamp`：旋转砸下一枚朱红大印章 `已送走`（落地微弹后渐隐）。
3. **抽象全局音效包（`global_fx / sfx_pack`）**：
   - `m18_sound_packs.gd` 使用纯 GDScript DSP 合成 `AudioStreamWAV`（`FORMAT_16_BITS`, `mix_rate = 22050`, 单声道, 单音效 `0.06s`～`0.22s`，内存总计 < 150KB，零外部版权与文件依赖），按 pack 缓存多条音高变体避免单调：
     - `m18_sfx_muyu`（电子木鱼）：短促木质腔体共振衰减正弦叠加（清脆“笃、笃、笃”，带微小音高抖动）；
     - `m18_sfx_keyboard`（机械键盘青轴）：高频短促清脆 Click 噪声脉冲 + 段落回弹轻咔嗒声；
     - `m18_sfx_cartoon`（卡通弹簧滑稽）：频率快速上扫/抖动正弦波（“啵嘤~”、“哔哟~”、“duang~”）；
     - （可选加分）`m18_sfx_8bit`（8-bit 复古红白机）：方波脉冲快速琶音与白噪打击声。
   - 接入 [audio_service.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/audio_service.gd#L202)：新增 `var active_sfx_pack := ""`，在 `sound()` 中针对战斗动作音效（`GUARD_VOICE` 对应的音效及普通点击，**保留 BOSS/主动技能关键警报与音乐不乱改**）映射至当前音效包流，完全遵守现有静音、音量和 120ms 节流逻辑。
4. **鼠标点击波纹 & 移动拖尾（`global_fx / cursor_fx`）**：
   - 在 [s5_app.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s5_app.gd) 根节点挂载顶层 `CanvasLayer`（`layer = 120`）+ 全屏透明 `Control`（`mouse_filter = Control.MOUSE_FILTER_IGNORE`）；
   - 仅在主窗口/小院窗口且 `not small_mode()` 时启用（严禁在透明桌宠窗口开启）；
   - 监听 `_input` 捕获鼠标移动与左键按下，绘制轻量固定容量环形缓冲粒子（最多 24 个拖尾点 + 6 个点击波纹），`reduced_motion` 时只保留极轻点击淡晕。

---

### 5.5 商城 UI 与试衣间升级规范（`s5_shop_view.gd` + `s6_pet_menu.gd`）

1. **顶部页签（`scope`）布局**：
   - 保持清晰紧凑，兼容主商城（`1280×720`）、小院嵌入式商城（`embedded == true`）与桌宠小窗（`small == true`），不截断文字：
   - 建议页签：`抽象精选 (featured)` | `守卫 (guardian)` | `来客 (monster)` | `场景装扮 (scene)` | `全局特效 (global)` | `玩具道具 (toys)` | `已拥有 (owned)`。
   - **默认打开商城优先落点**：为兼容 [s5_shop_test.gd](file:///d:/code/rabbit%20new%20art/cute-/game/tests/s5_shop_test.gd) 既有流程，非 M18 模式保持默认页签不变；M18 模式下可默认展示 `抽象精选` 或 `守卫`（若改默认页签，需同步确保 `s5_shop_test` 仍 100% 通过！最稳妥方案是**页签首位加「抽象精选」徽章 tab，默认先开 `抽象精选` 仅在玩家主动点击打开商城时生效，或把 M18 新品自动排在「推荐」排序最前面**）。
2. **分类筛选器（`category_picker`）**：
   - 在角色页签下扩展为：`全部分类 / 抽象皮肤 / 环绕随从 / 飘落氛围 / 头顶悬浮 / 脚底背板 / 动态涂装 / 发饰与旧款`。
   - 在 `scene_home` 下增加：`全区通用（抽象）` 置顶筛选项 + 原有 `全部大区 / 春芽萝卜田 / ... / 远古萝卜之森`。
   - 在 `global` 页签下提供：`全部特效 / 攻击投射物 / 击杀 KO / 抽象音效 / 光标拖尾`。
3. **试衣间（Preview Panel）增强**：
   - **叠穿槽位条（`slots`）**：把当前单行 `HBoxContainer` 升级为 `HFlowContainer`（自动换行，最多 2 行，每枚芯片带商品缩略图 + 悬停显示槽位名与“点击卸下”），完美容纳 6～8 个同时叠穿的挂件且不撑破宽度！
   - **「随机盲搭」骰子按钮**：放在试衣间控制条中（`对比`、`还原` 旁），点击一次随机为当前角色搭配一套「抽象皮 + 动态涂装 + 2～4 层随机 QQ 秀动态挂件」进入试穿草稿（纯预览不花钱），并在状态栏提示「已随机生成抽象套装 · 点击购买心仪单品」。
   - **全局特效演示舞台**：当 `scope == "global"` 时，左侧试衣间不再空白，而是显示一个迷你演示草坪：
     - 选投射物 → 左侧守卫每隔 1.2 秒向右侧靶子史莱姆发射该自定义投射物（支持点击「试发」）；
     - 选 KO 特效 → 每隔 1.5 秒循环演示一次击杀史莱姆并弹出对应 KO 特效（支持点击「试爆」）；
     - 选音效包 → 显示音波动画条 + 醒目的「试听音效」按钮（点一次立即发声）；
     - 选光标特效 → 在预览区内移动/点击鼠标实时预览拖尾和波纹！
   - **商品卡清晰缩略图**：所有 M18 商品（含 Shader 涂装、动态随从、飘落天气、称号牌、投射物、KO、音效包）必须通过 `m18_abstract_skins.preview_icon(id)` 返回清晰、鲜明、自带风格化图案与角标（如「抽象」「动态」「全区」「听觉」）的 `Texture2D`，**禁止出现空白图或单色块**；同时卡片下方可显示一行简短趣味副标/标签（如 `动态·环绕`、`彻底抽象`）。
4. **桌宠右键快捷菜单（[s6_pet_menu.gd](file:///d:/code/rabbit%20new%20art/cute-/game/scripts/garden_guard/s6_pet_menu.gd)）**：
   - 在桌宠的装扮切换页中同步露出 M18 新增槽位（`skin`、`color`、`companion_fx`、`weather_fx`、`overhead_fx`、`backdrop_fx`），玩家挂桌宠时可直接一键切皮肤、叠穿小精灵与小星星。

---

## 6. 一期商品基准矩阵（多 Agent 赛马统一最低交付线）

> **定价体系参考**：当前经济中，首关首通约 1,600 金币，常规旧配件约 4,200～7,200，旧地标仓库 8,800，旧角色皮肤 30,000。M18 采用 **四档阶梯定价**（全部 `"fixed_price": true`），确保玩家前 2 关就能买到第一件爆笑入门小物，中后期有明确的高阶追逐目标：
> - **入门尝鲜（1,200 ～ 2,600 金币）**：称号牌、心情气泡、基础光标、趣味种子/粮筐。
> - **主力动效/抽象（3,600 ～ 6,800 金币）**：环绕随从、飘落天气、脚底背板、来客抽象皮、投射物/KO/音效包。
> - **精品皮肤/涂装（8,800 ～ 12,800 金币）**：守卫抽象皮肤、全区通用抽象老家、动态 Shader 涂装。
> - **镇店神装（15,800 ～ 19,800 金币）**：顶级双态动态大件（全息彩虹、发光火柴狗尊享/3D 彩虹大字仓库等可灵活落档在精品～镇店区间）。

以下 **59 件基准单品（B+C 类 46 件 + D 类 13 件）** 为一期最低必交付清单（各 Agent 须全部实现；完成基线后，允许额外原创追加 3～8 款隐藏抽象彩蛋作为创意加分项）：

### B1. 守卫抽象皮肤（11 款，覆盖全部 8 位守卫）
1. `m18_skin_corgi_stickdog` — **发光火柴狗**（`bigmouth`，`unhinged`，12,800）：荧光青+柠檬黄沸腾抖动火柴线条狗，头顶荧光草芽，攻击大张 `<` 嘴。**【核心标杆】**
2. `m18_skin_corgi_cabbage` — **真·咬人大白菜**（`bigmouth`，`cute_absurd`，9,800）：一棵圆滚滚长着豆豆眼和尖牙大嘴的嫩绿大白菜本体。
3. `m18_skin_cat_tissuebox` — **猫耳抽纸盒**（`claude`，`cute_absurd`，10,800）：本体是一盒带猫耳尾巴的抽纸盒，攻击时抽出一张白纸飞出。
4. `m18_skin_cat_liquid` — **一笔画液体猫**（`claude`，`unhinged`，9,800）：像摊在地上软塌塌流动的极简手绘长条白猫。
5. `m18_skin_chicken_ballhead` — **中分假发篮球**（`deepseek`，`unhinged`，11,800）：主次颠倒！本体是戴着中分假发的篮球，怀里反过来拍着一只豆丁迷你鸡。
6. `m18_skin_chicken_stick` — **灵魂火柴鸡**（`deepseek`，`unhinged`，8,800）：中分两撇线 + 背带裤两根竖线 + 指尖荧光线框篮球。
7. `m18_skin_healer_thermos` — **多喝热水保温杯**（`healer`，`cute_absurd`，9,800）：复古枸杞红保温杯顶着一片嫩叶，治疗时掀盖冒热气。
8. `m18_skin_longneck_laser` — **发光激光直线**（`longneck`，`unhinged`，10,800）：一根极长笔直霓虹虚线脖子+顶上歪扭小豆豆眼，蓄力强击变炽白光剑。
9. `m18_skin_fog_word3d` — **3D 大字「雾」**（`fog`，`unhinged`，9,800）：一团散发柔光且微微漂浮膨胀的立体渐变大字「雾」。
10. `m18_skin_mushroom_cooker` — **喷孢子电饭煲**（`mushroom`，`cute_absurd`，9,800）：圆滚滚电饭煲，攻击时顶盖弹起喷出热气与蘑菇孢子。
11. `m18_skin_bell_muyu` — **电子功德木鱼**（`bell`，`unhinged`，10,800）：发光金棕色圆木鱼自带小木槌，发技能时敲击震动并自带微型 `功德+1` 涟漪。

### B2. 来客（敌人）抽象皮肤（3 款）
12. `m18_skin_slime_roomba` — **扫地机器人**（`slime`，`cute_absurd`，5,200）：贴地匀速滑行的圆盘扫地机，顶部亮小绿灯，受击亮红灯。
13. `m18_skin_roller_loading` — **加载中 99%**（`roller`，`unhinged`，5,800）：高速旋转的彩色 Loading 圆环，冲锋时疯狂加速旋转。
14. `m18_skin_mole_cone` — **施工路障锥**（`burrow_mole`，`cute_absurd`，5,600）：橙白反光条施工锥，潜地/露头时自带“施工中”滑稽感。

### B3. 场景抽象皮肤（8 款，含全区通用老家）
15. `m18_home_word3d` — **3D 彩虹大字「仓库」**（`scene_home` / `global_skin`，`unhinged`，12,800）：厚重千禧年立体彩虹字「仓库」，全 6 大区通用覆盖；受损态裂缝闪红变「危·仓库」。**【核心标杆】**
16. `m18_home_winpopup` — **弹窗「仓库.exe」**（`scene_home` / `global_skin`，`unhinged`，11,800）：复古系统灰框窗口写着「仓库.exe 正在护田 [确定]」，受损态弹出红色错误感叹号。
17. `m18_home_cardboard` — **纸箱堡垒「千万别拆」**（`scene_home` / `global_skin`，`cute_absurd`，9,800）：快递纸箱贴着封箱胶带与手写体「千万别拆」，受损态箱角撕裂。
18. `m18_plot_excel` — **Excel 表格田**（`scene_plot`，`unhinged`，4,800）：绿白相间电子表格单元格，写着 `A1` `B2` `=SUM(萝卜)`。
19. `m18_plot_word` — **大字招牌「地」**（`scene_plot`，`unhinged`，3,800）：简单粗暴的绿底粗白边立体字块「地」。
20. `m18_cart_shopping` — **超市购物车**（`scene_cart`，`cute_absurd`，5,600）：金属网格超市推车装满蔬菜，受损态轮子歪斜冒烟。
21. `m18_basket_noodle` — **巨型泡面桶**（`scene_basket`，`cute_absurd`，4,600）：大红金边泡面桶（盖子掀开一半），受损态桶身压扁。
22. `m18_seed_blindbox` — **神秘盲盒种子**（`scene_seed`，`cute_absurd`，2,400）：彩色问号盲盒包装（按萝卜/叶菜/毛豆换色标）。

### C1. 环绕随从（`companion_fx`，全 22 角色通用，5 款）
23. `m18_comp_fairy` — **星光小精灵**（`qq_show`，4,800）：扑扇发光双翼的小精灵沿 8 字轨道前后绕飞并洒星尘。**【核心标杆】**
24. `m18_comp_planets` — **三行星原子轨道**（`qq_show`，4,600）：三颗可爱配色小行星沿交叉倾斜椭圆轨道绕角色公转。
25. `m18_comp_ufo` — **迷你扫光 UFO**（`cute_absurd`，5,600）：微型发光飞碟绕圈巡航，转到头顶侧上方时偶尔向下投射淡绿光锥。
26. `m18_comp_mosquito` — **绕圈烦人蚊子**（`unhinged`，3,600）：两只带急促虚线飞行轨迹的搞笑小蚊子围着角色乱转。
27. `m18_comp_words` — **公转四字「摸鱼暴富」**（`unhinged`，5,200）：四个发光小字 `摸 / 鱼 / 暴 / 富` 等距围绕角色 3D 环绕公转。

### C2. 前景飘落 / 私人小气候（`weather_fx`，全 22 角色通用，5 款）
28. `m18_weather_stars` — **坠落小星星**（`qq_show`，3,800）：大小错落的金白四角星与闪烁星尘持续从上方轻盈飘落渐隐。**【核心标杆】**
29. `m18_weather_money` — **钞票金币雨**（`unhinged`，5,800）：绿色钞票与闪光金币打着旋儿在角色周围哗啦啦下不停。
30. `m18_weather_storm` — **私人局部暴雨云**（`cute_absurd`，4,800）：角色头顶专属小乌云持续落雨并间歇闪出迷你闪电，反差感拉满。
31. `m18_weather_matrix` — **黑客代码雨**（`unhinged`，4,600）：翠绿荧光 `0 / 1` 字符流从上方垂落消散。
32. `m18_weather_hearts` — **梦幻爱心冒泡**（`qq_show`，3,600）：粉白渐变小心心轻飘飘向上冒出并爆成闪星（极适合桌宠）。

### C3. 头顶悬浮挂件（`overhead_fx`，全 22 角色通用，5 款）
33. `m18_over_vip` — **流光称号【尊贵 VIP8】**（`qq_show`，2,200）：复古 QQ 秀红金流光渐变称号牌，定期斜向扫光。
34. `m18_over_boss` — **流光称号【村口一霸】**（`unhinged`，1,800）：狂野火焰橙黑描边大称号牌。
35. `m18_over_wifi` — **生命联动 Wi-Fi / 电量**（`cute_absurd`，2,600）：头顶悬浮信号/电量图标，战斗中随血量实时变绿/橙/红闪烁。
36. `m18_over_mood` — **随机心情弹幕气泡**（`cute_absurd`，2,400）：定时切换白底圆角小气泡（`摸鱼中`、`别打我`、`稳住`、`下班没`、`真香`）。
37. `m18_over_halo` — **悬浮旋转天使光环**（`qq_show`，2,800）：悬浮在头顶上方的发光金环，带柔和光晕脉冲，零贴合问题。

### C4. 脚底底座 / 背板（`backdrop_fx`，全 22 角色通用，4 款）
38. `m18_back_magic` — **旋转星辉魔法阵**（`qq_show`，5,200）：脚底压扁透视的精细六芒星/几何符文光阵缓慢旋转。
39. `m18_back_disco` — **迪厅蹦迪彩灯舞池**（`unhinged`，5,600）：脚底霓虹方格舞台按节拍交替变换粉/蓝/黄炫彩灯光。
40. `m18_back_buddha` — **圣光普照辐射线**（`unhinged`，4,800）：角色背后慢速旋转的金色神圣光束/漫画速度线。
41. `m18_back_cloud` — **悬浮祥云底座**（`cute_absurd`，4,600）：角色像踩着一朵柔软发光筋斗云轻微上下起伏。

### C5. 动态全身 Shader 涂装（`color` 槽，全 22 角色通用，5 款）
42. `m18_finish_holo` — **全息彩虹镭射膜**（`qq_show`，15,800）：全身流动彩虹镭射光泽，像稀有闪卡。
43. `m18_finish_gold` — **24K 纯金雕塑**（`qq_show`，12,800）：全身闪耀土豪纯金材质 + 定期斜向反光扫光。
44. `m18_finish_missing` — **紫黑报错格子**（`unhinged`，8,800）：开发事故经典紫黑棋盘格全身材质（保留明暗立体感）。
45. `m18_finish_fakepng` — **抠图失败 PNG 底**（`unhinged`，6,800）：角色背后死死粘着一块灰白透明格子方框跟着移动攻击。
46. `m18_finish_glitch` — **赛博 Glitch 故障**（`unhinged`，9,800）：间歇性 RGB 色散与水平扫描线错位脉冲。

### D. 全局战斗特效、音效、光标与桌宠趣味道具（13 款，合入一期交付）
- **D1 投射物（`global_fx / projectile_fx`）**：
  - `m18_proj_slipper` — **飞鞋与板砖**（`unhinged`，6,800）
  - `m18_proj_words` — **汉字弹幕「打你/退！」**（`unhinged`，6,200）
  - `m18_proj_coins` — **钞能力撒金币**（`qq_show`，7,800）
- **D2 击杀 KO 特效（`global_fx / ko_fx`）**：
  - `m18_ko_merit` — **金色「功德 +1」**（`unhinged`，6,800）
  - `m18_ko_duang` — **漫画爆字「DUANG!/寄!」**（`unhinged`，6,200）
  - `m18_ko_soul` — **迷你灵魂升天**（`cute_absurd`，5,800）
- **D3 抽象全局音效包（`global_fx / sfx_pack`）**：
  - `m18_sfx_muyu` — **电子木鱼音效包**（`unhinged`，5,200）
  - `m18_sfx_keyboard` — **机械键盘青轴音效包**（`unhinged`，5,200）
  - `m18_sfx_cartoon` — **卡通弹簧滑稽音效包**（`cute_absurd`，4,800）
- **D4 鼠标点击与拖尾（`global_fx / cursor_fx`）**：
  - `m18_cursor_stars` — **流星小星星拖尾**（`qq_show`，2,600）
  - `m18_cursor_hearts` — **爱心烟花点击波纹**（`cute_absurd`，2,600）
- **D5 桌宠/小院整活玩具与家具**：
  - `m18_toy_muyu` — **桌边电子木鱼**（玩具道具，3,800；拖出或点击发出木鱼清脆“笃”声并冒出 `功德+1`，伙伴也会凑过来敲）
  - `m18_furn_box` — **猫猫大纸箱**（桌宠家具，4,200；伙伴走过去会跳进纸箱歇着，只露头顶与眼睛）

---

## 7. 分步实施路线图（支持单 Agent 推进与中途无缝切换）

建议严格按以下 6 个里程碑顺序实施；每个里程碑结束后即可独立跑通验证，便于断点交接：

- **Milestone 1：数据层、槽位体系与存档闭环**
  - 完成 `m18_fun_shop.json`、`m18_fun_shop.gd`、挂钩 `s5_cosmetics.gd`、`s7_4_landmark_homes.gd`、`s5_save_store.gd`。
  - **门禁**：跑通 `s5_cosmetics_test`（旧基线未破）+ `m18_fun_shop_test` 交易/叠穿/通用老家/冷读档断言。
- **Milestone 2：动态 QQ 秀 4 层引擎与 Shader 涂装**
  - 完成 `m18_dynamic_fx.gd`、`m18_shader_finishes.gd`、挂钩 `s5_cosmetic_rig.gd`、`s5_cosmetic_visuals.gd`。
  - **门禁**：所有 22 个角色均可叠穿 4 层动态挂件 + 动态涂装，翻转时不倒字、`reduced_motion` 正常降级、无引擎报错。
- **Milestone 3：抽象皮肤与抽象场景管线**
  - 完成 `m18_abstract_skins.gd`（及 `game/assets/garden_guard_m18_shop/` 资产，如有）、11 款守卫抽象皮、3 款来客抽象皮、8 款场景/全区通用老家皮肤及全部货架清晰缩略图；处理 `s5_pet_life.gd` `deepseek` 特例。
  - **门禁**：全部抽象皮肤 `battle` / `life` 剪辑完整无缺帧，3D 大字仓库入口坐标与血条对齐，缩略图无空白。
- **Milestone 4：全局整活特效、音效包与桌宠趣味道具**
  - 完成 `m18_battle_flair.gd`、`m18_sound_packs.gd`，挂钩 `s5_battle_fx.gd`、`s5_main_view.gd`、`audio_service.gd`、`s5_app.gd`、`s5_companion.gd`、`s5_pet_profiles.gd`、`s5_companion_toy.gd`、`s5_pet_life.gd`。
  - **门禁**：战场实测投射物替换、击杀 KO（漏怪不触发）、音效切换与静音尊重、光标拖尾、桌宠电子木鱼/纸箱交互及透明点击穿透无回归。
- **Milestone 5：商城 UI、试衣间叠穿与随机盲搭、桌宠菜单同步**
  - 升级 `s5_shop_view.gd` 与 `s6_pet_menu.gd`（新页签、分类筛选、可换行多槽位条、随机盲搭按钮、全局特效试打/试听舞台、清爽模式开关）。
  - **门禁**：主商城（1280×720）、小院嵌入式商城、桌宠小窗三态均无文字截断、重叠或溢出。
- **Milestone 6：全量专项测试 + 固定 8 张横向对比截图证据包**
  - 编写并跑通 `m18_fun_shop_test.gd`（headless）与 `m18_fun_shop_visual_test.gd`（visible），输出 `tmp/checks/m18_showcase/` 8 张标准对比图与交接报告。

---

## 8. 自动化验收门槛与多 Agent 横向对比标准

### 8.1 必须零回归通过的既有专项（全部在隔离环境串行执行）
```powershell
python -X utf8 tools/run_s5_runtime.py s5_cosmetics_test
python -X utf8 tools/run_s5_runtime.py s5_cosmetic_rig_test
python -X utf8 tools/run_s5_runtime.py s7_4_landmark_homes_test
python -X utf8 tools/run_s5_runtime.py s5_cosmetic_visuals_test --visible
python -X utf8 tools/run_s5_runtime.py s5_shop_test --visible
```
（另建议用 Python 调用 `run('m16_wardrobe_probe', False, extra=['--m16-wardrobe'])` 复核 M16 帽子收窄逻辑未破坏。）

### 8.2 必须新增并 100% 通过的 M18 专项
1. **无头核心逻辑专项**：`python -X utf8 tools/run_s5_runtime.py m18_fun_shop_test`
   - 必须覆盖：
     - 未开 `garden_guard_player` 时，旧目录仍为 `133` 商品、`21` 目标（零污染）；
     - 开启 `garden_guard_player` 后，全部 M18 商品可查、ID 唯一、价格合法、缩略图非空；
     - 同一角色同时购买并叠穿 6+ 槽位（`skin` + `color` + `companion_fx` + `weather_fx` + `overhead_fx` + `backdrop_fx`），扣费精准、防重购、钱包账本对平；
     - `scene_home.global_skin` 装备后在 `region-01` ～ `region-06` 全部解析为 3D 大字仓库；卸下后无缝恢复各大区原地标皮肤；
     - `global_fx` 4 槽均可独立购买、装备、卸下；
     - 写入 `s5_save_store.gd` 磁盘后再冷读回，所有权、叠穿状态、通用老家、全局特效、`battle_cosmetic_fx_compact` 及旧商品历史记录 100% 保留；
     - 老存档（不含任何 M18 字段）加载零报错；
     - 所有守卫/来客 M18 抽象皮肤的 `SpriteFrames` 均含合法非空帧与必要动作剪辑；
     - `m18_sound_packs` 全部音色包均可生成合法非空 `AudioStreamWAV`。
2. **可见窗视觉验收与赛马截图专项**：`python -X utf8 tools/run_s5_runtime.py m18_fun_shop_visual_test --visible`
   - 在单次隔离可见窗运行中，固定导出以下 **8 张标准口径截图**至 `tmp/checks/m18_showcase/`（供项目方直接对比各 Agent 效果！）：
     1. `01_shop_featured.png` — 主商城（1280×720）打开「抽象精选」货架全景（验收第一眼吸引力、缩略图清晰度、卡片排版）
     2. `02_fitting_stacking.png` — 试衣间满配叠穿界面（菜叶柯基：发光火柴狗 + 全息/报错涂装 + 绕轨星光精灵 + 坠落小星星 + 流光称号 + 迪厅舞池，同时清楚拍到多槽位芯片与「随机盲搭」按钮）
     3. `03_guard_abstract_gallery.png` — 8 位守卫抽象皮肤同屏九宫格/排排站展示图（直接横向对比抽象创意与画工！）
     4. `04_scene_abstract_gallery.png` — 3D 彩虹大字「仓库」（完好 + 受损双态）+ Excel 表格田 + 超市购物车 + 巨型泡面桶同屏对比图
     5. `05_battle_live_flair.png` — 真实战斗实景图（3D 大字仓库完美落在路尾且血条位置准确 + 守卫叠穿动态 QQ 秀 + 飞行中的拖鞋/汉字投射物 + 正在弹出的「功德+1 / DUANG!」KO 特效）
     6. `06_battle_compact_mode.png` — 同战局开启“战场清爽模式”后的实景图（验收高可读性）
     7. `07_desktop_pet_qqshow.png` — S6 桌宠模式实拍（抽象皮肤 + 绕轨小精灵 + 坠落小星星 + 桌边电子木鱼/大纸箱，并在测试 JSON 中记录 `mouse_passthrough_polygon` 面积未因动态粒子异常膨胀）
     8. `08_embedded_garden_shop.png` — 小院嵌入式商城实拍（验收横排紧凑布局与全局特效试打/试听舞台不重叠、不截断）

### 8.3 多 Agent 赛马横向评审打分卡（100 分，供项目方最终择优）
- **抽象皮肤喜剧张力与美术完成度（30 分）**：发光火柴狗、3D 大字仓库、抽纸盒猫、功德木鱼等是否第一眼爆笑且做工精致（不是敷衍方块），动作姿态和受损态是否传神。
- **动态 QQ 秀丝滑度与叠穿美感（25 分）**：环绕随从是否有前后立体绕圈感、坠落星星/钞票雨是否细腻不廉价、流光称号和 Shader 涂装（尤其全息与报错格子）是否惊艳且翻转不倒字。
- **战斗全局整活爽感与可读性平衡（20 分）**：投射物、KO 爆字、木鱼/青轴音效、鼠标拖尾是否让人上瘾，同时不遮挡血条/来客/技能预警，清爽模式降级自然。
- **商城 UI / 试衣间体验与缩略图质量（15 分）**：打开即好看、缩略图清晰可读、随机盲搭好玩、全局特效试打/试听顺手、主商城/小院/桌宠三端无排版 bug。
- **工程洁净度、性能与零回归（10 分）**：严格隔离不破旧测试、无引擎错误日志、存档冷读回完整、桌宠透明穿透安全、战斗帧率平稳。

### 8.4 Agent 交付汇报统一格式（便于快速横向 PK）
每个完成开发的 Agent 在最终回复中必须按以下结构提供交接摘要：
1. **实际落地清单**：基准 46+13 件完成情况 + 额外原创抽象彩蛋列表（如有）。
2. **改动文件清单**：新建文件与修改的既有文件列表。
3. **测试结果实报**：上述 5 项既有回归 + 2 项 M18 新增专项的实际执行结果、断言数、引擎日志错误数（未跑项标明 `未测`）。
4. **8 张赛马对比截图路径**：逐一列出 `tmp/checks/m18_showcase/01_*.png` ～ `08_*.png` 绝对路径。
5. **已知局限与下一步可拓展点**：如实汇报，不夸大、不隐瞒。
