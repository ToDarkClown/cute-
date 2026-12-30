"""Offline M17 report; no game writes. growth_reports produces C, M18 and CSV projections."""
from pathlib import Path
# This author-owned module writes only M17 documents / source-derived CSV/JSON.
from growth_reports import M,D,js,g,ss,base,new,actors,gg,tab,put,ll,levels,first_cash,budget,thousands,csvout
from collections import Counter
cr=js(M/'evidence/card-collector.json');total=base+new
def counted(rows,group):
 return [(k,len(z),thousands(sum(s['price'] for s in z))) for k in sorted(set(v[group] for v in rows)) if(z:=[v for v in rows if v[group]==k])]
def from_wallet(rows,money,level=0):return [r for r in rows if r['price']<=money and r['unlock_level']<=level]
nm=dict(bigmouth='菜叶柯基',healer='叶帽医师',fog='雾团守护',bell='铃铛团子',deepseek='鸡太美',claude='萝卜猫',longneck='长颈哨兵',mushroom='蘑菇投手',slime='史莱姆',armadillo='犰狳',shell_slime='甲壳史莱姆',roller='滚滚',sprout_slime='嫩芽史莱姆',herb_snail='香草蜗牛',burrow_mole='掘地小鼹鼠',slimelet='小史莱姆',shell_thrower='果壳投筐怪',chestnut_slinger='烤栗鼠',clover_medic='三叶药果',wind_hare='顺风哨兔',brass_beetle='铜铃甲虫',frost_moth='霜扇蛾')
actors_table=[]
for a in actors:
 subset=lambda li:[x for x in li if a in x['targets']]
 b=subset(base);o=subset(new);actors_table.append((nm[a]+' ('+a+')',len(b),thousands(sum(x['price'] for x in b)),len(o),thousands(sum(x['price'] for x in b+o))))
prices=[]
for low,high in [(1,3000),(3001,6000),(6001,10000),(10001,16000),(16001,30000)]:
 f=lambda rows:len([r for r in rows if low<=r['price']<=high]);prices.append((f'{low:,}–{high:,}',f(base),f'{100*f(base)/len(base):.1f}%',f(total),f'{100*f(total)/len(total):.1f}%'))
aff=[]
for mins in [0,10,30,60,300,600,1200]:
 r=budget(mins);cash=r['cash'];lvl=r['lvl'];basegoods=from_wallet(base,cash,lvl);allgoods=from_wallet(total,cash,lvl)
 def basket(goods):
  left=cash;qq=[]
  for i in sorted(goods,key=lambda x:(x['price'],x['id'])):
   if left<i['price']:break
   left-=i['price'];qq.append(i)
  return len(qq)
 aff.append((mins,'G%03d'%lvl,thousands(cash),str(len(basegoods))+'/'+str(len(allgoods)),str(basket(basegoods))+'/'+str(basket(allgoods))))
audit=[]
for name in ['normal','premium','deluxe']:
 p=g['cards']['packs'][name];c=cr['model'][name];v=c['measures']
 two=lambda k:f"{v[k]['p50']:,} / {v[k]['p90']:,}"
 audit.append((p['name'],f"{p['price']:,}",p['pity'],two('packs'),two('gross'),two('net'),two('peak_required')))
star=[]
for name in ['normal','premium','deluxe']:
 p=g['cards']['packs'][name];r=cr['model'][name];star.append((p['name'],' / '.join(f'{w/10:g}%' for w in p['weights']),' / '.join(f'{100*q:.2f}%' for q in r['effective_slot_probability']),' / '.join(map(str,p['pay'])),f"{r['mature_repeat_rtp']*100:.2f}%"))
