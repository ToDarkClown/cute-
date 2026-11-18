## 附录 A 天赋、改造与敌人数据

以下与s4_plan.json同源；数值为首测值，尚未做S4游戏验证。

- first_shield／安心开场：守护分支，解锁花费0点，前置无。每波开场给予实体ID最小的存活大嘴4点护盾，护盾全局上限6。

- overflow_shield／药香成盾：守护分支，解锁花费1点，前置first_shield。医师溢出治疗转护盾，最多6；缺血优先，其次允许给未满盾的满血伙伴积盾。

- rally／同伴接力：守护分支，解锁花费1点，前置first_shield。每波首位守卫退场后，下一逻辑帧给其余存活守卫3点护盾，仅一次。

- granary_rescue／守仓应援：守护分支，解锁花费1点，前置first_shield。每场首次仓库实际损失生命后获得2筹备粮，护盾吸收不触发。

- first_harvest／头茬好收成：丰收分支，解锁花费0点，前置无。本场第一次主田收获额外1粮，初始成熟萝卜也计入。

- rotation／轮作小窍门：丰收分支，解锁花费1点，前置first_harvest。同一田格本次与上次收获作物不同则额外1粮；第一茬无轮作奖励。

- stored_grain／留粮有余：丰收分支，解锁花费1点，前置first_harvest。成功过波且当时存粮至少4时额外1粮，每场最多触发2次。

- early_sprout／早醒幼芽：丰收分支，解锁花费1点，前置first_harvest。本场首次实际播种的主田作物立即成长1格，仅一次；叶菜可当场成熟。

- refund／巧手回收：巧匠分支，解锁花费0点，前置无。成功过波后，每件未触发的设施返还1筹备粮，仍清空设施。

- discount／轻装机关：巧匠分支，解锁花费1点，前置refund。每场第一件带入实战的设施少付1粮，至少付1；准备取消按实付退回，折扣在开波时锁定一次。

- pod_afterglow／豆荚余韵：巧匠分支，解锁花费1点，前置refund。豆荚触发后留下半径70、持续40帧的20%减速区，与其他减速取最大值。

- extra_command／多一声叮嘱：巧匠分支，解锁花费1点，前置refund。本场共享主动指令总次数2变3，不改变单次效果。

### A.1 六种互斥改造

- bigmouth_bastion／护田架势（bigmouth）：阻挡容量+1、最多2，基础攻击伤害-1；使达到上限的原阻挡升级不进入候选。
- bigmouth_counter／回弹架势（bigmouth）：实际受普通敌人伤害后对该来源反击2点，内置20帧冷却；反击不再触发反击，普通攻击伤害-1。
- mushroom_chain／连锁孢子（mushroom）：正常攻击击退主目标时，下步额外爆散2伤害、半径54、最多3目标；每次原攻击只触发一次，不能继续连锁。
- mushroom_mycelium／菌丝小毯（mushroom）：普通伤害4变3，爆散点留下半径60、持续40帧、20%减速地毯；每位投手最多保留最新一块。
- bell_resonance／紧凑节拍（bell）：间隔倍率0.8变0.7、持续40帧、脉冲间隔60帧，受益人数最多2；允许原人数升级使上限变3。
- bell_calm／安抚铃声（bell）：替代攻速增益，每60帧给范围内最多3名其他非铃铛存活守卫3点护盾，上限6；缺盾优先，允许医师受益。

- sprout_slime／花苞史莱姆：基础生命18、速度30、攻击2、间隔20逻辑帧、漏菜1。被击退后下一帧分裂两只小团子；漏菜不分裂，每条谱系只分裂一代。

- herb_snail／药篓蜗牛：基础生命20、速度26、攻击1、间隔40逻辑帧、漏菜1。每60帧给范围内最多两名受伤同伴各回复3，排除自己和其他药篓蜗牛，按生命比例和ID排序。

- burrow_mole／掘地小鼹鼠：基础生命16、速度35、攻击2、间隔24逻辑帧、漏菜2。地上至35%处警示1秒；未被阻挡才钻地，地下至65%处钻出1秒后继续地上；每生只钻一次。

- slimelet／小花苞团子：基础生命6、速度42、攻击1、间隔20逻辑帧、漏菜1。仅由花苞分裂产生，用父族图像缩小，不是额外物种；关卡生命倍率只作用一次。

## 附录 B 十二关队列与变体

完整57波逐只出场表存于s4_plan.json的levels；不在运行时临时猜队列。变体按正文确定规则从基准队列派生，开战预告展示派生后的真实队列。

