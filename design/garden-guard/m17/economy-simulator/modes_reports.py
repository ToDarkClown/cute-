"""M17 两份专项的可复产投影。先运行 modes.py；仅读工程，只写本目录。"""
from pathlib import Path
import csv, json, hashlib, math, re
B=Path(__file__).resolve().parents[1]; R=B.parents[2]
def js(p):return json.loads(p.read_text(encoding='utf-8-sig'))
def save(p,x):p.write_text(json.dumps(x,ensure_ascii=False,indent=2,allow_nan=False)+'\n',encoding='utf8')
def csvsave(path,rows):
 with path.open('w',encoding='utf-8-sig',newline='') as f:
  w=csv.DictWriter(f,fieldnames=list(rows[0])); w.writeheader();w.writerows(rows)
def text(p):return (R/p).read_text('utf-8-sig')
def md(name,s): (B/name).write_text(s.strip()+'\n',encoding='utf8')
def tab(head,rows):return '| '+' | '.join(head)+' |\n|'+'|'.join('---' for _ in head)+'|\n'+'\n'.join('| '+' | '.join(map(str,r))+' |' for r in rows)
def trio(r):return ' / '.join(f"{r[k]:,.0f}" for k in ['p10','p50','p90'])
M=js(B/'data/modes.json'); A=js(B/'evidence/modes-skill-assumptions.json'); E=js(R/'game/data/economy_v3.json')
modes=M['minigames']; life=M['yard']; cabinet=M['cabinet_scenarios']; s5='game/scripts/garden_guard/'
reg=text(s5+'s5_arcade_registry.gd'); names='\n'.join(text(s5+k) for k in ['s5_arcade.gd','s5_slot_rules.gd','sky_progress.gd','s5_card_collection.gd'])
assert len(modes)==len(set(x['id'] for x in modes))==9
assert all(x['name'] in names for x in modes) and 'const DURATION := 90.0' in text(s5+'s5_seed_catalog.gd')
assert sum(A['reels_counts'].values())==3**9
assert all((x['net']['p10']<=x['net']['p50']<=x['net']['p90'] and abs(x['net']['mean']-x['mean_paid']+x['mean_outlay'])<.025 and x['net']['min']>=-x['wallet_start']) for x in cabinet)
assert all(0<=v['p10']<=v['p50']<=v['p90']<=54000 for x in modes for v in x['profiles'].values())
assert set([x['id'] for x in js(R/'game/data/s7_arcade_lobby.json')['featured']+js(R/'game/data/s7_arcade_lobby.json')['tiles']])=={v['id'] for v in modes}
skill_info={'play_ball':('中：挡板落点、砖型','破砖记账，清完砖阵再结算关奖'), 'play_bubble':('中高：反弹瞄准、换色、悬空连消','采用 bubble.credit 而非屏上总分'), 'play_marble':('高：链条压力、瞄准和连锁','清掉整关才有清关奖，不是每段珠链'), 'play_pea':('低起步、高分依赖切色与连击','90秒计时；提前离开不按完整局兑现'), 'play_pinball':('中高：两侧挡板、倍率与任务','任务/倍率反映在记分；无额外通关奖'), 'play_sky':('中高：走位、集火和首领','仅计有效得分；每五航关的首领另加200')}
def table_modes():
 rows=[]
 for g in modes:
  if g['profiles']:
   a,b=g['coefficient'];bonus=g['clear']; ds=' / '.join(str(s[0]) for s in g['session_samples']);pr=g['profiles']
   rows.append([g['name'],skill_info[g['id']][0],f'0；{ds}',f'有效分×{a}/{b}；通关+{bonus}'+('，每五关+200' if g['boss'] else ''),trio(pr['novice']),trio(pr['ordinary']),trio(pr['expert'])])
  else:
   z=next(v for v in cabinet if v['mode']==g['id'] and v['wallet_start']==6000 and v['duration_seconds']==3600)
   desc={'play_slots':'按八条线的中奖条数支付', 'play_fruit':'实际停格、串奖与奖池逐项支付','play_pack':'五卡星级返还；首次收录和整页另计'}[g['id']]
   rows.append([g['name'],'随机；操作不改变同一配置的概率',f"{z['stake']}；{z['period_seconds']}秒",desc,'同普通',trio(z['net']),'同普通'])
 return tab(['机台','操作要求','每局成本；秒数假设¹','结算组成','新手 P10/P50/P90','普通 P10/P50/P90','高手 P10/P50/P90'],rows)
