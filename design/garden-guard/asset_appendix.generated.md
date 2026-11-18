### A.1 原包图片逐项调用清单

所有路径相对于 research/brown-bunny/assets/BunnyPopulationSprites/。目标路径统一为 res://assets/brown_bunny/ 加本列源路径。S1 项自动包含在 S2 中；旧状态只表示旧菜园的登记，不代表本方案已经实际导入。

| 素材别名 | 原始相对路径 | 尺寸 / 旧状态 | 阶段与用途 |
| --- | --- | --- | --- |
| bunny_portrait | BunnySprite.png | 66×48 / use | S1；兔群头像和摸摸目标 |
| bunny_shock | BunnySprite_Shock.png | 70×86 / use | S1；漏菜的一次惊讶反馈，不表现死亡 |
| planter | Farming/bambooPlanter.png | 117×33 / use | S1；主场与桌边小田的槽底 |
| crop_leafy | Farming/leafy.png | 69×79 / use | S2；叶菜成熟态、种子选择和库存 |
| crop_daikon | Farming/daikon.png | 62×81 / use | S1；白萝卜成熟态、拖动喂食与库存 |
| crop_edamame | Farming/edamame.png | 67×40 / use | S2；毛豆成熟态、种子选择和库存 |
| watering_frame_1 | Farming/WateringCan_Animation1.png | 81×105 / use | S1；桌边浇水反馈第一帧 |
| watering_frame_2 | Farming/WateringCan_Animation2.png | 81×105 / use | S1；桌边浇水反馈第二帧 |
| flower_decoration | Flower.png | 38×43 / use | S1；小院与桌边岛上的固定花朵 |
| tree_decoration | Tree.png | 89×108 / use | S1；场地与桌边营地固定树木 |
| sprout_icon | UI/UI_Icon0.png | 24×18 / use | S1；未成熟作物和播种操作 |
| water_icon | UI/UI_Icon2.png | 15×27 / use | S1；桌边一次加速浇水 |
| harvest_icon | UI/UI_Icon3.png | 31×28 / use | S1；成熟田收获入口 |
| popup_background | UI/UI_PopupBox.png | 502×405 / use | S1；短说明与设置弹窗 |
| speech_bubble | UI/sprite_22.png | 191×100 / use | S1；兔子愿望气泡，配图形与短词 |
| restart_button | UI/UI_Restart.png | 70×71 / use | S1；重试当前关卡，须确认 |
| play_button | UI/UI_RoundButton (1).png | 156×156 / use | S1；开始守护或返回主模式 |
| settings_button | UI/UI_RoundButton (2).png | 156×156 / use | S1；设置入口 |
| sound_on_button | UI/UI_RoundButton (3).png | 156×156 / use | S1；声音开启状态 |
| sound_off_button | UI/UI_RoundButton (4).png | 156×156 / use | S1；静音状态 |
| confirm_button | UI/UI_RoundButton (5).png | 156×156 / use | S1；确认准备或选择 |
| cancel_button | UI/UI_RoundButton (6).png | 156×156 / use | S1；取消与关闭 |
| next_button | UI/UI_RoundButton (7).png | 156×156 / use | S1；下一准备阶段 |
| pause_button | UI/UI_RoundButton (8).png | 156×156 / use | S1；暂停与桌边切换 |
| gg_bunny_idle | Bunny Animation/Bunny_Idle.png | 512×64 / use | S1；营地团子兔 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_bunny_sleep | Bunny Animation/Bunny_Sleep.png | 768×64 / use | S1；营地团子兔 / sleep；只播放表现，命中由固定逻辑时钟结算 |
| gg_bigmouth_idle | Creatures Animated/Big Mouth/BigMouth_idle.png | 256×128 / reserve | S1；大嘴守卫 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_bigmouth_move | Creatures Animated/Big Mouth/BigMouth_move.png | 256×128 / reserve | S1；大嘴守卫 / move；只播放表现，命中由固定逻辑时钟结算 |
| gg_bigmouth_attack | Creatures Animated/Big Mouth/BigMouth_atk.png | 256×128 / reserve | S1；大嘴守卫 / attack；只播放表现，命中由固定逻辑时钟结算 |
| gg_bigmouth_hurt | Creatures Animated/Big Mouth/BigMouth_hurt.png | 128×128 / reserve | S1；大嘴守卫 / hurt；只播放表现，命中由固定逻辑时钟结算 |
| gg_healer_idle | Creatures Animated/Healer/Healer_Idle.png | 256×128 / reserve | S1；叶帽医师 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_healer_move | Creatures Animated/Healer/Healer_move.png | 256×128 / reserve | S1；叶帽医师 / move；只播放表现，命中由固定逻辑时钟结算 |
| gg_healer_attack | Creatures Animated/Healer/Healer_Atk.png | 256×128 / reserve | S1；叶帽医师 / attack；只播放表现，命中由固定逻辑时钟结算 |
| gg_healer_hurt | Creatures Animated/Healer/Healer_hurt.png | 128×128 / reserve | S1；叶帽医师 / hurt；只播放表现，命中由固定逻辑时钟结算 |
| gg_healer_heal | Creatures Animated/Healer/Healer_special.png | 640×128 / reserve | S1；叶帽医师 / heal；只播放表现，命中由固定逻辑时钟结算 |
| gg_heal_particle | Creatures Animated/Healer/Healer particle.png | 128×128 / reserve | S1；治疗绿十字，限定为治疗表现 |
| gg_slime_idle | Creatures Animated/Slime/slime_idle.png | 384×128 / reserve | S1；史莱姆来客 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_slime_move | Creatures Animated/Slime/slime_move.png | 256×128 / reserve | S1；史莱姆来客 / move；只播放表现，命中由固定逻辑时钟结算 |
| gg_slime_attack | Creatures Animated/Slime/slime_atk.png | 768×128 / reserve | S1；史莱姆来客 / attack；只播放表现，命中由固定逻辑时钟结算 |
| gg_slime_hurt | Creatures Animated/Slime/slime_hurt.png | 256×128 / reserve | S1；史莱姆来客 / hurt；只播放表现，命中由固定逻辑时钟结算 |
| gg_armadillo_idle | Creatures Animated/Armadillo/Armadillo_idle.png | 384×128 / use | S1；犰狳来客 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_armadillo_move | Creatures Animated/Armadillo/Armadillo_move.png | 256×128 / use | S1；犰狳来客 / move；只播放表现，命中由固定逻辑时钟结算 |
| gg_armadillo_attack | Creatures Animated/Armadillo/Armadillo_atk.png | 640×128 / reserve | S1；犰狳来客 / attack；只播放表现，命中由固定逻辑时钟结算 |
| gg_armadillo_hurt | Creatures Animated/Armadillo/Armadillo_hurt.png | 128×128 / reserve | S1；犰狳来客 / hurt；只播放表现，命中由固定逻辑时钟结算 |
| gg_armadillo_curl | Creatures Animated/Armadillo/Armadillo_Special.png | 768×128 / use | S1；犰狳来客 / curl；只播放表现，命中由固定逻辑时钟结算 |
| gg_armadillo_curled | Creatures Animated/Armadillo/Armadilloed_idle.png | 256×128 / use | S1；犰狳来客 / curled；只播放表现，命中由固定逻辑时钟结算 |
| gg_longneck_idle | Creatures Animated/Long neck/LongNeck_idle.png | 256×128 / reserve | S2；长颈哨兵 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_longneck_move | Creatures Animated/Long neck/LongNeck_move.png | 256×128 / reserve | S2；长颈哨兵 / move；只播放表现，命中由固定逻辑时钟结算 |
| gg_longneck_attack | Creatures Animated/Long neck/LongNeck_atk.png | 128×128 / reserve | S2；长颈哨兵 / attack；只播放表现，命中由固定逻辑时钟结算 |
| gg_longneck_hurt | Creatures Animated/Long neck/LongNeck_hurt.png | 128×128 / reserve | S2；长颈哨兵 / hurt；只播放表现，命中由固定逻辑时钟结算 |
| gg_fog_idle | Creatures Animated/Fog/Fog_idle.png | 256×128 / reserve | S2；雾团守护 / idle；只播放表现，命中由固定逻辑时钟结算 |
| gg_fog_attack | Creatures Animated/Fog/Fog_atk.png | 256×128 / reserve | S2；雾团守护 / attack；只播放表现，命中由固定逻辑时钟结算 |
| gg_fog_hurt | Creatures Animated/Fog/Fog_hurt.png | 256×128 / reserve | S2；雾团守护 / hurt；只播放表现，命中由固定逻辑时钟结算 |
| gg_fog_aura | Creatures Animated/Fog/Fog_special.png | 256×128 / reserve | S2；雾团守护 / aura；只播放表现，命中由固定逻辑时钟结算 |