### L01 第一夜的小院

M01，3波，上限4人，生命倍率1。
- 第1波共2个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第2波共3个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第3波共5个预定来客，新行为：无。分裂子体不计入预定来客数。

### L02 错开的来客

M01，4波，上限4人，生命倍率1。
- 第1波共6个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第2波共7个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第3波共8个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第4波共9个预定来客，新行为：sprout_slime／路0／0秒。分裂子体不计入预定来客数。

### L03 远处的守望

M01，5波，上限4人，生命倍率1。
- 第1波共6个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第2波共7个预定来客，新行为：herb_snail／路1／25.2秒。分裂子体不计入预定来客数。
- 第3波共8个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第4波共9个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第5波共10个预定来客，新行为：无。分裂子体不计入预定来客数。

### L04 竹篱弯道

M02，4波，上限5人，生命倍率1.15。
- 第1波共7个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第2波共8个预定来客，新行为：burrow_mole／路0／0秒。分裂子体不计入预定来客数。
- 第3波共9个预定来客，新行为：无。分裂子体不计入预定来客数。
- 第4波共10个预定来客，新行为：无。分裂子体不计入预定来客数。

### L05 先收哪畦菜

M02，5波，上限5人，生命倍率1.15。
- 第1波共7个预定来客，新行为：sprout_slime／路0／7.8秒。分裂子体不计入预定来客数。
- 第2波共8个预定来客，新行为：sprout_slime／路1／7.6秒；burrow_mole／路0／19秒；herb_snail／路0／26.6秒。分裂子体不计入预定来客数。
- 第3波共9个预定来客，新行为：sprout_slime／路1／11.1秒；burrow_mole／路0／22.2秒。分裂子体不计入预定来客数。
- 第4波共10个预定来客，新行为：sprout_slime／路0／10.8秒；burrow_mole／路1／21.6秒；herb_snail／路0／32.4秒。分裂子体不计入预定来客数。
- 第5波共11个预定来客，新行为：sprout_slime／路1／10.5秒；burrow_mole／路1／24.5秒。分裂子体不计入预定来客数。

### L06 两路都要顾

M02，6波，上限5人，生命倍率1.15。
- 第1波共8个预定来客，新行为：sprout_slime／路1／7.4秒；herb_snail／路0／25.9秒。分裂子体不计入预定来客数。
- 第2波共9个预定来客，新行为：sprout_slime／路1／10.8秒；burrow_mole／路0／21.6秒。分裂子体不计入预定来客数。
- 第3波共10个预定来客，新行为：sprout_slime／路0／10.5秒；burrow_mole／路1／21秒；herb_snail／路0／31.5秒。分裂子体不计入预定来客数。
- 第4波共11个预定来客，新行为：sprout_slime／路1／10.2秒；burrow_mole／路1／23.8秒。分裂子体不计入预定来客数。
- 第5波共12个预定来客，新行为：sprout_slime／路1／13.2秒；burrow_mole／路1／26.4秒；herb_snail／路0／36.3秒。分裂子体不计入预定来客数。
- 第6波共12个预定来客，新行为：sprout_slime／路0／12.8秒；burrow_mole／路0／25.6秒。分裂子体不计入预定来客数。

### L07 合流前的选择

M03，5波，上限5人，生命倍率1.25。
- 第1波共8个预定来客，新行为：sprout_slime／路0／7秒。分裂子体不计入预定来客数。
- 第2波共9个预定来客，新行为：sprout_slime／路0／10.2秒；burrow_mole／路1／20.4秒；herb_snail／路1／27.2秒。分裂子体不计入预定来客数。
- 第3波共10个预定来客，新行为：sprout_slime／路1／9.9秒；burrow_mole／路0／19.8秒。分裂子体不计入预定来客数。
- 第4波共11个预定来客，新行为：sprout_slime／路0／9.6秒；burrow_mole／路0／22.4秒；herb_snail／路1／32秒。分裂子体不计入预定来客数。
- 第5波共12个预定来客，新行为：sprout_slime／路0／12.4秒；burrow_mole／路0／24.8秒。分裂子体不计入预定来客数。

### L08 硬壳与快脚