challenge='\n'.join('- '+g['name']+'：'+skill_info[g['id']][1]+'。' for g in modes if g['profiles'])
def cashrow(v):
 return [f"{v['wallet_start']:,}",v['stake'],f"{v['duration_seconds']//60}分",f"{v['mean_rounds']:.1f}",trio(v['net']),f"{v['net']['mean']:,.0f}",f"{v['unaffordable_next']:.1%}"]
cash=tab(['机台与条件','本金','单次成本','时长','平均完成局','余额改变量 P10/P50/P90','算术均值','期末不足下一局'],[[next(r['name'] for r in modes if r['id']==c['mode'])+('，新册并及时查看整页' if c['collection']=='fresh_and_view_pages' else '，全重复' if c['mode']=='play_pack' else ''),*cashrow(c)] for c in cabinet if c['wallet_start']==6000 and c['layout']=='one'])
md('M17-九款小游戏经济公平性分析.md', f"""
# M17｜九款小游戏经济公平性分析
**只读经济研究，不改机台。** 这不是九款同类赚钱工具：六款免费操作机台奖励有效表现；两款随机机台扣注后派彩；撕卡包还购买收藏进度。按模拟的普通玩家情境，接种子中位 40,175/小时、连珠小径 21,870/小时，相差 1.84 倍；但未取得真实玩家成绩分布，不能据此断言真实玩家的最优选择或直接调价。随机机台的投入从相同永久钱包扣，中奖提示显示的是派奖而非净收入。

## 1. 实际九款与同口径对照
从 `s5_arcade_registry.gd:GAMES/game()` 和各玩法的名称常量复核，九项与大厅 featured+tiles 一一对应。均无需先过指定关、无入场门票、可重复；未发现按日领奖上限或按日连胜金。冻结中的名字是「弹球消砖」「连珠小径」，不采用历史别称。
{table_modes()}

¹ 六款列的是低/中/高三组**假设局时**（秒），不是每局时长的极值；随机台8秒/包18秒同样只作时间换算。表内数是一个小时**虚拟金币余额净变化**。随机三款的技能分位没有物理含义：三个技能层沿用同一本金（6,000）、规则和操作节奏的同一分布；满册卡包不含首次收益。三种随机机台均无必胜、连胜加成或失败保底；卡包保底是一张卡的星级，不是净利润保底。无真实货币收入，也不建议任何玩家采用特定投注策略。
## 2. 得分如何变成钱包金币
普通奖励＝min(向下取整(新增有效分×系数)+本结算点清关奖+适用首领奖，向下取整(900×有效毫秒/60000))。首次超越历史进度且属于1–5关或5的倍数，再加200，不可从同一关反复领取。没有单个固定的金币上限；常规奖励每活跃分钟最多900，理论一小时≤54,000，里程碑另计。上表故意剔除一次性里程碑。游戏失败/普通结束没有通关奖，按已结算及合法终结点的有效分发放；不是把屏上总分或历史最佳直接发金币。技能型没有下注亏损，零表现可为零；不保证任何退出方式都有奖励。补给、代币、收藏价值均不是钱包金币。
{challenge}
## 3. 本金和收藏阶段决定随机机台体验
{cash}

摇杆：精确枚举3⁹=19,683个等概率面板，八线对应分子0/1/5/10/24/40/80/0/200、分母2；重复期望返还96.97%，多玩仍可净亏。下注100递增，游戏上限99,900。跑灯：V4停格、串奖和小奖池都参与，不能套旧V3的97.01%。在审计场景内满八项参考组合的长期理论返还约104.75%–104.83%，单项基准约105.35%；这是对经济系统的通胀风险诊断。6,000本金的示例单项一小时中，有74.2%因不足下一注而不能再玩，净收益中位−6,000。**长期正数学期望绝不代表一小时盈利或保证赚钱**。时长、池起点、投入分布和资本会改变分位；长期系数不是给个人的操作建议。
普通/高级/豪华包价1,900/3,900/7,900；五张不重复角色，每张最低1星，五张全1则提升一张至2星；各档第25/20/14包前未得5星则强制。重复期长期返还94.34%/91.06%/89.64%，和旧报告或一小时均值的差异不可混用。角色×星的首张返额向上取整1.5倍；翻完入账，首次查看已完成页另奖2,000×星，不是每包固定奖励。新册行假定及时查看所有已满页，未额外计查看耗时，属于偏乐观的收藏初期情境；同一册无法永续获取整页奖励。卡面价值与货币不能相加。
## 4. 拟合、敏感性与判定
六个操作机台的每档用512条独立一小时路径：低/中/高表现的权重，新手70/27/3%，普通25/60/15%，高手5/35/60%。历史离线样例不等于遥测；接种子改取当前90秒和假设有效分100/260/500（旧界面仍有120秒说明，这是文案差异）；得分随机0.72–1.28倍，非接种子时间随机0.87–1.17倍，另加3–9秒衔接。路径只计完整局和模拟结算点；真实中途结算、未付局、暂停、入场与成绩集中程度会偏离。随机机台每资金/时长配置512条路径；另给10万本金和高余额开发压力，不当成自然新档。未复现引擎随机种子序列，重建的是同规则概率和一次性条件。
- 冻结玩法下，低强度接种子/高操作连珠的模拟回报不一定按难度排序。观察每位用户「有效游玩分钟净额／失败分钟／三日回访」而非最高分或大奖截图。首通与高分奖励未观察到额外固定连胜币。
- 正常主线可不玩随机机台；能否仅主线负担天赋要看本批主线收支与成长模拟，不由这六项所得倒推。若高技能旁路长期反超主线，可先改善主线关键成长反馈或做旁路分位校准；**不要现在齐砍机台或改正式概率**。
- 优先看：三类操作玩家的可重复净收益、低余额的被迫终止、收藏阶段的一次性红包、跑灯正期望的货币总量影响。没有实机或本人体验数据，不宣称已完成真实可玩性验证。
## 证据及复产
规则：`game/scripts/garden_guard/economy/arcade_registry.gd:22–88`、`s5_arcade_registry.gd`、`s5_seed_catalog.gd:13`、`s5_slot_rules.gd`、`s6_fruit_rules.gd`、`s5_card_collection.gd:230–328`、`m14/generated/core/candidate_base.gd:3426–3496`；数据 `game/data/economy_v3.json`、`fruit_v4.json`。相对项目根运行 `python -B -X utf8 design/garden-guard/m17/economy-simulator/modes.py`。结果见 `data/minigames.csv`、`data/modes.json`、`evidence/modes-cabinet-paths.json`、`evidence/modes-skill-assumptions.json`。场景输入与分位为离线模型，本次未启动Godot、未操作真钱或用户钱包。
""")
# Public projections for crops, activities and one-time rewards. Work/time are not double-counted.
RULE='game/scripts/garden_guard/s5_companion.gd:302–350,758–946,946–955'
L=[]
def scenario(id,kind,days,online,active,background,offline,received,pending,acts,setup,note):
 assert abs(online-active-background)<1e-9 and active>=0 and background>=0 and online+offline<=days*24+1e-9
 L.append(dict(id=id,类型=kind,日历天=days,合资格运行小时=online,主动操作小时=active,后台小时=background,完全离线小时=offline,到账金币=received,结末待收未到账=pending,单次假设操作事件=acts,前置=setup,口径=note,来源=RULE))
