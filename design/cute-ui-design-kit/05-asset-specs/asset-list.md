# 素材规格表

> v2 说明：游乐园大厅（P-ARC-01～05）、花园弹珠台、连珠小径、弹球消砖、泡泡龙、接种子的界面与内容素材，以及萝卜小院的小岛、道具，已经在 `../07-art/` 里直接交付了可用 PNG（含九宫格参数和接线说明）。下表其余条目（角色立绘、封面等手绘插画）仍按原规格出图。

共 167 项：P0 40 · P1 75 · P2 52。

- 同一份数据也在 `asset-list.csv` 里，可以用 Excel 打开。
- 每项的出图提示词在 `prompts/` 下对应模块的文件里，按 id 查找。
- **P0：** 先做，决定观感的大图和角色。
- **P1：** 第二批。
- **P2：** 可选升级。
- **pipeline 含义：**
  - ImageGen+key：出图后抠图
  - ImageGen：整张背景
  - HTML-render：已由本包渲染
  - code：交给代码绘制


## ARC

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-ARC-01 | 游乐园天空背景 | background | 1280x720 | n | none | lobby | P1 | ImageGen |
| P-ARC-02 | 挂牌招牌 | sprite | 256x72 | y | 9-slice (40/40/26/16) | lobby | P1 | ImageGen+key |
| P-ARC-03 | 彩旗串 | texture | 260x36 | y | tile-x | lobby | P2 | ImageGen+key |
| P-ARC-04 | 未解锁封面罩 | overlay | 400x142 | y | none | lobby | P2 | ImageGen+key |
| P-ARC-05 | 游乐园伙伴姿态 | sprite | 96x96 | y | 2 frames | lobby | P2 | ImageGen+key |
| P-ARC-11 | 泡泡龙封面 | cover | 620x294 | n | none | lobby | P1 | ImageGen |
| P-ARC-12 | 跑灯水果机封面 | cover | 396x141 | n | none | lobby | P1 | ImageGen |
| P-ARC-13 | 萝卜空战封面 | cover | 396x141 | n | none | lobby | P1 | ImageGen |
| P-ARC-14 | 摇杆老虎机封面 | cover | 400x142 | n | none | lobby | P1 | ImageGen |
| P-ARC-15 | 萝卜卡包封面 | cover | 400x142 | n | none | lobby | P1 | ImageGen |
| P-ARC-16 | 接种子封面 | cover | 400x142 | n | none | lobby | P1 | ImageGen |
| P-ARC-17 | 连珠小径封面 | cover | 400x142 | n | none | lobby | P1 | ImageGen |
| P-ARC-18 | 弹球消砖封面 | cover | 400x142 | n | none | lobby | P1 | ImageGen |
| P-ARC-19 | 花园弹珠台封面 | cover | 400x142 | n | none | lobby | P1 | ImageGen |

## BRK

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-BRK-01 | 菜园毛毡场地 | background | 436x268 | n | none | breakout | P1 | ImageGen |
| P-BRK-02 | 菜砖 | sprite | 38x18 | y | 5 kinds x 2 frames | breakout | P1 | ImageGen+key |
| P-BRK-03 | 木挡板 | sprite | 72x14 | y | 3-slice (caps 12) | breakout | P1 | ImageGen+key |
| P-BRK-04 | 弹球 | sprite | 12x12 | y | 1 frame | breakout | P1 | ImageGen+key |
| P-BRK-05 | 道具胶囊 | sprite | 28x14 | y | 4 frames | breakout | P2 | ImageGen+key |
| P-BRK-06 | 胡桃木外壳 | frame | 480x400 | y | hole (22 69 436 268) | breakout | P1 | ImageGen |