M03，6波，上限5人，生命倍率1.25。
- 第1波共9个预定来客，新行为：sprout_slime／路0／9.9秒；herb_snail／路1／26.4秒。分裂子体不计入预定来客数。
- 第2波共10个预定来客，新行为：sprout_slime／路1／9.6秒；burrow_mole／路0／19.2秒。分裂子体不计入预定来客数。
- 第3波共11个预定来客，新行为：sprout_slime／路0／9.3秒；burrow_mole／路0／21.7秒；herb_snail／路1／31秒。分裂子体不计入预定来客数。
- 第4波共12个预定来客，新行为：sprout_slime／路0／12秒；burrow_mole／路0／24秒。分裂子体不计入预定来客数。
- 第5波共12个预定来客，新行为：sprout_slime／路1／11.6秒；burrow_mole／路1／23.2秒；herb_snail／路0／31.9秒。分裂子体不计入预定来客数。
- 第6波共12个预定来客，新行为：sprout_slime／路0／11.2秒；burrow_mole／路0／22.4秒。分裂子体不计入预定来客数。

### L09 守住最后一夜

M03，7波，上限5人，生命倍率1.25。
- 第1波共9个预定来客，新行为：sprout_slime／路1／9.3秒。分裂子体不计入预定来客数。
- 第2波共10个预定来客，新行为：sprout_slime／路0／9秒；burrow_mole／路1／18秒；herb_snail／路0／27秒。分裂子体不计入预定来客数。
- 第3波共11个预定来客，新行为：sprout_slime／路1／8.7秒；burrow_mole／路1／20.3秒。分裂子体不计入预定来客数。
- 第4波共12个预定来客，新行为：sprout_slime／路1／11.2秒；burrow_mole／路1／22.4秒；herb_snail／路0／30.8秒。分裂子体不计入预定来客数。
- 第5波共12个预定来客，新行为：sprout_slime／路0／10.8秒；burrow_mole／路0／21.6秒。分裂子体不计入预定来客数。
- 第6波共12个预定来客，新行为：sprout_slime／路1／10.4秒；burrow_mole／路1／20.8秒；herb_snail／路0／28.6秒。分裂子体不计入预定来客数。
- 第7波共12个预定来客，新行为：sprout_slime／路0／10秒；burrow_mole／路0／20秒。分裂子体不计入预定来客数。

### C01 孢子小试

M01，4波，上限4人，生命倍率1.05。
- 第1波共8个预定来客，新行为：sprout_slime／路0／0秒；sprout_slime／路1／4秒；sprout_slime／路0／8秒。分裂子体不计入预定来客数。
- 第2波共10个预定来客，新行为：sprout_slime／路1／0秒；sprout_slime／路0／4.4秒；sprout_slime／路1／8.4秒。分裂子体不计入预定来客数。
- 第3波共12个预定来客，新行为：sprout_slime／路0／0秒；sprout_slime／路0／8秒；sprout_slime／路1／12秒。分裂子体不计入预定来客数。
- 第4波共14个预定来客，新行为：sprout_slime／路1／0秒；sprout_slime／路1／8秒；sprout_slime／路0／12.4秒。分裂子体不计入预定来客数。

### C02 两路合拍

M02，4波，上限5人，生命倍率1.2。
- 第1波共10个预定来客，新行为：sprout_slime／路1／3.9秒；herb_snail／路0／14.4秒。分裂子体不计入预定来客数。
- 第2波共12个预定来客，新行为：sprout_slime／路1／7秒；burrow_mole／路1／14秒。分裂子体不计入预定来客数。
- 第3波共14个预定来客，新行为：sprout_slime／路0／7秒；burrow_mole／路0／14.4秒；herb_snail／路0／21.4秒。分裂子体不计入预定来客数。
- 第4波共16个预定来客，新行为：sprout_slime／路1／7.4秒；burrow_mole／路0／17.5秒。分裂子体不计入预定来客数。

### C03 四席守夜

M03，4波，上限4人，生命倍率1.3。
- 第1波共12个预定来客，新行为：sprout_slime／路0／6.4秒。分裂子体不计入预定来客数。
- 第2波共14个预定来客，新行为：sprout_slime／路1／6.4秒；burrow_mole／路0／13.2秒；herb_snail／路0／19.6秒。分裂子体不计入预定来客数。
- 第3波共16个预定来客，新行为：sprout_slime／路1／6.8秒；burrow_mole／路0／16秒。分裂子体不计入预定来客数。
- 第4波共18个预定来客，新行为：sprout_slime／路1／9.6秒；burrow_mole／路1／19.2秒；herb_snail／路0／26秒。分裂子体不计入预定来客数。

## 附录 C 十八条心愿与六位访客

亲密阶段仅推进收藏和故事；正文规定的交付与互动都完成后，用户主动领取一次奖励。

### wish_bigmouth_1 第一颗小萝卜