for t in [15,30,60,120]:
 n=t//3
 scenario(f'manual-{t}','在线手收',1,t/60,t/60,0,24-t/60,160*n,0,2*n,'一地白萝卜，开场刚播种；无灌溉/培育/托管','成熟即收种；把时段全部记主动占用，不表示持续点击。2次/株为收+种，不含新档一次现成160。')
 scenario(f'checkonce-{t}','低频回访',1,t/60,0,t/60,24-t/60,160,0,1,'一块刚播的白萝卜，无托管与储藏，首尾检查','检查时长忽略，末尾手收一次；该时段其余为合资格后台。不会积满多株。')
# Compare closed vs live. No progress/catch-up when off/typing/main; no harvest until claimed.
scenario('work8-base','桌宠后台',1,8,0,8,16,0,160,0,'开场种一田白萝卜、无建设，末尾不手收','离开前/回来后当前作物若已成熟可取160，尚未进账。')
scenario('work8-storage','桌宠后台',1,8,0,8,16,0,640,0,'白萝卜一田、储藏3、无托管、无培育，开场已播','储藏上限4株，每株160；点击才到账，不能再加8h自动收入。')
def sim_auto(seconds,rate=6,plots=4,unit=260,period=210,reserve=0):
 # Each bed starts planted, no water, zero credit; integer credit avoids drift on exact boundary.
 rem=period;bucket=0;ripe_extra=0;elapsed=0;paid=0;times=0;watered=False
 for t in range(seconds):
  ripe_step=1 if rem<=0 else 0;rem=max(0,rem-1)
  if ripe_step and ripe_extra<reserve:
   elapsed+=1
   if elapsed>=period:ripe_extra+=1;elapsed=0
  bucket=min((rate+4)*3600,bucket+rate)
  if rem>0 and not watered:rem=max(0,rem-15);watered=True
  elif not rem and bucket>=(1+ripe_extra)*3600:
   units=1+ripe_extra;paid+=unit*units;times+=1;bucket-=3600*units;rem=period;ripe_extra=elapsed=0;watered=False
 return dict(coins=paid*plots,events=times*plots,pending=((1+ripe_extra)*unit*plots if rem==0 else 0),credit_end=bucket/3600)
