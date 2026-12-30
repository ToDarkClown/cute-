"""Rebuild author-owned reports from saved M16 dataset; M18 overlay is explicitly additive."""
import csv,json,hashlib,math,re,statistics
from pathlib import Path
from collections import Counter
M=Path(__file__).resolve().parent.parent;ROOT=M.parents[2];D=M/'data'
def js(p):return json.loads(p.read_text(encoding='utf-8-sig'))
def put(p,v):p.write_text(v+'\n',encoding='utf-8')
def csvout(p,rr):
 with p.open('w',encoding='utf-8-sig',newline='') as h:
  w=csv.DictWriter(h,fieldnames=list(rr[0]));w.writeheader();w.writerows([{k:json.dumps(x,ensure_ascii=False,separators=(',',':')) if isinstance(x,(list,dict)) else x for k,x in r.items()} for r in rr])
def tab(head,rows):
 return '| '+' | '.join(head)+' |\n|'+'|'.join('---' for _ in head)+'|\n'+'\n'.join('| '+' | '.join(str(v).replace('|','／') for v in row)+' |' for row in rows)
g=js(D/'growth.json');t=g['talents'];ss=g['shop'];base=[v for v in ss if v['currency']=='gold' and not v['repeatable']]
ll=list(csv.DictReader((D/'campaign_levels.csv').open(encoding='utf-8-sig')));tiers=list(csv.DictReader((D/'talents.csv').open(encoding='utf-8-sig')))
# Independently project current parallel source; leave M16 inputs untouched.
ep=ROOT/'game/data/m18_fun_shop.json';ed=js(ep);actors=ed['all_actors'];rules=ROOT/'game/scripts/garden_guard/m18_fun_shop.gd';ruletext=rules.read_text('utf-8-sig')
progress=js(ROOT/'game/data/campaign_s7/progression.json');gg={**{a:0 for a in progress['initial']},**{a:int(v[1:]) for a,v in progress['recruit_after'].items()}}
new=[]
for v in ed['items']:
 a=actors[:] if v['targets']==['*'] else v['targets'];assert v.get('fixed_price') and not v.get('token') and not v.get('exchange')
 prereq=a if all(x in gg for x in a) else [];new.append(dict(id=v['id'],name=v['name'],category=v['kind'],slot=v['slot'],price=v['price'],fixed_price=True,targets=a,prereq_any=prereq,unlock_level=min((gg[x] for x in prereq),default=0),unlock_alternatives={x:node for x,node in [('deepseek','orbit'),('claude','paper')] if x in prereq},shared=len(a)>1,currency='gold',source='game/data/m18_fun_shop.json#'+v['id'],debit='s5_cosmetics.gd:89–101,204–232'))
for key,cat in [('m18_toy_muyu','toy'),('m18_furn_box','furniture')]:
 b=re.search(r'"'+key+r'":\s*\{([^}]+)\}',ruletext).group(1);name=re.search(r'"name":\s*"([^"]+)',b)[1];price=int(re.search(r'"price":\s*(\d+)',b)[1]);assert re.search(r'"fixed_price":\s*true',b)
 new.append(dict(id=key,name=name,category=cat,slot=cat,price=price,fixed_price=True,targets=[],prereq_any=[],unlock_level=0,unlock_alternatives={},shared=False,currency='gold',source='m18_fun_shop.gd:17–36',debit='s5_companion.gd:165–203'))
assert len({x['id'] for x in base+new})==len(base+new) and len(new)==71 and sum(x['price'] for x in new)==460600
csvout(D/'m18_shop_overlay.csv',new);put(D/'m18_shop_overlay.json',json.dumps({'schema':'m17.m18shop-overlay/v1','status':'current parallel source projection only; not release / purchase evidence','base_growth_sha256':hashlib.sha256((D/'growth.json').read_bytes()).hexdigest(),'m18_shop_sha256':hashlib.sha256(ep.read_bytes()).hexdigest(),'m18_rules_sha256':hashlib.sha256(rules.read_bytes()).hexdigest(),'items':new},ensure_ascii=False,indent=2))
flows=[]
def flow(system,direction,formula,amount,repeat,src,note):flows.append(dict(system=system,direction=direction,formula_condition=formula,amount=amount,repeat=repeat,source=src,interpretation=note))
for cat,name in [('talents','天赋'),('partners','专精'),('garden','小院成长')]:
 v=[x for x in t if x['category']==cat];flow(name,'消费','逐级且父节点已买，通关门槛并足额',sum(x['cost_total'] for x in v),'once per tier','s7_growth.gd:102–129; s5_model.gd:495–518','该分类全部档位合计，详见talents.csv。')