伙伴bigmouth，前置无；材料root×1，互动pet一次；奖励s4_photo_bigmouth（photo）。
心愿：想和你一起收下第一颗小萝卜。
完成故事：大嘴把萝卜摆得端端正正，留了最嫩的叶子给你。

### wish_bigmouth_2 把小院招呼好

伙伴bigmouth，前置wish_bigmouth_1；材料root×2，互动visitor一次；奖励s4_hanging_bigmouth（hanging）。
心愿：备两颗萝卜，再和一位来客打个招呼。
完成故事：它认真练了三遍欢迎词，最后只是害羞地挥了挥手。

### wish_bigmouth_3 两种叶子的颜色

伙伴bigmouth，前置wish_bigmouth_2；材料root×1、leaf×1，互动feed一次；奖励s4_theme_bigmouth（theme）。
心愿：想看看萝卜叶和叶菜，再一起吃点东西。
完成故事：它发现叶子的绿也有深浅，小院忽然多了一种颜色。

### wish_healer_1 露水药香

伙伴healer，前置无；材料leaf×1，互动water一次；奖励s4_photo_healer（photo）。
心愿：想看一株认真浇过水的叶菜。
完成故事：医师把叶上的露珠记进小册子，说今天的风很温柔。

### wish_healer_2 给叶子一个拥抱

伙伴healer，前置wish_healer_1；材料leaf×2，互动pet一次；奖励s4_hanging_healer（hanging）。
心愿：准备两份叶菜，再轻轻摸摸我吧。
完成故事：它把药草分成小束，每一束都系着一根软软的细绳。

### wish_healer_3 豆荚里的小秘密

伙伴healer，前置wish_healer_2；材料leaf×1、bean×1，互动visitor一次；奖励s4_theme_healer（theme）。
心愿：想把叶菜与豆荚带给来访的朋友看看。
完成故事：朋友没有受伤，医师还是替它整理好了歪掉的叶帽。

### wish_longneck_1 望远的午后

伙伴longneck，前置无；材料leaf×1，互动pet一次；奖励s4_photo_longneck（photo）。
心愿：想和你一起看看长高的叶菜。
完成故事：长颈说篱笆外有一朵小云，形状刚好像一片叶子。

### wish_longneck_2 篱笆边的来信

伙伴longneck，前置wish_longneck_1；材料root×1、leaf×1，互动visitor一次；奖励s4_hanging_longneck（hanging）。
心愿：备一份萝卜和叶菜，等个朋友来聊聊天。
完成故事：它把朋友的留言挂在篱笆上，风一吹便轻轻摆动。

### wish_longneck_3 慢慢嚼一颗豆

伙伴longneck，前置wish_longneck_2；材料bean×2，互动feed一次；奖励s4_theme_longneck（theme）。
心愿：想收两份毛豆，再慢慢吃点东西。
完成故事：它第一次没有望远方，安安静静陪你坐到了日落。

### wish_fog_1 给云团摸摸头

伙伴fog，前置无；材料bean×1，互动pet一次；奖励s4_photo_fog（photo）。
心愿：想收一份毛豆，再让云团靠近一点。
完成故事：雾团把一小片阴凉留在你手边，像一把很轻的伞。

### wish_fog_2 雾里的脚印

伙伴fog，前置wish_fog_1；材料leaf×1、bean×1，互动visitor一次；奖励s4_hanging_fog（hanging）。
心愿：想给来客看看雾里长出的两种菜。
完成故事：离开的脚印很快散了，问候却留在了小院里。

### wish_fog_3 晨露小园

伙伴fog，前置wish_fog_2；材料root×1、bean×1，互动water一次；奖励s4_theme_fog（theme）。
心愿：备萝卜和毛豆，再给一株菜浇点水。
完成故事：晨光透过它软软的边缘，每一滴水都亮了一会儿。

### wish_mushroom_1 一株小叶菜

伙伴mushroom，前置无；材料leaf×1，互动water一次；奖励s4_photo_mushroom（photo）。
心愿：想看你浇水后慢慢长大的叶菜。
完成故事：蘑菇认真量了叶子的高度，最后用帽沿比了个小记号。

### wish_mushroom_2 豆荚小点心

伙伴mushroom，前置wish_mushroom_1；材料root×1、bean×1，互动feed一次；奖励s4_hanging_mushroom（hanging）。
心愿：想收萝卜与毛豆，再一起吃一口点心。
完成故事：它只抖出了一粒小孢子，说这是今天的庆祝烟花。

### wish_mushroom_3 蘑菇帽下的座位