## BTL

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-BTL-01 | 战场底图 ×6 区域 | background | 960x540 | n | none | battle-prep; battle-wave; result-win; all main modals (blurred) | P0 | ImageGen |
| P-BTL-02 | 道路纹理 | texture | 128x48 | y | tile-x (Line2D) | battle-prep; battle-wave | P1 | ImageGen+key |
| P-BTL-03 | 萝卜仓 | sprite | 128x150 | y | 3 frames | battle-prep; battle-wave; result-win | P0 | ImageGen+key |
| P-BTL-04 | 草垫 | sprite | 72x44 | y | 3 states | battle-prep; battle-wave | P0 | ImageGen+key |
| P-BTL-05 | 入口标记 | sprite | 48x48 | y | none | battle-prep; battle-wave | P2 | ImageGen+key |
| P-BTL-06 | 路线设施（空槽/缠脚草环/豆荚陷阱） | sprite | 64x48 | y | 3 sprites | battle-prep; battle-wave | P1 | ImageGen+key |
| P-BTL-07 | 菜畦与作物 | sprite | 108x40 + 40x40 | y | sheet 3 crops x 3 stages | battle-prep; battle-wave | P0 | ImageGen+key |
| P-BTL-08 | 双粮筐 | sprite | 72x64 | y | 2 states | twin-basket levels | P2 | ImageGen+key |
| P-BTL-09 | 运菜车 | sprite | 72x56 | y | 4 frames | escort levels | P2 | ImageGen+key |

## BUB

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-BUB-01 | 泡泡龙场地底图 | background | 404x262 | n | none | bubble | P1 | ImageGen |
| P-BUB-02 | 泡泡 | sprite | 24x24 | y | 10 frames | bubble | P1 | ImageGen+key |
| P-BUB-03 | 萝卜发射器 | sprite | 64x40 + 22x46 | y | 2 parts | bubble | P1 | ImageGen+key |
| P-BUB-04 | 顶部藤蔓 | texture | 128x18 | y | tile-x | bubble | P1 | ImageGen+key |
| P-BUB-05 | 泡泡破裂 | sprite | 40x40 | y | 4 frames | bubble | P2 | ImageGen+key |
| P-BUB-06 | 浅木机框 | frame | 480x400 | y | hole (38 52 404 262) | bubble | P1 | ImageGen |

## CARD

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-CARD-01 | 普通卡包 | sprite | 280x392 | y | 2 frames | card-pack | P1 | ImageGen+key |
| P-CARD-02 | 高级卡包 | sprite | 280x392 | y | 2 frames | card-pack | P1 | ImageGen+key |
| P-CARD-03 | 豪华卡包 | sprite | 280x392 | y | 2 frames | card-pack | P1 | ImageGen+key |
| P-CARD-04 | 卡背 | sprite | 280x392 | y | none | card-pack-reveal | P1 | ImageGen+key |
| P-CARD-05 | 1星卡框 普通 | frame | 280x392 | y | window (17 46 246 172) | card-pack-reveal | P1 | ImageGen+key |
| P-CARD-06 | 2星卡框 精良 | frame | 280x392 | y | window (17 46 246 172) | card-pack-reveal | P1 | ImageGen+key |
| P-CARD-07 | 3星卡框 稀有 | frame | 280x392 | y | window (17 46 246 172) | card-pack-reveal | P1 | ImageGen+key |
| P-CARD-08 | 4星卡框 史诗 | frame | 280x392 | y | window (17 46 246 172) | card-pack-reveal | P1 | ImageGen+key |
| P-CARD-09 | 5星卡框 传说 | frame | 280x392 | y | window (17 46 246 172) | card-pack-reveal | P1 | ImageGen+key |
| P-CARD-10 | 林中宝库背景 | background | 1280x720 | n | none | card-pack; card-pack-reveal | P1 | ImageGen |
| P-CARD-11 | 守卫卡面 大嘴守卫 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-12 | 守卫卡面 叶帽医师 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-13 | 守卫卡面 长颈哨兵 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-14 | 守卫卡面 雾团守护 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-15 | 守卫卡面 蘑菇投手 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-16 | 守卫卡面 铃铛团子 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-17 | 守卫卡面 篮球鸡 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-18 | 守卫卡面 萝卜猫 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-21 | 来客卡面 果壳投篮怪 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-22 | 来客卡面 慢悠悠史莱姆 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-23 | 来客卡面 犰狳侦察员 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-24 | 来客卡面 硬壳史莱姆 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-25 | 来客卡面 花苞史莱姆 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-26 | 来客卡面 药篓蜗牛 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |
| P-CARD-27 | 来客卡面 掘地小鼹鼠 | illustration | 246x172 | n | none | card-pack-reveal | P2 | ImageGen |

