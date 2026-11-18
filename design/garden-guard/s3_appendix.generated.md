## 附录 A 可执行的数据明细

本附录与s3_plan.json同源；所有数值是首测起点，尚未进行S3可解性验证。

### A.1 M01守位

原有前4个索引保持不变，新增只追加。上场上限4人。
1号(430,155)；2号(430,385)；3号(630,270)；4号(760,270)；5号(230,180)；6号(120,465)。
两路设施落点分别在各自路径总长度的60%处；点位按折线距离计算。

### A.2 M02守位

原有前6个索引保持不变，新增只追加。上场上限5人。
1号(280,145)；2号(370,220)；3号(525,385)；4号(590,300)；5号(720,270)；6号(850,270)；7号(460,185)；8号(330,495)。
两路设施落点分别在各自路径总长度的12%处；点位按折线距离计算。

### A.3 M03守位

原有前6个索引保持不变，新增只追加。上场上限5人。
1号(420,150)；2号(420,390)；3号(620,200)；4号(620,340)；5号(760,250)；6号(860,290)；7号(130,175)；8号(130,365)；9号(530,125)；10号(530,415)。
两路设施落点分别在各自路径总长度的25%处；点位按折线距离计算。

### A.4 挑战关逐波队列

括号内依次为来客ID、路号、出现秒；时间从本波开始计算，时间戳等于逻辑帧除以20。

C01 孢子小试：M01，通关L03后开放，最多4人，生命倍率1.05。
- 第1波，共8只：(slime,路0,0s)；(slime,路0,0.4s)；(armadillo,路1,4s)；(slime,路1,4.4s)；(slime,路0,8s)；(armadillo,路0,8.4s)；(slime,路1,12s)；(slime,路1,12.4s)。
- 第2波，共10只：(slime,路1,0s)；(armadillo,路1,0.4s)；(slime,路0,4s)；(slime,路0,4.4s)；(armadillo,路1,8s)；(slime,路1,8.4s)；(slime,路0,12s)；(armadillo,路0,12.4s)；(slime,路1,16s)；(slime,路1,16.4s)。
- 第3波，共12只：(armadillo,路0,0s)；(slime,路0,0.4s)；(slime,路1,4s)；(armadillo,路1,4.4s)；(slime,路0,8s)；(slime,路0,8.4s)；(armadillo,路1,12s)；(slime,路1,12.4s)；(slime,路0,16s)；(armadillo,路0,16.4s)；(slime,路1,20s)；(slime,路1,20.4s)。
- 第4波，共14只：(slime,路1,0s)；(slime,路1,0.4s)；(armadillo,路0,4s)；(slime,路0,4.4s)；(slime,路1,8s)；(armadillo,路1,8.4s)；(slime,路0,12s)；(slime,路0,12.4s)；(armadillo,路1,16s)；(slime,路1,16.4s)；(slime,路0,20s)；(armadillo,路0,20.4s)；(slime,路1,24s)；(slime,路1,24.4s)。

C02 两路合拍：M02，通关L06后开放，最多5人，生命倍率1.2。
- 第1波，共10只：(armadillo,路0,0s)；(roller,路0,0.4s)；(slime,路1,3.5s)；(shell_slime,路1,3.9s)；(armadillo,路0,7s)；(roller,路0,7.4s)；(slime,路1,10.5s)；(shell_slime,路1,10.9s)；(armadillo,路0,14s)；(roller,路0,14.4s)。
- 第2波，共12只：(roller,路1,0s)；(slime,路1,0.4s)；(shell_slime,路0,3.5s)；(armadillo,路0,3.9s)；(roller,路1,7s)；(slime,路1,7.4s)；(shell_slime,路0,10.5s)；(armadillo,路0,10.9s)；(roller,路1,14s)；(slime,路1,14.4s)；(shell_slime,路0,17.5s)；(armadillo,路0,17.9s)。
- 第3波，共14只：(slime,路0,0s)；(shell_slime,路0,0.4s)；(armadillo,路1,3.5s)；(roller,路1,3.9s)；(slime,路0,7s)；(shell_slime,路0,7.4s)；(armadillo,路1,10.5s)；(roller,路1,10.9s)；(slime,路0,14s)；(shell_slime,路0,14.4s)；(armadillo,路1,17.5s)；(roller,路1,17.9s)；(slime,路0,21s)；(shell_slime,路0,21.4s)。
- 第4波，共16只：(shell_slime,路1,0s)；(armadillo,路1,0.4s)；(roller,路0,3.5s)；(slime,路0,3.9s)；(shell_slime,路1,7s)；(armadillo,路1,7.4s)；(roller,路0,10.5s)；(slime,路0,10.9s)；(shell_slime,路1,14s)；(armadillo,路1,14.4s)；(roller,路0,17.5s)；(slime,路0,17.9s)；(shell_slime,路1,21s)；(armadillo,路1,21.4s)；(roller,路0,24.5s)；(slime,路0,24.9s)。