伙伴mushroom，前置wish_mushroom_2；材料leaf×1、bean×1，互动visitor一次；奖励s4_theme_mushroom（theme）。
心愿：想邀请一位朋友坐到帽沿旁边。
完成故事：朋友说这里很舒服，蘑菇就把帽子又轻轻撑开一点。

### wish_bell_1 豆荚的节拍

伙伴bell，前置无；材料bean×1，互动pet一次；奖励s4_photo_bell（photo）。
心愿：想听毛豆落进小篮子的声音，再摸摸我。
完成故事：铃铛把那一声轻响记成了今天最短的一首曲子。

### wish_bell_2 招呼声合奏

伙伴bell，前置wish_bell_1；材料root×1、leaf×1，互动visitor一次；奖励s4_hanging_bell（hanging）。
心愿：备萝卜和叶菜，再和来客说句话。
完成故事：它等大家都说完，才摇出一个轻轻的收尾音。

### wish_bell_3 慢慢来的晚风

伙伴bell，前置wish_bell_2；材料bean×2，互动feed一次；奖励s4_theme_bell（theme）。
心愿：想收两份毛豆，再陪你慢慢吃点东西。
完成故事：最后一声铃响停下后，风还替它把曲子往后唱了一点。

- visitor_slime／闻着菜香的小团子：小团子在田边停住，想知道萝卜为什么这么香。可打招呼、赠送root一份或请它下次再来；赠送后的额外回信：它留下一片弯弯的小叶子。

- visitor_armadillo／带着土团的朋友：犰狳滚来一颗圆土团，说这是它找到的小礼物。可打招呼、赠送leaf一份或请它下次再来；赠送后的额外回信：下次会帮你把土团捏得更圆。

- visitor_sprout／帽上开花的小客人：小花苞想比较帽上的叶子与田里的叶子。可打招呼、赠送leaf一份或请它下次再来；赠送后的额外回信：两片叶子都被它小心收藏。

- visitor_snail／不着急的药篓：蜗牛来问今天的叶菜长得好不好。可打招呼、赠送leaf一份或请它下次再来；赠送后的额外回信：它带走的是一份放心。

- visitor_mole／探出头的小鼹鼠：鼹鼠捧着一个空豆荚，想知道里面原来装着什么。可打招呼、赠送bean一份或请它下次再来；赠送后的额外回信：它保证先敲敲地面再来拜访。

- visitor_bunny／送信的团子兔：团子兔带来一封只有小脚印的信。可打招呼、赠送root一份或请它下次再来；赠送后的额外回信：下次想收到你的画。

## 附录 D 七十八项新增图像与七个音效

全部标为required_not_created；以下是正式成品要求，不是已生成文件。原110图和15 WAV不改写。角色源画布128×128，横条从左到右；无预览APNG或烘焙文字。

- s4_sprout_slime_idle：512×128。花苞史莱姆 idle，固定脚底；小团子复用父族缩放且不播放split。
目标：res://assets/garden_guard_s4/actors/sprout_slime/idle.png

- s4_sprout_slime_move：512×128。花苞史莱姆 move，固定脚底；小团子复用父族缩放且不播放split。
目标：res://assets/garden_guard_s4/actors/sprout_slime/move.png

- s4_sprout_slime_attack：512×128。花苞史莱姆 attack，固定脚底；小团子复用父族缩放且不播放split。
目标：res://assets/garden_guard_s4/actors/sprout_slime/attack.png

- s4_sprout_slime_hurt：256×128。花苞史莱姆 hurt，固定脚底；小团子复用父族缩放且不播放split。
目标：res://assets/garden_guard_s4/actors/sprout_slime/hurt.png

- s4_sprout_slime_split：512×128。花苞史莱姆 split，固定脚底；小团子复用父族缩放且不播放split。
目标：res://assets/garden_guard_s4/actors/sprout_slime/split.png

- s4_sprout_slime_portrait：96×96。花苞史莱姆头像，预告、集火与访客册共用。
目标：res://assets/garden_guard_s4/actors/sprout_slime/portrait.png

- s4_herb_snail_idle：512×128。药篓蜗牛 idle，固定脚底；壳纹与药篓跨帧一致。
目标：res://assets/garden_guard_s4/actors/herb_snail/idle.png

- s4_herb_snail_move：512×128。药篓蜗牛 move，固定脚底；壳纹与药篓跨帧一致。
目标：res://assets/garden_guard_s4/actors/herb_snail/move.png