## CHR

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-CHR-01 | 大嘴守卫 | character | 128x128 portrait + 96x96 frames | y | sheet idle4 attack4 hurt2 cheer2 | battle-prep; battle-wave; guardian-info; codex; reward-cards | P0 | ImageGen+key |
| P-CHR-02 | 叶帽医师 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep; battle-wave; codex | P0 | ImageGen+key |
| P-CHR-03 | 长颈哨兵 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep; battle-wave; codex; result-modal-win | P0 | ImageGen+key |
| P-CHR-04 | 雾团守护 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep; codex | P0 | ImageGen+key |
| P-CHR-05 | 蘑菇投手 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep; codex | P0 | ImageGen+key |
| P-CHR-06 | 铃铛团子 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep; help-confirm | P0 | ImageGen+key |
| P-CHR-07 | 篮球鸡 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep (locked); codex | P1 | ImageGen+key |
| P-CHR-08 | 萝卜猫 | character | 128x128 portrait + 96x96 frames | y | sheet | battle-prep (locked); codex; reward-cards | P1 | ImageGen+key |

## ENM

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-ENM-01 | 慢悠悠史莱姆 | enemy | 64x64 frames + 96x96 portrait | y | sheet walk4 hit2 | battle-wave; wave-details; briefing; codex | P0 | ImageGen+key |
| P-ENM-02 | 犰狳侦察员 | enemy | 64x64 frames + 96x96 portrait | y | sheet | battle-wave; wave-details; briefing; codex | P0 | ImageGen+key |
| P-ENM-03 | 硬壳史莱姆（首领） | enemy | 96x96 frames + 128x128 portrait | y | sheet + phase-2 | briefing | P1 | ImageGen+key |
| P-ENM-04 | 花苞史莱姆 | enemy | 64x64 frames + 96x96 portrait | y | sheet | wave-details | P1 | ImageGen+key |
| P-ENM-05 | 卷球来客 | enemy | 64x64 frames + 96x96 portrait | y | sheet | codex (scrolled) | P1 | ImageGen+key |
| P-ENM-06 | 药篓蜗牛 | enemy | 64x64 frames + 96x96 portrait | y | sheet | codex (scrolled) | P1 | ImageGen+key |
| P-ENM-07 | 掘地小鼹鼠 | enemy | 64x64 frames + 96x96 portrait | y | sheet | codex (scrolled) | P1 | ImageGen+key |
| P-ENM-08 | 小花苞团子 | enemy | 48x48 frames | y | sheet | codex (scrolled) | P2 | ImageGen+key |
| P-ENM-09 | 投壳怪 | enemy | 64x64 frames + 96x96 portrait | y | sheet | codex extra card | P2 | ImageGen+key |

## FOOD

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-FOOD-01 | 叶菜 | icon | 50x44 | y | one file | garden/manage-storage; garden/manage-planting; pet/pet-window | P0 | ImageGen+key |
| P-FOOD-02 | 萝卜 | icon | 50x44 | y | one file | garden/manage-storage; garden/manage-planting; pet/pet-window | P0 | ImageGen+key |
| P-FOOD-03 | 毛豆 | icon | 50x44 | y | one file | garden/manage-storage; garden/manage-planting | P0 | ImageGen+key |
| P-FOOD-04 | 叶叶卷 | icon | 64x56 | y | one file | garden/manage-storage | P1 | ImageGen+key |
| P-FOOD-05 | 萝卜小包 | icon | 64x56 | y | one file | garden/manage-storage | P1 | ImageGen+key |
| P-FOOD-06 | 豆豆饼 | icon | 64x56 | y | one file | garden/manage-storage | P1 | ImageGen+key |
| P-FOOD-07 | 小院拼盘 | icon | 64x56 | y | one file | garden/manage-storage | P1 | ImageGen+key |
| P-FOOD-08 | 免费点心 | icon | 32x32 | y | one file | pet/pet-window | P1 | ImageGen+key |
| P-FOOD-09 | 种子袋 | icon | 48x48 | y | 3 files | garden/island; garden/manage-planting; garden/manage-shop | P1 | ImageGen+key |