C03 四席守夜：M03，通关L09后开放，最多4人，生命倍率1.3。
- 第1波，共12只：(shell_slime,路0,0s)；(roller,路1,0.4s)；(armadillo,路0,3.2s)；(slime,路1,3.6s)；(shell_slime,路0,6.4s)；(roller,路1,6.8s)；(armadillo,路0,9.6s)；(slime,路1,10s)；(shell_slime,路0,12.8s)；(roller,路1,13.2s)；(armadillo,路0,16s)；(slime,路1,16.4s)。
- 第2波，共14只：(roller,路1,0s)；(armadillo,路0,0.4s)；(slime,路1,3.2s)；(shell_slime,路0,3.6s)；(roller,路1,6.4s)；(armadillo,路0,6.8s)；(slime,路1,9.6s)；(shell_slime,路0,10s)；(roller,路1,12.8s)；(armadillo,路0,13.2s)；(slime,路1,16s)；(shell_slime,路0,16.4s)；(roller,路1,19.2s)；(armadillo,路0,19.6s)。
- 第3波，共16只：(armadillo,路0,0s)；(slime,路1,0.4s)；(shell_slime,路0,3.2s)；(roller,路1,3.6s)；(armadillo,路0,6.4s)；(slime,路1,6.8s)；(shell_slime,路0,9.6s)；(roller,路1,10s)；(armadillo,路0,12.8s)；(slime,路1,13.2s)；(shell_slime,路0,16s)；(roller,路1,16.4s)；(armadillo,路0,19.2s)；(slime,路1,19.6s)；(shell_slime,路0,22.4s)；(roller,路1,22.8s)。
- 第4波，共18只：(slime,路1,0s)；(shell_slime,路0,0.4s)；(roller,路1,3.2s)；(armadillo,路0,3.6s)；(slime,路1,6.4s)；(shell_slime,路0,6.8s)；(roller,路1,9.6s)；(armadillo,路0,10s)；(slime,路1,12.8s)；(shell_slime,路0,13.2s)；(roller,路1,16s)；(armadillo,路0,16.4s)；(slime,路1,19.2s)；(shell_slime,路0,19.6s)；(roller,路1,22.4s)；(armadillo,路0,22.8s)；(slime,路1,25.6s)；(shell_slime,路0,26s)。

## 附录 B 新素材逐项交付与调用

全部为尚未制作的交付要求。PNG必须是真透明成品，SVG是正式原生图形。路径是计划目标，不代表文件已存在。

- s3_mushroom_idle：512×128，切格128×128、4格。蘑菇投手 idle；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/mushroom/idle.png。

- s3_mushroom_attack：768×128，切格128×128、6格。蘑菇投手 attack；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/mushroom/attack.png。

- s3_mushroom_hurt：256×128，切格128×128、2格。蘑菇投手 hurt；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/mushroom/hurt.png。

- s3_mushroom_celebrate：512×128，切格128×128、4格。蘑菇投手 celebrate；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/mushroom/celebrate.png。

- s3_mushroom_portrait：96×96。蘑菇投手头像，与动作同一角色。
目标：res://assets/garden_guard_s3/actors/mushroom/portrait.png。

- s3_bell_idle：512×128，切格128×128、4格。铃铛团子 idle；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/bell/idle.png。

- s3_bell_attack：768×128，切格128×128、6格。铃铛团子 attack；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/bell/attack.png。

- s3_bell_hurt：256×128，切格128×128、2格。铃铛团子 hurt；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/bell/hurt.png。