for t in [15,30,60,120,480]:
 for rate,plots,unit,period,storage,label in [(2,1,160,180,0,'early'),(6,4,260,210,0,'late'),(6,4,260,210,3,'late-storage')]:
  v=sim_auto(t*60,rate,plots,unit,period,storage)
  scenario(f'auto-{label}-{t}','托管后台',1,t/60,0,t/60,24-t/60,v['coins'],v['pending'],0,f'{plots}田；每田托管{rate}额度/h；单株{unit}；储藏{storage}；已播、期初额度0','逐秒计算成熟、自动浇水一次、额度、整批收取、重播；自动到账≠新档收益；手动操作时间0。')
for d in (1,3,7):
 scenario(f'off-{d}','完全退出',d,0,0,0,d*24,0,0,0,'关闭前刚播种','未运行，不消耗剩余成熟时间，不补发币；若关闭前已有成熟株，只可领取旧库存。')
for mode in ['typing','main']:
 scenario(f'whole-{mode}','其他模式单开',1,0,0,0,0,0,0,0,'一整小时只玩主线/打字','此列只计小院合资格时钟；正文另计1小时其他模式操作。小游戏或主线自己的奖励不能混入。')
csvsave(B/'data/life.csv',L)
# Ledger catalog: wide/finite/virtual flows, not actual player receipts.
F=[]
def flow(k,d,chan,trig,amt,rep,cond,source):F.append(dict(id=k,direction=d,channel=chan,trigger=trig,formula=amt,repeatable=rep,guard=cond,source=source))
for g in modes:
 k=g['id'];src=g['source']
 if g['kind']=='skill':
  flow(k+'/regular','source','arcade',g['name']+'合法结算','min(分值×系数+过关/适用首领奖，活跃分钟×900)',True,'增量时间/得分；结算标记和序号；余额上限',src)
  if g['clear']:flow(k+'/first','source','arcade_first',g['name']+'新过里程碑',200,False,'每个适用里程碑仅一次；不算刷关收入',src)
 elif k!='play_pack':
  flow(k+'/stake','sink','cabinet_stake',g['name']+'开始','总下注',True,'仅非零合法组合、不可透支，先扣再派',src)
  flow(k+'/payout','source','cabinet_return',g['name']+'结算','实际派奖；净额=派奖-已扣注',True,'单交易号，重复结算不派',src)
 else:
  for id,d,c,t,a,r in [('buy','sink','card_buy','买包','1900/3900/7900',True),('card','source','card_return','翻完当前包','五张返额，新角色×星格1.5倍',True),('page','source','card_page','查看已完成的新页','2000×星',False)]:
   flow(k+'/'+id,d,c,t,a,r,'未翻完不能再买；待结算ID/已满页索引去重',src)