## FRT

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-FRT-01 | 灯盘中央底图 | background | 400x200 | n | none | fruit | P1 | ImageGen |
| P-FRT-02 | 灯格 | sprite | 78x38 | y | 9-slice 10; 3 frames | fruit | P1 | ImageGen+key |
| P-FRT-03 | 灯格图标 | icon | 22x22 | y | 8 frames | fruit | P1 | ImageGen+key |
| P-FRT-04 | 押注键 | sprite | 66x88 | y | 3 frames | fruit | P1 | ImageGen+key |

## GDN

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-GDN-01 | 浮空草岛 | background-sprite | 460x200 | y | none | garden/island | P0 | ImageGen+key |
| P-GDN-02 | 田垄·空田 | sprite | 112x56 | y | none | garden/island; garden/manage-planting | P0 | ImageGen+key |
| P-GDN-03 | 田垄·生长中 | sprite | 112x56 | y | strip 2 frames | garden/island; garden/manage-planting | P0 | ImageGen+key |
| P-GDN-04 | 田垄·成熟 | sprite | 112x56 | y | strip 3 variants | garden/island; garden/manage-planting | P0 | ImageGen+key |
| P-GDN-05 | 小院木牌 | sprite | 112x118 | y | none | garden/island | P0 | ImageGen+key |
| P-GDN-06 | 小院挂饰 | sprite-sheet | 19x21 | y | grid 8 cells | garden/island; garden/manage-wishes | P1 | ImageGen+key |
| P-GDN-07 | 大树 | sprite | 112x104 | y | none | garden/island | P1 | ImageGen+key |
| P-GDN-08 | 休息软垫 | sprite | 92x44 | y | none | garden/island | P1 | ImageGen+key |
| P-GDN-09 | 小院道具组 | sprite-sheet | 34x24 max cell | y | grid sheet | garden/island | P1 | ImageGen+key |
| P-GDN-10 | 氛围粒子 | sprite-strip | 12x12 | y | strip | garden/island | P2 | ImageGen+key |
| P-GDN-11 | 小院配色主题 | background-sprite | 460x200 | y | none per theme | garden/manage-wishes | P2 | ImageGen+key |
| P-GDN-12 | 心愿照片 | illustration | 160x120 | n | none | garden/manage-wishes; garden/manage-overview | P1 | ImageGen |
| P-GDN-13 | 伙伴合照 | illustration | 160x120 | n | none | garden/manage-wishes; garden/manage-companions | P2 | ImageGen |
| P-GDN-14 | 访客立绘 | portrait | 64x64 | y | one file each | garden/manage-overview; garden/island | P2 | ImageGen+key |
| P-GDN-15 | 待开垦田 | sprite | 112x56 | y | none | garden/manage-planting | P1 | ImageGen+key |
| P-GDN-16 | 生产设施图标 | icon | 48x48 | y | one file each | garden/manage-planting | P2 | ImageGen+key |

## MAIN

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-MAIN-01 | 关卡缩略图 | thumbnail | 185x112 | n | none | chapter-select | P2 | code |
| P-MAIN-02 | 结算横幅与徽章（胜/负） | ui-texture | 560x140 + 80x80 | y | 2 variants | result-win | P0 | HTML-render |
| P-MAIN-03 | 彩纸 | fx | 16x24 | y | sheet 8 | result-win | P2 | code |
| P-MAIN-04 | 稀有度卡框 ×5 | ui-texture | 300x372 | y | 9-slice corner 28 top 50 | reward-cards | P0 | HTML-render |
| P-MAIN-05 | 天赋节点图标 | icon | 56x56 | y | sheet ~20 | talents | P1 | ImageGen+key |
| P-MAIN-06 | 天赋树底图 | background | 1910x1070 | n | none | talents | P1 | ImageGen |
| P-MAIN-07 | 资源大图标（筹备粮/金币/补给/护盾） | icon | 48x48 | y | 4 icons | battle-prep; battle-wave; advanced-deploy; result-modal-win | P0 | ImageGen+key |
| P-MAIN-08 | 主动技能图标 ×5 | icon | 64x64 | y | 5 icons | battle-prep; battle-wave; reward-cards | P0 | ImageGen+key |
| P-MAIN-09 | 区域章节插画 ×6 | illustration | 300x96 | n | none | chapter-select | P1 | ImageGen |
| P-MAIN-10 | 关卡预览插画 | illustration | 250x150 | n | none | briefing | P2 | code |