### A.2 新制图形逐项交付清单

本节全部是实施阶段必须制作的最终美术，不是已有文件。本轮文档没有生成这些图。SVG 是可直接渲染的正式二维素材；要求匹配原包轮廓、配色和视觉质感，不接受纯色矩形、文字牌或 TODO 占位。若采用生成的 PNG 替代，保持 ID、画布、用途不变并同步清单、许可与哈希。

| 新素材 ID | 交付目标 | 画布 | 阶段与画面要求 |
| --- | --- | --- | --- |
| scene_garden_01 | res://assets/garden_guard/scene_garden_01.svg | 960×540 | S1；完整暖色菜园场景；土面、篱笆、草丛、远景；不能画入可点按钮或固定文字 |
| road_overlay_01 | res://assets/garden_guard/road_overlay_01.svg | 960×540 | S1；M01两条真实路径的透明道路图层，与数据折线完全对齐 |
| granary | res://assets/garden_guard/granary.svg | 128×128 | S1；圆润萝卜仓，终点与受守护目标，能辨认入口 |
| guard_pad | res://assets/garden_guard/guard_pad.svg | 96×64 | S1；可落位的守护草垫；以不同程序描边表达有效和无效 |
| desktop_island | res://assets/garden_guard/desktop_island.svg | 480×240 | S1；透明边缘小营地，放得下兔子、一田和一个守护位 |
| food_bowl | res://assets/garden_guard/food_bowl.svg | 96×64 | S1；有辨识度的食物碗，不是英文骰袋或金币框 |
| rest_mat | res://assets/garden_guard/rest_mat.svg | 128×64 | S1；兔子睡垫，静态不暗示额外数值 |
| hand_icon | res://assets/garden_guard/hand_icon.svg | 32×32 | S1；摸摸操作手形 |
| heart_icon | res://assets/garden_guard/heart_icon.svg | 32×32 | S1；陪伴与开心反应 |
| shield_icon | res://assets/garden_guard/shield_icon.svg | 32×32 | S1；萝卜仓保护与一次桌边护盾 |
| attack_icon | res://assets/garden_guard/attack_icon.svg | 32×32 | S1；伤害与攻击角色标识 |
| heal_icon | res://assets/garden_guard/heal_icon.svg | 32×32 | S1；治疗角色与回复标识，不替代文字数量 |
| supply_satchel | res://assets/garden_guard/supply_satchel.svg | 64×64 | S1；营地补给小袋，与骰袋和货币明确区分 |
| retreat_icon | res://assets/garden_guard/retreat_icon.svg | 32×32 | S1；退出当前出征的入口，须确认 |
| scene_garden_02 | res://assets/garden_guard/scene_garden_02.svg | 960×540 | S2；M02完整场地，延续M01色彩与视角，不预画道路 |
| road_overlay_02 | res://assets/garden_guard/road_overlay_02.svg | 960×540 | S2；M02真实折线道路透明层，跟随同一坐标变换 |
| scene_garden_03 | res://assets/garden_guard/scene_garden_03.svg | 960×540 | S2；M03完整场地，延续M01色彩与视角，不预画道路 |
| road_overlay_03 | res://assets/garden_guard/road_overlay_03.svg | 960×540 | S2；M03真实折线道路透明层，跟随同一坐标变换 |
| slow_icon | res://assets/garden_guard/slow_icon.svg | 32×32 | S2；减速状态 |
| range_icon | res://assets/garden_guard/range_icon.svg | 32×32 | S2；远程与攻击范围 |
| armor_icon | res://assets/garden_guard/armor_icon.svg | 32×32 | S2；硬壳史莱姆的护甲徽记 |
| rapid_icon | res://assets/garden_guard/rapid_icon.svg | 32×32 | S2；卷球来客的加速状态 |
| leaf_projectile | res://assets/garden_guard/leaf_projectile.svg | 32×16 | S2；长颈哨兵的叶片投射表现 |
| camp_decor_01 | res://assets/garden_guard/camp_decor_01.svg | 128×128 | S2；小花盆；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_02 | res://assets/garden_guard/camp_decor_02.svg | 128×128 | S2；蘑菇灯；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_03 | res://assets/garden_guard/camp_decor_03.svg | 128×128 | S2；矮木牌；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_04 | res://assets/garden_guard/camp_decor_04.svg | 128×128 | S2；小风车；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_05 | res://assets/garden_guard/camp_decor_05.svg | 128×128 | S2；圆坐垫；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_06 | res://assets/garden_guard/camp_decor_06.svg | 128×128 | S2；篱笆花环；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_07 | res://assets/garden_guard/camp_decor_07.svg | 128×128 | S2；挂旗；纯外观，可点触播放摆动；不增加战力 |
| camp_decor_08 | res://assets/garden_guard/camp_decor_08.svg | 128×128 | S2；菜园奖杯；纯外观，可点触播放摆动；不增加战力 |