targets=[];unique=[]
for name in ['normal','premium','deluxe']:
 p=g['cards']['packs'][name];r=cr['model'][name];v=r['measures']['specific5_net'];targets.append((p['name'],thousands(3*p['price']),round(r['specific5_expected_packs_from_fresh_pity'],1),thousands(r['specific5_expected_gross']),thousands(v['mean']),f"{v['p50']:,} / {v['p90']:,}"))
 unique.append((p['name'],*[f"{r['unique_by_pack'][str(k)]['p50']}格（{100*(1-r['unique_by_pack'][str(k)]['p50']/(5*k)):.1f}%）" for k in [10,50,100,250]]))
B=first_cash(sum(i['price'] for i in base));T=first_cash(sum(i['price'] for i in total))
hh=['# M17｜商城、装扮、卡包与收藏价值分析','**想买一件喜欢的，应先让玩家看到它会出现在哪里；不宜通过普遍涨价来消灭金币余额。** 原M16正式源码快照有118个一次性金币SKU，1,147,500金币；研究暂停期间同树M18叠加71件，源码现投影189件、1,608,100金币。两套口径均保留：七类玩家主模拟继续使用已锁定M16数据；不要把189件的完成率套到118件旧回执。未启动游戏或读玩家存档，M18不冒称正式实购、独立QA或发行验收。','## SKU边界与真实价款',
tab(['M16类别','唯一SKU','合计金币'],counted(base,'category')),'118件里同时适合多个角色/地块的物件只买一次。25个需金币的仓皮按款而非按四向计数；另有6地图区域默认仓不计购价。6种玩具、4件独立可购家具；小铃球亦可作家具，但只买一次，音乐盒同名玩具和家具却是分别到账的权益。另有6件材料兑换、2件机台徽章兑换、20件已下架历史帽、6件区域默认、一把6000金可复购水壶、3档可反复购买的卡包。总行数156=118+6+2+20+6+1+3。原始资源、换向、姿态、75卡格都不冒充新的售价商品。角色尚未解锁与永久不可用分开；未导入相应素材时只对烤栗鼠的装扮另有显示/购买门槛。详见 data/shop_skus.csv。',
tab(['另种获取','支付','不计纯金总价'],[(r['name'],str(r['exchange_n'])+' × '+r['exchange_item'],r['currency']) for r in ss if r['currency'] in ('material','token')]),'并行早快照58项+生活2件共393,600，源SHA 08d2c696…969d，归档 evidence/m18-shop-first-58-plus2.*；随后又新增11件怪物皮肤67,000。下面仅使用69项+2件（源SHA d32bad78…adeb）这一观察切面，后续并行产出不混入。最新运行投影见 data/m18_shop_overlay.csv/json，69行包含25抽象角色皮肤、8场景/全区屋、6动态涂装、19动态随从/氛围/悬浮/背板、11全局弹道/KO/音效/光标：共452,600。另有桌边电子木鱼3,800、猫猫大纸箱4,200，合计新460,600。69个货架项全部 fixed_price=true，不能乘旧商品标准倍率；两件生活物品也按固定价。25通用项扩展到22个装扮目标；物品身份只记一次。仅适用于未解锁守卫的条目须先获该守卫，鸡/猫生活解锁有orbit/paper路径，不因此提早变成战役可招募。全局场景/效果没有战役守卫解锁门槛。来源 m18_fun_shop.gd:17–46,55–79；s5_cosmetics.gd:55–101,189–232；s5_companion.gd:165–203。原M16的试玩证据和本页的M18源码快照分开。',
'## 对玩家多少钱、何时买得起',tab(['价档','M16件数','M16占比','含M18件数','含M18占比'],prices),'区分“单件挑选”和“整篮一起买”。以下为首通B线示例，不刷、不花、不败，计开局6000；未通关的半局不计钱。按已清关数开放的守卫目标，不提前买天赋解锁角色。',tab(['主动分钟','通关到','可用金','可任选单件数 16/18','最多能购件数 16/18'],aff),
'原M16新档可以直接挑折叶琥珀耳扣4,200，余1,800仍够扎根1,500；也能挑暖杏配色3,600、几种种袋3,600。M18新增通用「村口一霸」1,800、星星光标2,600、桌边木鱼3,800。选定两套特价不是必要条件。开局6000、早期普通首过1600（不计箱）：7,200商品补1关、10,800补3关、18,000补8关，另须对应角色已开放。若已把初始金花光就是5/7/12关的等价首过额度，不代表每个商品在这些关都会开放。','只收商城、全部预算存下、典型寻宝及混合倍速且自然开放时：M16货架纯金币够用约G%03d、%.1f小时；含M18约G%03d、%.1f小时。另8件兑换须投入各自玩法，不能折成金币估时；全部卡包另算。若把50%%实际收入放进外观，不能简单报“主线通关就全收”，满收一次金币也不够覆盖189件与全树3,081,300：开局+全首过+所有宝箱前哨后，总缺口2,726,259。另需小院扩地时再加136,000。已经全收后仅有水壶/随机包这类可选循环，不应令玩家靠随机亏损清仓。'%(B['lvl'],B['m']/60,T['lvl'],T['m']/60),
'## 逐角色收藏','下面是各目标能展示的**所有一次金币装扮**（不含全局、仓库和家具；共享饰品在每个适用角色的行出现，但整个商城只计一次；不要把行总价相加）。同一角色不能同时穿满所有同槽商品。',tab(['角色／持久ID','M16件','M16金币','M18新增件','两版合计金币'],actors_table),'守卫主线E0、部分小院和桌宠外观能反复看到；进入进化后新本体优先，旧普通外观不保证可叠。打字只用三个默认角色，不是购得皮肤通用橱窗。敌人专属装扮仅遇到对应来敌时出现；区域仓皮有区域限制，特殊运菜车、双筐等物件按场景才有展示时长。M18全区仓和全局光标降低局限，但“可购买/在货架”不等于已逐帧核实所有进化姿态。推荐预览页直接显示在哪些模式可见、是否在进化中保留、在下一地图是否会出现；新皮肤从购买成功返回时给即时试穿/恢复原样两个选择。',
'## 卡包：末张最贵，五星保底不是指定卡保底',
'实际单包五张，每包抽15名不同身份中的5个，跨包允许重复。每身份×每星独立，15×5=75格。五张全一星则随机一张升二星。每种包独立记未出五星包数；到阈值且尚无五星，则随机一张改五星，有五星（自然或保底）计数归零。保底只管星级，没有新身份或缺格保底。首获每个格的回收为其星级基础价×1.5向上取整，重复仍按该档100%原回收，不是100%返包价。每星按9+6拆页，集齐并实际查看每页奖励2,000×星，一次性合计60,000；如果从不看图鉴这笔不能算入。',
tab(['包','权重对应单槽裸率（1→5）','含保底/底线长期各星占比','重复卡回收1→5','成熟重复回收率'],star),
'下表使用源码随机数更新、拒绝取模、包内抽5身份不放回、每款独立开包计数和成页即查看；每档同一组1,024个不同起点，种子20261229。值为模拟样本P50/P90，不是对所有玩家精确分位。累计毛购买额包含被回收又投入的同一笔钱；净花费=买包总额−翻卡返金−集页返金；所需周转本金为每次付款前的累计缺口最大值，保证当条轨迹不卡款。各项分位数独立取，不能交叉相减。',tab(['包','单次','五星保底包数','全收包数 P50/P90','毛支付 P50/P90','净花费 P50/P90','周转本金 P50/P90'],audit),
'尤其普通卡包收藏全满时的中位净支出为负，不代表新档稳赚：一次性首格和页奖用完后，重复回收长期小于包价；一些轨迹早就缺本金中断，不能把无限借款的完整样本当6000本金成功率。',
tab(['包','指定身份任意星期望毛额','指定五星期望包数','指定五星期望毛额','指定五星含页奖平均净额（样本）','指定五星净额 P50/P90'],targets),
'指定任意星身份每包命中概率5/15=1/3，期望3包；P50为2、P90为6。指定五星按“本包是否给目标角色五星”与同款保底计数做有限状态递推，首包从零计数，不用1/裸星率×角色数硬除。指定五星理论均值不保证哪次开出。无真实货币和变现，本报告不提供消费诱导。',tab(['包／累计重复率=1−独立格数÷已翻张数','10包','50包','100包','250包'],unique),
'建议先用已有收藏做三件事：在图鉴指出下一页缺的具体卡、明确同款保底对指定卡无保证、重复也能设为展示相册。若末张体验仍糟，单独试“非金币展示兑换”而不是更贵新稀有度；先验证对现有包返金、页面一次性奖励和主线消费的影响，不更改概率。证据：s5_card_collection.gd:32–80,217–304；s5_slot_rules.gd:random_index；s5_arcade_deluxe.gd:random；s5_app.gd:mark_card_dex_pages_viewed/purchase_card_pack/settle_card_pack；离线复算 economy-simulator/card_collector.py；原始聚合 evidence/card-collector.json。全程未连接正式存档、没有新实窗或新QA。']
put(M/'M17-商城装扮卡包及收藏价值分析.md','\n\n'.join(hh))