## MAR

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-MAR-01 | 花园小径底图 | background | 454x283 | n | none | marble; result-popup | P1 | ImageGen |
| P-MAR-02 | 珠子 | sprite | 18x18 | y | 4 frames | marble | P1 | ImageGen+key |
| P-MAR-03 | 树洞终点 | sprite | 52x52 | y | 2 frames | marble | P1 | ImageGen+key |
| P-MAR-04 | 萝卜发射器 | sprite | 48x48 | y | 1 frame | marble | P1 | ImageGen+key |
| P-MAR-05 | 连锁消除 | sprite | 36x36 | y | 4 frames | marble | P2 | ImageGen+key |

## PET

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-PET-01 | 桌宠精灵表 | sprite-strips | 128x128 frame | y | strip per action | pet/pet-window; pet/pet-menu; garden/island; garden/shop-modal | P0 | ImageGen+key |
| P-PET-02 | 桌面家具 | sprite | 105x49 max | y | one file each | pet/pet-furniture | P1 | ImageGen+key |
| P-PET-03 | 玩具 | icon | 70x70 | y | one file each | pet/pet-window; garden/manage-companions; garden/shop-modal | P1 | ImageGen+key |
| P-PET-04 | 打字书桌 | sprite | 256x88 | y | 3 pieces | pet/typing-mode | P1 | ImageGen+key |
| P-PET-05 | 打字猫 | sprite-strips | 140x120 frame | y | strip per clip | pet/typing-mode | P1 | ImageGen+key |

## PIN

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-PIN-01 | 花园台面底图 | background | 284x289 | n | none (also x1.5 / x2.5) | pinball; pinball-layers | P0 | ImageGen |
| P-PIN-02 | 胡桃木机柜外壳 | background | 480x400 | y | none | pinball; pinball-layers | P0 | ImageGen |
| P-PIN-03 | 杏桃花弹跳器 | sprite | 34x34 | y | 2 frames | pinball | P0 | ImageGen+key |
| P-PIN-04 | 紫藤花弹跳器 | sprite | 34x34 | y | 2 frames | pinball | P0 | ImageGen+key |
| P-PIN-05 | 金盏花弹跳器 | sprite | 34x34 | y | 2 frames | pinball | P0 | ImageGen+key |
| P-PIN-06 | 种灯 | sprite | 16x16 | y | 2 frames + 28x28 glow | pinball | P0 | ImageGen+key |
| P-PIN-07 | 萝卜菜靶 | sprite | 16x24 | y | 2 frames | pinball | P0 | ImageGen+key |
| P-PIN-08 | 风车叶轮 | sprite | 36x36 | y | 1 frame (code rotates) | pinball | P0 | ImageGen+key |
| P-PIN-09 | 水车 | sprite | 30x30 | y | 1 frame (code rotates) | pinball | P0 | ImageGen+key |
| P-PIN-10 | 山洞 | sprite | 32x28 | y | 2 frames | pinball | P0 | ImageGen+key |
| P-PIN-11 | 木栈桥 | overlay | 206x132 | y | none | pinball; pinball-layers | P0 | ImageGen+key |
| P-PIN-12 | 叶片弹弓 | sprite | 48x58 | y | 2 frames; right mirrored | pinball | P0 | ImageGen+key |
| P-PIN-13 | 胡萝卜挡板 | sprite | 72x24 | y | 1 frame; right mirrored | pinball | P0 | ImageGen+key |
| P-PIN-14 | 弹珠 | sprite | 12x12 | y | 1 frame + 14x8 shadow | pinball | P0 | ImageGen+key |
| P-PIN-15 | 发射杆 | sprite | 18x28 | y | 4 frames | pinball | P0 | ImageGen+key |
| P-PIN-16 | 任务奖章图标 | icon | 52x52 | y | 6 frames | pinball | P1 | ImageGen+key |
| P-PIN-17 | 发射道箭头灯 | sprite | 12x10 | y | 2 frames | pinball | P1 | ImageGen+key |
| P-PIN-18 | 陪看伙伴 | sprite | 40x40 | y | 2 frames | pinball | P2 | ImageGen+key |