for cat in sorted({x['category'] for x in base}):
 v=[x for x in base if x['category']==cat];flow('M16商城/'+cat,'消费','符合至少一个目标；未拥有且余额足额',sum(x['price'] for x in v),'once per SKU','data/shop_skus.csv#'+cat,f'{len(v)}个SKU合计；不是每次消费。')
flow('M18并行商城增量','消费','与M16互斥口径，不加入原版模拟',460600,'once per SKU','data/m18_shop_overlay.csv','71个独立商品；另见58+2早期快照。')
flow('撕包','消费','普通/高级/豪华；无待翻完包','1900/3900/7900','per pack','s5_app.gd:3682–3707','先扣、已建待领，不等于净损失。')
flow('翻卡','收入','每张本ID本星第一次ceil(1.5×基本回收)，重复×1','视星/包','once per pack settlement','s5_card_collection.gd:256–304;s5_app.gd:settle_card_pack','两种回收均有，原子结算。')
flow('图鉴页','收入','1–5星每星两页，每页实际集齐并打开',60000,'once per page','s5_card_collection.gd:55–80;s5_app.gd:mark_card_dex_pages_viewed','全部10页合计；不能每包再计。')
csvout(D/'growth_flows.csv',flows)
simfile=D/'simulation.json'; sim=js(simfile) if simfile.exists() else None
levels=[dict(lvl=0,m=0,cash=6000)]+[dict(lvl=int(r['level']),m=float(r['cumulative_typical_minutes']),cash=6000+float(r['cumulative_B'])) for r in ll]
def budget(minutes):return [v for v in levels if v['m']<=minutes][-1]
def first_cash(cost,gate=0):return next((v for v in levels if v['cash']>=cost and v['lvl']>=gate),None)
def thousands(n):return format(n,',.0f')
def cats(c):return {'talents':'战斗天赋','partners':'伙伴专精','garden':'小院成长'}[c]
a=[(cats(c),len(q),sum(x['rank_cap'] for x in q),thousands(sum(x['cost_total'] for x in q)),max(max(x['gates']) for x in q)) for c in ['talents','partners','garden'] if (q:=[x for x in t if x['category']==c])]
b=[]
for lev in [0,10,25,40,65,100,130,150,200,250,290,300]:
 r=levels[lev];eligible=[y for y in tiers if int(y['clear_gate'])<=lev and all(next(z for z in t if z['id']==x)['gates'][0]<=lev for x in [y['parent']] if x)]
 b.append((f'G{lev:03}',thousands(r['cash']),len(eligible),thousands(sum(int(z['price']) for z in eligible)),f"{r['m']/60:.2f}"))
q=[]
for x in t:
 if x['category']=='garden':u='经营可选；不是主线硬门槛'
 elif x['core']:u='跨阵容通用；不是必买'
 elif x['id'] in ['bomb','hedge','orbit','paper']:u='提前解锁；自然解锁之后边际价值下降'
 elif x['id'] in ['fog_body','fog_stable','chime','chime_stable','healer_body','claude_body','tide_health','paper_health']:u='有后排威胁时承伤有用；无人打到时低价值'
 elif x['category']=='partners':u='该伙伴、符合触发条件时才有价值'
 else:u='按角色、技能和地图选择，非硬门槛'
 q.append((x['name'],x['prereqs'][0] if x['prereqs'] else '无','/'.join(map(str,x['gates'])),'/'.join(map(str,x['costs'])),thousands(x['cost_total']),x['effects'][0]['text'],u))