- s4_herb_snail_attack：512×128。药篓蜗牛 attack，固定脚底；壳纹与药篓跨帧一致。
目标：res://assets/garden_guard_s4/actors/herb_snail/attack.png

- s4_herb_snail_hurt：256×128。药篓蜗牛 hurt，固定脚底；壳纹与药篓跨帧一致。
目标：res://assets/garden_guard_s4/actors/herb_snail/hurt.png

- s4_herb_snail_heal：512×128。药篓蜗牛 heal，固定脚底；药篓叶片发光表示治疗。
目标：res://assets/garden_guard_s4/actors/herb_snail/heal.png

- s4_herb_snail_portrait：96×96。药篓蜗牛头像，预告、集火与访客册共用。
目标：res://assets/garden_guard_s4/actors/herb_snail/portrait.png

- s4_burrow_mole_idle：512×128。掘地小鼹鼠 idle，固定脚底；身形与软帽跨帧一致。
目标：res://assets/garden_guard_s4/actors/burrow_mole/idle.png

- s4_burrow_mole_move：512×128。掘地小鼹鼠 move，固定脚底；身形与软帽跨帧一致。
目标：res://assets/garden_guard_s4/actors/burrow_mole/move.png

- s4_burrow_mole_attack：512×128。掘地小鼹鼠 attack，固定脚底；身形与软帽跨帧一致。
目标：res://assets/garden_guard_s4/actors/burrow_mole/attack.png

- s4_burrow_mole_hurt：256×128。掘地小鼹鼠 hurt，固定脚底；身形与软帽跨帧一致。
目标：res://assets/garden_guard_s4/actors/burrow_mole/hurt.png

- s4_burrow_mole_dive：512×128。掘地小鼹鼠 dive，固定脚底；洞口和消失过程可辨认。
目标：res://assets/garden_guard_s4/actors/burrow_mole/dive.png

- s4_burrow_mole_burrow：512×128。掘地小鼹鼠 burrow，固定脚底；土堆表现地下移动。
目标：res://assets/garden_guard_s4/actors/burrow_mole/burrow.png

- s4_burrow_mole_emerge：512×128。掘地小鼹鼠 emerge，固定脚底；轻柔钻出且接回地上姿态。
目标：res://assets/garden_guard_s4/actors/burrow_mole/emerge.png

- s4_burrow_mole_portrait：96×96。掘地小鼹鼠头像，预告、集火与访客册共用。
目标：res://assets/garden_guard_s4/actors/burrow_mole/portrait.png

- s4_photo_bigmouth：384×256。大嘴在小院生活的原创插画，不烘焙文字，心愿第一阶段奖励。
目标：res://assets/garden_guard_s4/album/bigmouth.png

- s4_hanging_bigmouth：64×64。大嘴主题小挂饰，心愿第二阶段奖励，使用现有三装饰槽。
目标：res://assets/garden_guard_s4/camp/hanging_bigmouth.svg

- s4_theme_bigmouth：480×240。大嘴主题营地配色，保留现有岛形和热区，心愿第三阶段奖励。
目标：res://assets/garden_guard_s4/camp/island_bigmouth.svg

- s4_photo_healer：384×256。医师在小院生活的原创插画，不烘焙文字，心愿第一阶段奖励。
目标：res://assets/garden_guard_s4/album/healer.png

- s4_hanging_healer：64×64。医师主题小挂饰，心愿第二阶段奖励，使用现有三装饰槽。
目标：res://assets/garden_guard_s4/camp/hanging_healer.svg

- s4_theme_healer：480×240。医师主题营地配色，保留现有岛形和热区，心愿第三阶段奖励。
目标：res://assets/garden_guard_s4/camp/island_healer.svg

- s4_photo_longneck：384×256。长颈在小院生活的原创插画，不烘焙文字，心愿第一阶段奖励。
目标：res://assets/garden_guard_s4/album/longneck.png

- s4_hanging_longneck：64×64。长颈主题小挂饰，心愿第二阶段奖励，使用现有三装饰槽。
目标：res://assets/garden_guard_s4/camp/hanging_longneck.svg

- s4_theme_longneck：480×240。长颈主题营地配色，保留现有岛形和热区，心愿第三阶段奖励。
目标：res://assets/garden_guard_s4/camp/island_longneck.svg

- s4_photo_fog：384×256。雾团在小院生活的原创插画，不烘焙文字，心愿第一阶段奖励。
目标：res://assets/garden_guard_s4/album/fog.png