# Auto-append simulation cohorts to topic reports; no re-estimation.
sim=js(D/'simulation.json');long=js(D/'simulation-longterm.json');cs=[x for x in sim['cohorts'] if x['plan']=='0'];ext={x['persona']:x for x in long['cohorts'] if x['plan']=='0'}
fmt=lambda m: '未达' if m['p50'] is None else f"{m['p50']:.1f} h ({m.get('reached',m.get('n'))})"
rr=[(sim['personas'][r['persona']]['name'],fmt(r['core1_hours']),fmt(r['core_hours']),fmt(r['g300_hours']),fmt(ext[r['persona']]['full_talent_hours'])) for r in cs]
f=M/'M17-天赋成长及毕业曲线分析.md';put(f,f.read_text(encoding='utf-8')+'\n## 按实际花钱行为的时间：M16六区、七类玩家模型\n\n'+tab(['行为假设','七项首档P50（/48达成）','七项全阶P50（/48达成）','G300 P50（/48达成）','全战斗毕业P50（延长窗/12达成）'],rr)+'\n\n括号为实际到达人数，不是所有人分位数。短窗混合B核心全阶仅21/48到达，92.9小时只指到达者；12样本延长到G300后500主动小时，同一B核心全阶中位110.7h。成功清图后还能刷，所以“第几关毕业”应答：战斗全毕业不靠一轮首通，基准A/B延长轨迹都是G300后；能靠小院和技巧小游戏补钱，但门槛G290仍然存在。核心优先专款方案G130是最早而非典型：偏主线A实际全核心P50 G246、混合B（到达者）G300。各模型有不同时间预算、备忘与消费偏好，不代表玩家统计。')
f=M/'M17-商城装扮卡包及收藏价值分析.md';rr=[]
for node,label in [('h10m','10分'),('h30m','30分'),('h1','1h'),('h5','5h'),('h10','10h'),('h20','20h')]:
 r=next(v for v in sim['rows'] if v['plan']=='0' and v['persona']=='B' and v['q']=='p50' and v['node']==node);rr.append((label,thousands(r['balance']),thousands(r['spend_shop']),r['sku_count'],thousands(r['spend_talents'])))
put(f,f.read_text(encoding='utf-8')+'\n## 休闲混合玩家的实际消费模型（不是毛购买力）\n\n'+tab(['主动时间','已消费后余额','累计商城支出','已有金币SKU数','累计战斗成长支出'],rr)+'\n\n48条固定种子轨迹的独立中位数；15.5件表示中间两条轨迹件数的平均，不存在半件商品。混合B到G300约92.9h实买79件左右，偏主线A到G300约41.2h仅16件，外观向C则到G300中位118件全收；这比把“余额可买”称为“玩家已消费”更有区分度。原生截图能证明穿戴，不证明会产生购买动机。')