h=['# M17｜天赋成长及毕业曲线分析','**建议：保留前期核心价格和4+4粮进化，不把全树毕业当正常通关条件。** 通关与金币同时卡进度。早期数值能改变布阵，后期最大的消费不是进化而是大量条件型永久小加成。此轮为源码与离线收支研究，不改经济，不启动游戏，不声称实机胜率。','## 一张账单',tab(['范围','节点','购买档','总金币','最晚通关门槛'],a),
'全成长54项138档 **3,081,300**；只计战斗天赋+伙伴专精 **2,766,300**。研究定义的“核心”不是强制配置：扎根、守望、高枝、强韧枝芽、厚土、备仓、实穗。父链全部已纳入，一次各点首档 **55,800**，最后须通G040；全部档位 **145,800**，最晚须通G130。不是145,800花完又加55,800。六区顺序首通算额外箱和前哨全领，含开局上限1,963,141，仍缺 **803,159** 才能毕业全部战斗养成，全成长缺 **1,118,159**。关闭刷关与旁支后不存在“只首通某关就毕业”。稀有卡和装扮不是必要战力。',
'## 主线时间与解锁','按 campaign_levels.csv 的B线实际收益模型（首通、典型寻宝；关卡用时混合倍率、每关一次胜，不含重试/菜单时间；不是玩家统计）。表中供给把6000开局金计一次，不扣消费；可买上限是依门槛和父链可开的所有档位总额，不是假设已经购买。',tab(['到达','可支配金币毛额','可达档数','可达档总价','活跃小时'],b),
'优先把钱留给核心且不预支：G040约3.66小时可买齐七首档，G130约14.29小时可买齐核心全阶。不同速度和失败会改用时，其他花费会让金币而不仅是关号成为瓶颈。若通关后每小时净存2万/4万，仅填全成长最小缺口也还要55.9/28.0小时；含装扮更久。这是情景敏感性，不是正常玩家预计刷时。全量混合与并行货架不要混用：48种子七类玩家的时点、达成人数、P10/P50/P90见《M17》总模拟 data/simulation.json 的plan=0 ，其A为偏主线而非纯主线。','## 值得先买什么','扎根立即增加射程8像素；高枝为四远程再加12。自由贴邻不代表所有高地都能覆盖两条路；边界刚好多打一只时才值。厚土+2、备仓+1开局粮能提前招募，也能为第一波后4粮进化预留；实穗使后续收成更有意义，但只对实际种地与收获生效，不进永久钱包。医师低血急救与长颈对甲等不能用全员面板加攻比较。高阶重复类属性可能提供容错，但无证据说它代替选路、AOE、技能联动或关内两次进化。条件技能先用目标受控的战报核验，切勿按无取样=无效处理。',
'薄弱项分四层：①价格微调只先讨论两三个低使用率高阶节点，不动整树；②曲线优先展示下一次真正改变打法的档，不用全体涨价；③开工鼓曾用爆炸名、猫曾写纸盾，有持续时间/长度共用上限，已自然解锁的工具不宜再卖“首次解锁”体验，优先修提示或展示边际值；④以用喜欢的角色完成一场搭配挑战作为可展示的晚期目标，不增天赋等级、不设置战力门票。','## 小院投资回本和机会成本','丰收培育第一档5,200，每株+10，需要额外520株才回本，最后48,000的增量需要4,800株；一块未灌溉白萝卜田每3分钟采满也要26/240小时，四田理论6.5/60小时，额外田成本另算；托管受额度限制不能按持续手采速度。滴灌、储藏和自动收种主要买便利，不是关游戏也能一直生成金币。小院扩地三次16,000+40,000+80,000另算136,000，与315,000小院成长不是同一笔。','## 节点速查与复核','下列为首档实效；逐档实际增量、价格/累计、配置和结算源码均在 data/talents.csv（138行），数字为所需**已通关**关号，0为无关号，父项只需首档；仍需该档余额、前面档顺序。',tab(['项目','前置ID','各档门槛','各档价格','总价','首档实效','定位'],q),'证据：s5_model.gd:495–518（分账与先扣后原子提交）；s7_growth.gd:95–129（前置与已通关）；s5_balance.gd、s5_campaign_skills.gd、m13_identity.gd、M14生成宿主对应行号逐档记录。M16历史专项核过G001、G002各1600与G003扎根1500；当前研究不是新开档实测。']
put(M/'M17-天赋成长及毕业曲线分析.md','\n\n'.join(h))