### A.3 SpriteFrames 逐动画调用清单

所有帧条按从左到右切片，margin 为零。单格姿势不能伪称多帧动作；帧率为首轮制作参数，业务命中时机独立。

资源目录统一为 res://assets/animations/garden_guard/，文件名严格为角色ID加.tres。七个文件分别是 bunny.tres、bigmouth.tres、healer.tres、slime.tres、armadillo.tres、longneck.tres、fog.tres。例如医师完整路径为 res://assets/animations/garden_guard/healer.tres。


| 角色 / 动画 | 来源别名 | 帧格与格数 | 播放规则 |
| --- | --- | --- | --- |
| bunny / idle | gg_bunny_idle | 128×64；4 格 | 4 FPS；循环 |
| bunny / sleep | gg_bunny_sleep | 128×64；6 格 | 4 FPS；循环 |
| bigmouth / idle | gg_bigmouth_idle | 128×128；2 格 | 4 FPS；循环 |
| bigmouth / move | gg_bigmouth_move | 128×128；2 格 | 6 FPS；循环 |
| bigmouth / attack | gg_bigmouth_attack | 128×128；2 格 | 6 FPS；单次 |
| bigmouth / hurt | gg_bigmouth_hurt | 128×128；1 格 | 4 FPS；单次 |
| healer / idle | gg_healer_idle | 128×128；2 格 | 4 FPS；循环 |
| healer / move | gg_healer_move | 128×128；2 格 | 6 FPS；循环 |
| healer / attack | gg_healer_attack | 128×128；2 格 | 6 FPS；单次 |
| healer / hurt | gg_healer_hurt | 128×128；1 格 | 4 FPS；单次 |
| healer / heal | gg_healer_heal | 128×128；5 格 | 8 FPS；单次 |
| slime / idle | gg_slime_idle | 128×128；3 格 | 4 FPS；循环 |
| slime / move | gg_slime_move | 128×128；2 格 | 6 FPS；循环 |
| slime / attack | gg_slime_attack | 128×128；6 格 | 8 FPS；单次 |
| slime / hurt | gg_slime_hurt | 128×128；2 格 | 6 FPS；单次 |
| armadillo / idle | gg_armadillo_idle | 128×128；3 格 | 4 FPS；循环 |
| armadillo / move | gg_armadillo_move | 128×128；2 格 | 8 FPS；循环 |
| armadillo / attack | gg_armadillo_attack | 128×128；5 格 | 8 FPS；单次 |
| armadillo / hurt | gg_armadillo_hurt | 128×128；1 格 | 4 FPS；单次 |
| armadillo / curl | gg_armadillo_curl | 128×128；6 格 | 8 FPS；单次 |
| armadillo / curled | gg_armadillo_curled | 128×128；2 格 | 4 FPS；循环 |
| longneck / idle | gg_longneck_idle | 128×128；2 格 | 4 FPS；循环 |
| longneck / move | gg_longneck_move | 128×128；2 格 | 6 FPS；循环 |
| longneck / attack | gg_longneck_attack | 128×128；1 格 | 4 FPS；单次 |
| longneck / hurt | gg_longneck_hurt | 128×128；1 格 | 4 FPS；单次 |
| fog / idle | gg_fog_idle | 128×128；2 格 | 4 FPS；循环 |
| fog / attack | gg_fog_attack | 128×128；2 格 | 6 FPS；单次 |
| fog / hurt | gg_fog_hurt | 128×128；2 格 | 4 FPS；单次 |
| fog / aura | gg_fog_aura | 128×128；2 格 | 4 FPS；循环 |