- s4_hanging_fog：64×64。雾团主题小挂饰，心愿第二阶段奖励，使用现有三装饰槽。
目标：res://assets/garden_guard_s4/camp/hanging_fog.svg

- s4_theme_fog：480×240。雾团主题营地配色，保留现有岛形和热区，心愿第三阶段奖励。
目标：res://assets/garden_guard_s4/camp/island_fog.svg

- s4_photo_mushroom：384×256。蘑菇在小院生活的原创插画，不烘焙文字，心愿第一阶段奖励。
目标：res://assets/garden_guard_s4/album/mushroom.png

- s4_hanging_mushroom：64×64。蘑菇主题小挂饰，心愿第二阶段奖励，使用现有三装饰槽。
目标：res://assets/garden_guard_s4/camp/hanging_mushroom.svg

- s4_theme_mushroom：480×240。蘑菇主题营地配色，保留现有岛形和热区，心愿第三阶段奖励。
目标：res://assets/garden_guard_s4/camp/island_mushroom.svg

- s4_photo_bell：384×256。铃铛在小院生活的原创插画，不烘焙文字，心愿第一阶段奖励。
目标：res://assets/garden_guard_s4/album/bell.png

- s4_hanging_bell：64×64。铃铛主题小挂饰，心愿第二阶段奖励，使用现有三装饰槽。
目标：res://assets/garden_guard_s4/camp/hanging_bell.svg

- s4_theme_bell：480×240。铃铛主题营地配色，保留现有岛形和热区，心愿第三阶段奖励。
目标：res://assets/garden_guard_s4/camp/island_bell.svg

- s4_fx_split_pop：512×128。温和花瓣分开，无死亡表情。
目标：res://assets/garden_guard_s4/fx/split_pop.png

- s4_fx_heal_leaf：512×128。敌方药篓蜗牛叶形治疗光，不与友方医师混淆。
目标：res://assets/garden_guard_s4/fx/heal_leaf.png

- s4_fx_burrow_dust：512×128。地洞粉尘与钻出提示。
目标：res://assets/garden_guard_s4/fx/burrow_dust.png

- s4_fx_shield_glint：512×128。护盾受击微光。
目标：res://assets/garden_guard_s4/fx/shield_glint.png

- s4_fx_rescue_leaf：512×128。救急萝卜轻柔恢复光。
目标：res://assets/garden_guard_s4/fx/rescue_leaf.png

- s4_talent_first_shield：32×32。安心开场的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_first_shield.svg

- s4_talent_overflow_shield：32×32。药香成盾的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_overflow_shield.svg

- s4_talent_rally：32×32。同伴接力的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_rally.svg

- s4_talent_granary_rescue：32×32。守仓应援的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_granary_rescue.svg

- s4_talent_first_harvest：32×32。头茬好收成的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_first_harvest.svg

- s4_talent_rotation：32×32。轮作小窍门的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_rotation.svg

- s4_talent_stored_grain：32×32。留粮有余的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_stored_grain.svg

- s4_talent_early_sprout：32×32。早醒幼芽的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_early_sprout.svg

- s4_talent_refund：32×32。巧手回收的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_refund.svg

- s4_talent_discount：32×32。轻装机关的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_discount.svg

- s4_talent_pod_afterglow：32×32。豆荚余韵的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_pod_afterglow.svg

- s4_talent_extra_command：32×32。多一声叮嘱的可辨图标。
目标：res://assets/garden_guard_s4/ui/talent_extra_command.svg

- s4_form_bigmouth_bastion：32×32。护田架势的互斥改造图标。
目标：res://assets/garden_guard_s4/ui/form_bigmouth_bastion.svg

- s4_form_bigmouth_counter：32×32。回弹架势的互斥改造图标。
目标：res://assets/garden_guard_s4/ui/form_bigmouth_counter.svg

- s4_form_mushroom_chain：32×32。连锁孢子的互斥改造图标。
目标：res://assets/garden_guard_s4/ui/form_mushroom_chain.svg

- s4_form_mushroom_mycelium：32×32。菌丝小毯的互斥改造图标。
目标：res://assets/garden_guard_s4/ui/form_mushroom_mycelium.svg

- s4_form_bell_resonance：32×32。紧凑节拍的互斥改造图标。
目标：res://assets/garden_guard_s4/ui/form_bell_resonance.svg

- s4_form_bell_calm：32×32。安抚铃声的互斥改造图标。
目标：res://assets/garden_guard_s4/ui/form_bell_calm.svg

- s4_command_focus：32×32。哨声集火，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/command_focus.svg

