"""M17只读抽取：永久养成、交易SKU与研究用输入；不启动游戏，不打开存档。
在项目任何工作目录运行本文件，唯一写入目录为 design/garden-guard/m17。
"""
from pathlib import Path
import csv,json,re,hashlib,math,sys
from collections import Counter
HERE=Path(__file__).resolve().parent.parent
ROOT=HERE.parents[2]; DATA=HERE/"data"; EVID=HERE/"evidence"
GAME=ROOT/"game"; GD=GAME/"scripts/garden_guard"
def rd(p):return Path(p).read_text(encoding="utf-8-sig")
def j(p):return json.loads(rd(p))
def conf(n):return j(GAME/"data"/n)
def pos(p,needle):
 p=Path(p);ls=rd(p).splitlines()
 return f"{p.relative_to(ROOT).as_posix()}:{next((i for i,l in enumerate(ls,1) if needle in l),1)}"
def outjson(n,x): (DATA/n).write_text(json.dumps(x,ensure_ascii=False,indent=1)+"\n",encoding="utf8")
def tab(n,rows):
 with (DATA/n).open("w",encoding="utf-8-sig",newline="") as f:
  w=csv.DictWriter(f,fieldnames=list(dict.fromkeys(k for r in rows for k in r)));w.writeheader()
  for r in rows:w.writerow({k:json.dumps(v,ensure_ascii=False,separators=(',',':')) if isinstance(v,(list,dict)) else v for k,v in r.items()})
def gdict(file,key):
 s=rd(GD/file); a=re.search(r'^const '+key+r'\s*:?=\s*\{',s,re.M).end()
 return {m[1]:m[2] for m in re.finditer(r'^\s*"([^"]+)":\s*(\{.+?\})[,]?$',s[a:s.index('\n}',a)],re.M)}
def gnum(s):return int(s[1:]) if s else 0
econ=conf('economy_v3.json');growth=conf('s7_1c_growth.json')
roles={'bigmouth':'菜叶柯基','healer':'叶帽医师','fog':'雾团守护','bell':'铃铛团子','deepseek':'鸡太美','claude':'萝卜猫','longneck':'长颈哨兵','mushroom':'蘑菇投手'}
def identity(s):return s.replace('大嘴守卫','菜叶柯基').replace('大嘴','菜叶柯基')
def extract_talents():
 nodes0=gdict('s5_progress.gd','NODES')
 nodes={i:json.loads(re.sub(r'Vector2\([^)]*\)','null',v)) for i,v in nodes0.items()}
 assert set(nodes)==set(econ['talents'])
 cats={k:dict(v) for k,v in growth.items() if k in ['talents','partners','garden']}
 for i,v in nodes.items():
  cur=i;d=0
  while nodes[cur]['parent']:d+=1;cur=nodes[cur]['parent']
  lev=dict(cost=int(econ['talents'][i]),gate=growth['campaign_talent_gates'].get(i,econ['talent_gates'].get(str(d),'')),text=v['effect'],effects=conf('s5_balance_v2.json')['talent_mapping'][i]);cats['talents'][i]=dict(name=v['name'],parent=v['parent'],levels=[lev]+cats['talents'].get(i,{}).get('levels',[]))
 nm=json.loads(re.search(r'const PERK_NAMES:=({.+})',rd(GD/'m13_identity.gd'))[1]);core={'roots','reach','strike','watch','nurture','pantry','harvest_yield'}
 items=[];tiers=[]
 for category,pool in cats.items():
  for id,s in pool.items():
   levels=s['levels'];costs=[int(x['cost']) for x in levels];gs=[gnum(x['gate']) for x in levels];parent=s.get('parent','')
   source=pos(GD/'s5_progress.gd',f'"{id}":') if id in nodes else pos(GAME/'data/s7_1c_growth.json',f'"{id}":')
   r=dict(id=id,name=nm.get(id,s['name']),category=category,costs=costs,gates=gs,unlock_level=gs[0],prereqs=[parent] if parent else [],core=id in core,core_rank_limit=1 if id in core else 0,rank_cap=len(costs),cost_total=sum(costs),actor=s.get('actor',nodes.get(id,{}).get('actor','')),source=source,effects=[])
   for index,level in enumerate(levels):
    effects=dict(level['effects']);note='';txt=identity(level['text'])
    ep='s5_balance.gd:390–430；s5_combat_v2.gd:1079–1131,1280–1285；s5_model.gd:776,1077–1135；s7_growth.gd:131–164'
    if id in ['orbit','paper']:note='影响生活伙伴，可提前购买该角色专属商品；不替代战役招募里程碑。'
    if id=='commands':effects={'first_active_grain_discount':1};txt='本关第一次成功施放消耗1粮，其后2粮；不增加次数。';ep='s5_model.gd:483–488,842–851'
    if id in ['bomb_force','bomb_finish']:effects={'drum_duration_ticks':3};txt='开工鼓加速额外 +3 tick（0.15秒），共同额外上限24 tick；不是爆炸伤害。';ep='s5_campaign_skills.gd:301；s5_model.gd:1243–1245'
    if id=='paper_guard' or id=='spec_claude':effects={'cat_fire_lane_length_px':4};txt='同路火区总长增加4像素，纸系同类增益总上限+16；不是旧结界盾。';ep='m13_identity.gd:23–36；m14/generated/core/m12_combat.gd（见效用引用索引）'
    if id=='paper_reach':effects={'cat_throw_range_px':12};txt='萝卜猫火萝卜基础投掷距离+12。';ep='m13_identity.gd:23–36；s5_balance.gd:390–430'
    if id=='spec_fog':effects={'heavy_rain_ticks':4};txt='强雨额外+4 tick（0.2秒），不叠加慢速强度。';ep='m13_identity.gd:23–36；m14/generated/core（见效用引用索引）'
    if id=='signal' and index>0:txt='顺垄豆车每次碰撞额外伤害+4（不是旧单目标哨击）。';ep='s5_campaign_skills.gd:267；s5_model.gd:1236–1238'
    if id=='whistle_duration':effects={'bean_cart_travel_px':25};ep='s5_campaign_skills.gd:137'
    if id=='bomb_reach':ep='s5_campaign_skills.gd:177–182；s5_model.gd:1250'
    if id=='care':ep='s5_model.gd:1130–1140'
    if category=='garden':ep='s5_companion.gd:685–812；s5_model.gd:495–518';note='小院经营，与战场粮分账。'
    if category=='partners':note='对该伙伴特定动作生效；不是额外进化等级。'
    if id in ['front_guard','bark']:note='增加柯基承伤而非阻挡人数；仓库没有回血。'
    if id in ['bomb','hedge']:note='提前开放；无需用付费节点再购买自然已开的技能。'
    r['effects'].append(dict(text=txt,delta=effects))
    tiers.append(dict(id=id,name=r['name'],rank=index+1,max_rank=len(levels),category=category,parent=parent,clear_gate=gs[index],price=costs[index],cumulative=sum(costs[:index+1]),core=id in core,actual_effect=txt,delta=effects,interpretation=note,source_config=source if index==0 and id in nodes else pos(GAME/'data/s7_1c_growth.json',f'"{id}":'),source_logic=ep,offer_and_debit='s7_growth.gd:102–129; s5_model.gd:495–518'))
   items.append(r)
 assert all(not r['prereqs'] or r['prereqs'][0] in {a['id'] for a in items} for r in items)
 return items,tiers