for k,d,c,t,a,r,gate in [('harvest','source','garden','点击成熟/托管支付额度','成熟单位数×(100/160/210+培育)',True,'合法模式在线；地块/茬号去重，钱包余额约束'),('plot','sink','garden_plot','购下一块田','16000/40000/80000',False,'逐块购买；已买不再扣同号'),('construction','sink','growth','购建设等级','见garden四项等级价格',False,'等级、父项与主线门槛'),('gift','noncash','gift','送给伙伴','无直接金币',True,'与现金采收二选一'),('offline','noncash','offline','关闭游戏','0',True,'无时钟补差；不重计成熟库存'),('pet','noncash','pet','陪伴、喂食、抚摸','0直接金币',True,'亲密体验/心愿/照片不折价；同一田钟只计一次'),('typing','noncash','typing','键入','0直接金币/0田钟',True,'不按字数发永久金币')]:
 flow('life/'+k,d,c,t,a,r,gate,RULE)
for kind in ['furniture','toy']:
 flow('life/'+kind,'sink',kind,'买已解锁家具/玩具','对应一次性SKU价',False,'先核金币与所有权，再扣；不乘生产收益','s5_companion.gd:164–225 + data/shop_skus.csv')
csvsave(B/'data/mode_flows.csv',F)
growth=js(R/'game/data/s7_1c_growth.json')['garden']
crops=[('叶菜',120,100),('白萝卜',180,160),('毛豆',240,210)];gt=tab(['建设','每级门槛','每级价格','累计','单级效果'],[[v['name'],' / '.join(x['gate'] for x in v['levels']),' / '.join(str(x['cost']) for x in v['levels']),f"{sum(x['cost'] for x in v['levels']):,}",{'irrigation':'每季−6秒（底限60秒）','cultivation':'每株+10','storage':'每田可多存1株','caretaker':'开启托管的田每小时+2额度'}[k]] for k,v in growth.items()])
ct=tab(['作物','生长秒','每株金币','单田手收/时','每茬浇一次/时','满滴灌+培育每茬浇一次/时'],[[n,d,c,round(3600*c/d),round(3600*c/(d-15)),round(3600*(c+50)/(d-30-15))] for n,d,c in crops])
scrows=[r for r in L if r['id'].startswith('manual-') or r['id'].startswith('work8-') or r['id'] in ('auto-early-480','auto-late-480','auto-late-storage-480') or r['id'].startswith('off-')]
st=tab(['日历 / 情境','合资格小时：主动+后台','完全关闭小时','到账','田里待收≠到账'],[[r['id'],f"{r['主动操作小时']}+{r['后台小时']}",r['完全离线小时'],f"{r['到账金币']:,}",f"{r['结末待收未到账']:,}"] for r in scrows])
md('M17-小院桌宠与离线收益分析.md', f"""
# M17｜小院、桌宠与离线收益
**关闭游戏24小时、3天、7天，新增金币和田地进度都为零。** 小院的核心差别不在「离线上限」，而在**运行了多久、当时是什么模式、有没有成熟物、是否有人收或已打开托管**。前期不操作，有一株等人收；中后期才可用长期建设换取低频回访和稳定托管。桌宠不凭陪伴重复发钱。

## 规则、解锁与到账
新档一块免费田，自带已成熟白萝卜（首次采收160）。已解锁种子不另扣种子费，未解锁拒绝播种。免费田另三块依次16,000 / 40,000 / 80,000，合计136,000。额外田空地要先播种。每次只能浇一回，减15秒；材料和共享补给（≤3）不等于币；田茬一次性入账，成熟尚未支付不是余额；选择赠送不增加该笔金币。按无上限压力、即时补种计算：
{ct}
单位时间的结果只在同等设置下可比；上表后两列是稳态折算，整小时实际只付完成的整茬。在前期未投资、无浇水时白萝卜略领先（3,200/h vs 毛豆3,150/h、叶菜3,000/h）；满额建设且操作频繁时叶菜相对更受益。反过来托管额度稀少时按每次价值计算，毛豆单株最高，玩法目标/材料缺口也会改变选择。购买额外田并非线性赠送托管，先满足建设等级、开启田地和配额。
{gt}
四项建设与主线天赋共用金币而非永久自动白送。家具价格：软垫10,500、盆栽9,000、音乐盒16,500、食盆9,000；六种当前玩具9,000–18,000（同名音乐盒属另一SKU）。家具提供睡眠、互动与陈设，不增加粮田出币倍率；摸头/喂食、料理、亲密、照片、访客/心愿和打字均无按次数循环兑币。心愿可开收藏/装扮或友好进度，有非货币价值；一次性成就另列，不重复计入每小时。

## 不把时钟相加
`s5_companion.gd:946–955`仅 desktop/garden/pet 推田钟；dt≤0或>2秒不接纳。关闭进程、睡眠期间没有墙钟跨日补算，主线/打字不为小院生产。真正以小院/桌宠状态进入小游戏时，允许同一分钟有游玩及生产两类事件，**日历分钟只计一遍**；从主线入口打开机台不能默认附送等长田钟。打字的键数与真实键音不产生金币。完全离线回来可能看到关闭前已熟的东西；要读取旧库存而非重新派离线金币。
自动收种每田每小时2/4/6次数（旧已迁移自动开关可保底2），额度上限为当前速率+4；开通可有首个额度1，不是每次打开窗口都发1。储藏0–3级每地最多共存1–4株；一次自动收下整批必须凑齐相同单位额度，成熟/额度任何一边不足都不能先把币加到账上。4地×6额度×260＝**6,240/h持续托管上界**，不是所有桌宠玩家固定收入，也不是禁止勤劳玩家手工收入超过它。

## 每天在线与完全离线情境
{st}
manual-15/30/60/120：日历均为一天、连续占用15/30/60/120分钟，正常主动照料一地刚播种的白萝卜，不浇水、不计首次160、每茬成熟即收再播。只在结束前检查一次，无储藏最多收160；8小时未手收、无托管，余额也不会动。主动列指为采收预留的游戏时段，非一直在按键。
work8：8小时在线后台（另16小时关闭），无托管、默认一地，0点击；最后有一株或储藏三级四株待收。auto-early 为一田白萝卜、G042后托管一阶；auto-late 为四田毛豆、培育/托管等达到上限；late-storage还开启三级储藏。逐秒模拟已播种、期初额度0、自动浇水、扣额度和整批收获。储藏可让本次结算更晚，不是减产BUG；考虑期初额度、付完的整株和期末库存，单次8小时可能与49,920稳态折算不同。off-1/3/7 均从刚播断电起算。更多15–120分钟后台/回访情景见CSV，未计打断或系统休眠造成的损失。
## 是否值得与调整方向
- 低频玩家有一个无需频繁打卡的成熟物，储藏使回访有东西领。若同一玩家只跑一次八小时但始终未解锁/打开托管，预期很可能落空。优先把「待收X株 / 托管额度 / 关闭后暂停生长」说明放在已有界面，不建议假造离线产出或强制每日上线。
- 收益的真正成本是模式时间和买田/建设金币。举例其他建设均具备、每块增量每小时1,560的高阶稳态，追加16k/40k/80k三地单独回本至少10.3/25.6/51.3小时合格后台。无托管每天仅回访一次，同比一块白萝卜仅新增160/日，第二田16k约需100天；两者不能互换。家具的钱应按陪伴价值判断，不应用回本时间否定。
- 与免费主动小游戏普通模型2.19万–4.02万/小时相比，晚期托管每小时低得多，但一天可在工作时跑许久。它是补充、不是强制主线日课；八小时上界高于某些玩家短时间游玩的收益，并不等于每小时主动效率更高。主线天赋机会成本由跨模式模拟衡量。
- 若考虑未来离线补偿，优先讨论有限、以材料或一小份存粮为主的礼物；先验证返场体验与通胀，再决定是否授权。**当前不改正式经济，不把建议记为到账。**
## 复核与证据
`game/data/content.json:crops`、`economy_v3.json:harvest/plots`、`s7_1c_growth.json:garden`；`camp_goals.gd:50–83`、`s5_companion.gd:63–72,302–350,758–955`、`m14/generated/core/candidate_base.gd:2080–2115,2742–2764`；家具/玩具价格见 `data/shop_skus.csv`。离线研究，只写M17：`data/life.csv`、`data/mode_flows.csv`、`evidence/modes-check.json`。无Godot、新旧存档、独立QA或现场计时数据；按真规则计算的示例不是游戏实窗回执。
""")
materials=['game/data/economy_v3.json','game/data/fruit_v4.json','game/data/content.json','game/data/s7_1c_growth.json','game/data/s5_balance_v2.json','game/data/s7_arcade_lobby.json',s5+'s5_companion.gd',s5+'s5_arcade_registry.gd',s5+'s5_seed_catalog.gd',s5+'s5_arcade.gd',s5+'s5_slot_rules.gd',s5+'s6_fruit_rules.gd',s5+'s5_card_collection.gd',s5+'sky_progress.gd',s5+'economy/arcade_registry.gd',s5+'m14/generated/core/candidate_base.gd','tools/audit_fruit_v4.py','tools/simulate_economy_v3.py']
assert all(x['到账金币']==0 and x['结末待收未到账']==0 for x in L if x['id'].startswith('off-'))
assert [x['到账金币'] for x in L if x['id'].startswith('manual-')]==[800,1600,3200,6400]
assert [x['到账金币'] for x in L if x['id']=='auto-late-480']==[49920]
assert len({x['id'] for x in F})==len(F)
save(B/'evidence/modes-check.json',dict(scope='M17 offline research; no runtime, external account or player save',outputs=['data/modes.json','data/minigames.csv','data/life.csv','data/mode_flows.csv'],sha256_sources={p:hashlib.sha256((R/p).read_bytes()).hexdigest() for p in materials},nine_names=[x['name'] for x in modes],cabinet_scenarios=len(cabinet),skill_profiles=18,each_profile_paths=A['N'],life_scenarios=len(L),flows=len(F),assertions=['all 9 lobby ids and runtime names match','19,683 reel panels enumerated','all finite-wallet net percentiles monotone, mean paid - spent = net, no debt','skill percentiles within elapsed cap','24/72/168h fully closed pays 0','15/30/60/120m gross 800/1600/3200/6400','4-bed 8h steady settlement no-storage 49,920','flows uniquely identified']))
print('m17 modes reports valid:',len(modes),'games,',len(cabinet),'cabinet cases,',len(L),'life cases,',len(F),'flows.')
# Optional run-level comparisons come from the other M17 research outputs, not permanent settings.
if (B/'data/campaign.json').exists():
 t=js(B/'data/campaign.json')['totals'];fa=t['gold_A']*60/t['minutes_A'];fb=t['gold_B']*60/t['minutes_B'];rr=t['repeat_gold']*60/t['minutes_A']
 p=B/'M17-九款小游戏经济公平性分析.md'
 s=p.read_text('utf8');s=s.replace('## 复核','## 复核') # No mutation of underlying simulation tables.
 s=s.replace('## 证据及复产',f"## 与主线比较：同一小时也不是同一种收益\n300关现有首通模型按混合倍速、顺利推进，不额外计真人失利：只通关 A 每主动小时约{fa:,.0f}币，顺手寻宝 B 约{fb:,.0f}；若300关按相同耗时重打且已清一次性权益，则约{rr:,.0f}/h（重玩的实际策略/耗时可能不同）。这些不是保证胜率。这个假设下主线首通不要求去机台赚钱，反复刷已通关主线的经济吸引力则可能低于技能小游戏。把真实重试/学习时间加回，首通单位时间也会下降；对比数据见 data/campaign.json:totals。\n\n## 证据及复产")
 p.write_text(s,encoding='utf8')
if (B/'data/m18_shop_overlay.json').exists():
 items=[i for i in js(B/'data/m18_shop_overlay.json')['items'] if i['category'] in ('toy','furniture')]
 note='；并行 M18 源码候选另外有'+ '、'.join(f"{i['name']}{i['price']:,}" for i in items)+'，见 data/m18_shop_overlay.json；是开发中候选，不混入本轮稳定基价或计作已购买'
 if items:
  p=B/'M17-小院桌宠与离线收益分析.md'; p.write_text(p.read_text('utf8').replace('六种当前玩具9,000–18,000（同名音乐盒属另一SKU）','基线六种玩具9,000–18,000（同名音乐盒属另一SKU）'+note),encoding='utf8')
# Day partition: distinguish active time in a non-producing mode from productive time.
for r in L:
 other=int(r['id'].startswith('whole-'))
 if other:r['完全离线小时']=23
 r['其他模式操作小时']=other
 r['总主动占用小时']=r['主动操作小时']+other
 r['总在线小时']=r['合资格运行小时']+other
 assert abs(r['总在线小时']+r['完全离线小时']-r['日历天']*24)<1e-8
csvsave(B/'data/life.csv',L)