## SEED

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-SEED-01 | 丰收果园背景 | background | 480x400 | n | none | seed | P2 | ImageGen |
| P-SEED-02 | 红色种子 | sprite | 24x28 | y | 1 frame | seed | P2 | ImageGen+key |
| P-SEED-03 | 绿色种子 | sprite | 24x28 | y | 1 frame | seed | P2 | ImageGen+key |
| P-SEED-04 | 金色种子 | sprite | 24x28 | y | 1 frame | seed | P2 | ImageGen+key |
| P-SEED-05 | 草编篮子 | sprite | 72x44 | y | 2 frames | seed | P2 | ImageGen+key |

## SHOP

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-SHOP-01 | 装扮缩略图 | icon | 100x96 | y | one file each + wearable layer | garden/manage-shop; garden/shop-modal; pet/pet-outfit | P1 | ImageGen+key |
| P-SHOP-02 | 试衣台背景 | background | 280x280 | n | none | garden/manage-shop; garden/shop-modal | P1 | ImageGen |
| P-SHOP-03 | 场景装扮缩略图 | icon | 100x96 | y | one file per variant | garden/shop-modal | P2 | ImageGen+key |

## SKY

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-SKY-01 | 田园航线天空 | background | 400x540 | n | tile-y + cloud layer | sky | P1 | ImageGen |
| P-SKY-02 | 萝卜战机 | sprite | 40x44 | y | 3 frames | sky | P1 | ImageGen+key |
| P-SKY-03 | 敌机 | sprite | 32x32 | y | 3 kinds x 2 frames | sky | P1 | ImageGen+key |
| P-SKY-04 | 航线首领 | sprite | 120x80 | y | 2 frames | sky | P1 | ImageGen+key |
| P-SKY-05 | 子弹 | sprite | 6x12 / 8x8 / 64x64 | y | 3 frames | sky | P2 | ImageGen+key |
| P-SKY-06 | 爆炸烟团 | sprite | 48x48 | y | 4 frames | sky | P2 | ImageGen+key |

## SLT

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-SLT-01 | 遮阳棚与招牌 | overlay | 760x150 | y | none | slots | P2 | ImageGen+key |
| P-SLT-02 | 卷轴符号 | icon | 50x50 | y | 7 frames | slots | P2 | ImageGen+key |
| P-SLT-03 | 摇杆 | sprite | 60x200 | y | 3 frames | slots | P2 | ImageGen+key |
| P-SLT-04 | 机身 | frame | 760x720 | y | holes for glass and panels | slots | P2 | ImageGen |

## UI

| id | 名称 | 类型 | @1x 尺寸 | 透明 | 切法 | 用在 | 优先级 | 流程 |
|---|---|---|---|---|---|---|---|---|
| P-UI-01 | 纸纹平铺 | texture | 512x512 | n | tile | all paper panels | P2 | ImageGen |
| P-UI-02 | 木纹平铺 | texture | 512x128 | n | tile-x | plaques / rails / close button | P2 | ImageGen |
| P-UI-03 | 标题木牌 | ui-texture | 168x60 | y | 9-slice 28/16/28/16 | all modals | P2 | ImageGen+key |
| P-UI-04 | 珐琅计分窗 | ui-texture | 124x68 | y | 9-slice 16 | arcade cabinets | P2 | ImageGen+key |
| P-UI-05 | 弹窗角花 | sprite | 64x64 | y | none | modals | P2 | ImageGen+key |