def extract_shop():
 rows=[];pg=conf('campaign_s7/progression.json');gates={k:gnum(v) for k,v in pg['recruit_after'].items()}|{k:0 for k in pg['initial']}
 def add(id,name,category,price,targets,src,currency='gold',eligible=True,default=False,repeats=False,state='可购买',qty=0,unit='',detail='',source_logic='s5_cosmetics.gd:55–97,199–228'):
  req=list(targets) if targets and all(t in roles for t in targets) else []
  g=min([gates[t] for t in req],default=0)
  r=dict(id=id,name=name,category=category,price=int(price),currency=currency,unlock_level=g,prereq_any=req,unlock_alternatives={k:v for k,v in {'claude':'paper','deepseek':'orbit'}.items() if k in req},targets=list(targets),is_purchasable=bool(eligible),owned_default=bool(default),repeatable=repeats,status=state,exchange_n=qty,exchange_item=unit,usage=detail,source=src,source_logic=source_logic)
  rows.append(r);return r
 gardenx=gdict('s5_garden.gd','EXCHANGES');m16=rd(GD/'m16_wardrobe.gd')
 hats=set(json.loads(re.search(r'const SUPPORT_HATS := (\[.+?\])',m16)[1]));keep=set(json.loads(re.search(r'const HAT_WEARERS := (\[.+?\])',m16)[1]))
 token=gdict('s5_cosmetics.gd','ARCADE_TOKENS')
 token={json.loads(v)['item']:(k,json.loads(v)) for k,v in token.items()}
 raws=[]
 for filename,keys in [('s5_shop_catalog.json','items'),('s5_shop_expansion.json','items'),('s5_shop_disguises.json','items'),('s5_shell_thrower.json','item'),('s7_chestnut_slinger.json','item'),('s5_battle_support.json','items'),('s5_shop_scene_models.json','items'),('s5_shop_scenes.json','items')]:
  v=conf(filename)[keys]
  for a in v if isinstance(v,list) else [v]:raws.append((a,pos(GAME/'data'/filename,f'"{a["id"]}"')))
 for sym,constid in [('CUFF','CUFF'),('MOTH','MOTH')]:
  line=next(l.strip().strip(',') for l in m16.splitlines() if '{"id":'+sym+',' in l)
  for var in ['CUFF','MOTH','MOTH_TARGETS']:
   val=re.search(r'const '+var+r' := (.+)$',m16,re.M)[1]
   line=line.replace(':'+var+'.duplicate()',':'+val).replace(':'+var+',',':'+val+',')
  a=json.JSONDecoder().raw_decode(line)[0];raws.append((a,pos(GD/'m16_wardrobe.gd','{"id":'+sym+',')))
 for a,src in raws:
  id=a['id'];ts=list(a['targets']);k=a['kind'];price=int(a['price'])*int(econ['shop'].get(k,econ['shop']['standard']));currency='gold';qty=0;unit='';state='可购买'
  if k=='hat' or id in hats:ts=[t for t in ts if t in keep]
  if not ts:state='已下架；只保留历史所有权';price=0;currency='unavailable'
  if id in gardenx:x=json.loads(gardenx[id]);qty=x['amount'];unit=x['crop'];price=0;currency='material';state='材料兑换'
  if id in token:aid,x=token[id];qty=x['cost'];unit=aid;price=0;currency='token';state='徽章兑换'
  detail='场景物件对应的田地/种子/车/筐；不改变属性' if k=='scene' else '依对应目标：守卫E0主线/小院/桌宠，敌人主线，进化本体优先；打字固定默认外观'
  r=add(id,a['name'],k,price,ts,src,currency,bool(ts),False,False,state,qty,unit,detail);r['archived_targets']=a['targets'] if ts!=a['targets'] else []
 for v in conf('s7_4_landmark_homes.json')['skins']:
  ok=v['role']=='shop' and not v['available_by_default'] and isinstance(v['price_gold'],(int,float)) and v['price_gold']>0
  r=add(v['skin_id'],v['name'],'warehouse',v['price_gold'] if ok else 0,['scene_home'],pos(GAME/'data/s7_4_landmark_homes.json',v['skin_id']),'gold' if ok else ('free' if v['available_by_default'] else 'unavailable'),ok,v['available_by_default'],False,'可购买' if ok else '区域默认，不作为可购SKU' if v['available_by_default'] else '无定价候选','', '',v['region_id']+'仅对应区域、按路口朝向；四向只买一款','s7_4_landmark_homes.gd:97–130');r['region']=v['region_id']
 for tox,b in gdict('s5_companion.gd','TOYS').items():
  v=json.loads(b);add('toy/'+tox,v['name'],'toy',v['price']*econ['shop']['standard'],[],pos(GD/'s5_companion.gd',f'"{tox}":'),detail='桌宠/小院相关互动；小铃球既是玩具也是可摆家具，但权益只买一次。',source_logic='s5_companion.gd:163–177,195–201')
 for fid in re.findall(r'"([^"]+)"',re.search(r'func buy_furniture.+?if id not in (\[.+?\])',rd(GD/'s5_companion.gd'),re.S)[1]):
  v=json.loads(gdict('s5_pet_profiles.gd','FURNITURE')[fid].replace('-.','-0.'));add('furniture/'+fid,v['name'],'furniture',v['price']*econ['shop']['standard'],[],pos(GD/'s5_pet_profiles.gd',f'"{fid}": {{"name"'),detail='桌宠菜单真实购买；音乐盒家具和同名玩具是独立权益。',source_logic='s5_companion.gd:179–193; s6_pet_menu.gd:914–929')
 add('field_water','田园浇水壶','consumable',int(re.search(r'const PRICE := (\d+)',rd(GD/'s7_harvest_water.gd'))[1]),[],pos(GD/'s7_harvest_water.gd','const PRICE'),repeats=True,detail='备战时消耗，库存可重复买，不计收藏毕业。',source_logic='s7_harvest_water.gd:12–36')
 for id,p in econ['packs'].items():add('pack/'+id,p['name'],'pack',p['price'],[],pos(GAME/'data/economy_v3.json',f'"{id}":'),repeats=True,detail='游乐园：可反复购买，75格图鉴；卡不是金币零售价SKU。',source_logic='m14/generated/core/candidate_base.gd:3457–3497')
 assert len({x['id'] for x in rows})==len(rows)
 return rows