- s4_command_aid：32×32。救急萝卜，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/command_aid.svg

- s4_modifier_lean：32×32。紧凑筹备，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/modifier_lean.svg

- s4_modifier_rich：32×32。丰收忙碌，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/modifier_rich.svg

- s4_modifier_dual：32×32。两路齐来，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/modifier_dual.svg

- s4_elite_badge：32×32。精英星叶徽记，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/elite_badge.svg

- s4_focus_ring：32×32。被集火目标标记，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/focus_ring.svg

- s4_wish_card：32×32。伙伴心愿，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/wish_card.svg

- s4_album：32×32。伙伴相册，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/album.svg

- s4_auto_care：32×32。一格田托管，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/auto_care.svg

- s4_visitor_note：32×32。访客记录，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/visitor_note.svg

- s4_preset：32×32。布阵草案，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/preset.svg

- s4_report：32×32。波后战报，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/report.svg

- s4_speed：32×32。主战斗倍速，无烘焙文字。
目标：res://assets/garden_guard_s4/ui/speed.svg

- s4_seedling_healthy：96×96。独立任务幼苗健康状态，与生产田不混淆。
目标：res://assets/garden_guard_s4/objectives/seedling_healthy.svg

- s4_seedling_wilted：96×96。任务幼苗目标失败状态，柔和落叶，不造成主线强制失败。
目标：res://assets/garden_guard_s4/objectives/seedling_wilted.svg

- s4_mycelium_zone：128×128。菌丝小毯慢速区域，仅表现模型中的有限时效。
目标：res://assets/garden_guard_s4/fx/mycelium_zone.svg

### D.1 动画调用资源

- res://assets/animations/garden_guard/s4/sprout_slime.tres：idle→s4_sprout_slime_idle，4格／4FPS／循环；move→s4_sprout_slime_move，4格／6FPS／循环；attack→s4_sprout_slime_attack，4格／8FPS／单次；hurt→s4_sprout_slime_hurt，2格／8FPS／单次；split→s4_sprout_slime_split，4格／8FPS／单次。
- res://assets/animations/garden_guard/s4/herb_snail.tres：idle→s4_herb_snail_idle，4格／4FPS／循环；move→s4_herb_snail_move，4格／6FPS／循环；attack→s4_herb_snail_attack，4格／8FPS／单次；hurt→s4_herb_snail_hurt，2格／8FPS／单次；heal→s4_herb_snail_heal，4格／8FPS／单次。
- res://assets/animations/garden_guard/s4/burrow_mole.tres：idle→s4_burrow_mole_idle，4格／4FPS／循环；move→s4_burrow_mole_move，4格／6FPS／循环；attack→s4_burrow_mole_attack，4格／8FPS／单次；hurt→s4_burrow_mole_hurt，2格／8FPS／单次；dive→s4_burrow_mole_dive，4格／8FPS／单次；burrow→s4_burrow_mole_burrow，4格／6FPS／循环；emerge→s4_burrow_mole_emerge，4格／8FPS／单次。
- res://assets/animations/garden_guard/s4/fx_split_pop.tres：play→s4_fx_split_pop，四格128×128、12FPS、单次。
- res://assets/animations/garden_guard/s4/fx_heal_leaf.tres：play→s4_fx_heal_leaf，四格128×128、12FPS、单次。
- res://assets/animations/garden_guard/s4/fx_burrow_dust.tres：play→s4_fx_burrow_dust，四格128×128、12FPS、单次。
- res://assets/animations/garden_guard/s4/fx_shield_glint.tres：play→s4_fx_shield_glint，四格128×128、12FPS、单次。
- res://assets/animations/garden_guard/s4/fx_rescue_leaf.tres：play→s4_fx_rescue_leaf，四格128×128、12FPS、单次。

### D.2 七个原创短音效

- res://assets/audio/s4/split_soft.wav：花苞分裂。保留原音高，桌边服从静音。
- res://assets/audio/s4/heal_blossom.wav：蜗牛治疗。保留原音高，桌边服从静音。
- res://assets/audio/s4/dig_soft.wav：钻地预警和钻出。保留原音高，桌边服从静音。
- res://assets/audio/s4/focus_whistle.wav：集火确认。保留原音高，桌边服从静音。
- res://assets/audio/s4/aid_pop.wav：救急确认。保留原音高，桌边服从静音。
- res://assets/audio/s4/wish_complete.wav：心愿领取。保留原音高，桌边服从静音。
- res://assets/audio/s4/visitor_note.wav：访客到来轻提示。保留原音高，桌边服从静音。