- s3_bell_celebrate：512×128，切格128×128、4格。铃铛团子 celebrate；透明横条，固定造型与脚底，不把镜像计为新动作。
目标：res://assets/garden_guard_s3/actors/bell/celebrate.png。

- s3_bell_portrait：96×96。铃铛团子头像，与动作同一角色。
目标：res://assets/garden_guard_s3/actors/bell/portrait.png。

- s3_spore_projectile：64×64。一颗柔和浅粉孢子，飞行轨迹仅负责表现。
目标：res://assets/garden_guard_s3/fx/spore_projectile.png。

- s3_spore_burst：512×128，切格128×128、4格。四格孢子散开；只表达一次已结算范围攻击。
目标：res://assets/garden_guard_s3/fx/spore_burst.png。

- s3_bell_wave：512×128，切格128×128、4格。四格浅金音波，透明柔边，无伤害含义。
目标：res://assets/garden_guard_s3/fx/bell_wave.png。

- s3_haste_mark：32×32。短时加速标记，与护甲、减速清晰区分。
目标：res://assets/garden_guard_s3/fx/haste_mark.png。

- s3_splash_icon：32×32。范围攻击图标。
目标：res://assets/garden_guard_s3/ui/splash_icon.svg。

- s3_haste_icon：32×32。节拍辅助图标。
目标：res://assets/garden_guard_s3/ui/haste_icon.svg。

- s3_root_ready：96×64。缠脚草环待触发。
目标：res://assets/garden_guard_s3/facilities/root_ready.svg。

- s3_root_used：96×64。草环已经展开，不可再次触发。
目标：res://assets/garden_guard_s3/facilities/root_used.svg。

- s3_pod_ready：96×64。豆荚陷阱待触发。
目标：res://assets/garden_guard_s3/facilities/pod_ready.svg。

- s3_pod_used：96×64。豆荚打开后的已使用状态。
目标：res://assets/garden_guard_s3/facilities/pod_used.svg。

- s3_facility_socket：96×64。设施落点，与守卫草垫不同形状。
目标：res://assets/garden_guard_s3/facilities/socket.svg。

- s3_badge_c01：64×64。孢子纪念章，无文字烘焙。
目标：res://assets/garden_guard_s3/ui/badge_c01.svg。

- s3_badge_c02：64×64。铃铛纪念章，无文字烘焙。
目标：res://assets/garden_guard_s3/ui/badge_c02.svg。

- s3_badge_c03：64×64。守夜纪念章，无文字烘焙。
目标：res://assets/garden_guard_s3/ui/badge_c03.svg。

- s3_desktop_island：480×240。沿用原岛风格重新留出三个摆件位；透明边缘，保留互动区域。
目标：res://assets/garden_guard_s3/desktop/island.svg。

### B.1 角色与特效动画资源

- mushroom：res://assets/animations/garden_guard/s3/mushroom.tres。idle→s3_mushroom_idle，4格，4FPS，循环；attack→s3_mushroom_attack，6格，8FPS，单次；hurt→s3_mushroom_hurt，2格，8FPS，单次；celebrate→s3_mushroom_celebrate，4格，6FPS，单次。
- bell：res://assets/animations/garden_guard/s3/bell.tres。idle→s3_bell_idle，4格，4FPS，循环；attack→s3_bell_attack，6格，8FPS，单次；hurt→s3_bell_hurt，2格，8FPS，单次；celebrate→s3_bell_celebrate，4格，6FPS，单次。
- res://assets/animations/garden_guard/s3/fx_spore_burst.tres：play→s3_spore_burst，4格128×128，12FPS，单次；没有业务回调。
- res://assets/animations/garden_guard/s3/fx_bell_wave.tres：play→s3_bell_wave，4格128×128，12FPS，单次；没有业务回调。

### B.2 声音

- res://assets/audio/s3/spore_pop.wav：原创短音效；默认跟随主音量，桌边遵守静音。
- res://assets/audio/s3/bell_chime.wav：原创短音效；默认跟随主音量，桌边遵守静音。
- res://assets/audio/s3/root_rustle.wav：原创短音效；默认跟随主音量，桌边遵守静音。
- res://assets/audio/s3/pod_snap.wav：原创短音效；默认跟随主音量，桌边遵守静音。