def main():
 DATA.mkdir(parents=True,exist_ok=True);EVID.mkdir(parents=True,exist_ok=True);tal,tiers=extract_talents();shop=extract_shop()
 pool=[d['id'] for k in ('guardians','enemies') for d in conf('s5_balance_v2.json')[k] if not d.get('spawn_only',False)]
 cards={'packs':econ['packs'],'rules':econ['card_rules'],'pool_size':len(pool),'pool_ids':pool,'page_gold_per_star':int(econ['card_page_per_star']),'policy':'same-style pity; distinct identities within each pack; first id×star = ceil(1.5x); page claim requires eligible page open'}
 outjson('growth.json',dict(schema='m17.growth.1',core_definition='Seven generalist nodes; core_rank_limit 1 for foundation; core all ranks for mature core. Not all combat growth.',talents=tal,shop=shop,cards=cards));tab('talents.csv',tiers);tab('shop_skus.csv',shop)
 print('nodes/tiers',len(tal),len(tiers),'by cost',dict((k,sum(x['cost_total'] for x in tal if x['category']==k)) for k in ('talents','partners','garden')))
 print('shop',len(shop),len([x for x in shop if x['currency']=='gold' and not x['repeatable']]),sum(x['price'] for x in shop if x['currency']=='gold' and not x['repeatable']))
if __name__=='__main__':main()
