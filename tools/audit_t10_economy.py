"""T10/11 reversible worksheet. Reads authored data; never writes a save or game config."""
from __future__ import annotations
import argparse, csv, json, re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
DATA=ROOT/'game/data'
GAME=ROOT/'game/scripts/garden_guard'
def read(p):return json.loads(p.read_text(encoding='utf-8-sig'))
def gate(s):return int(s[1:]) if s else 0
def growth(ec,g):
    text=(GAME/'s5_progress.gd').read_text(encoding='utf-8')
    nodes=dict(re.findall(r'^\s*"(\w+)":\s*{\s*"name"\s*:\s*"[^"]+",\s*"parent"\s*:\s*"(\w+)"',text,re.M))
    nodes.setdefault('roots','')
    result={}
    for k,price in ec['talents'].items():
        depth=0; parent=k
        while nodes[parent]:depth+=1;parent=nodes[parent]
        required=g['campaign_talent_gates'].get(k,ec['talent_gates'].get(str(depth),''))
        result[k]=(nodes[k],[{'gate':required,'cost':int(price)}]+g['talents'].get(k,{}).get('levels',[]))
    for k,v in g['talents'].items():result.setdefault(k,(v.get('parent',''),v['levels']))
    return result
def budget_run(rows, nodes, multiplier, shop):
    # Continuous illustrative policy, not the independently rebuilt C benchmark: reserve 48% of gross for other uses.
    priority='roots watch bark herbs reach strike commands aid spore nurture paper orbit pantry harvest_yield sentinel front_guard harvest_shield'.split()
    priority+=sorted(nodes.keys()-set(priority));owned={k:0 for k in nodes}; purchases={};ledger=[];spent=0; forecasts={}
    for n,row in enumerate(rows):
        gross=row['no_hunt']+row['treasure_'+multiplier];allowance=gross*52//100
        if n>=2: # G003 onward, end-of-G002 enters G003.
            changed=True
            while changed:
                changed=False
                for k in priority:
                    parent,levels=nodes[k];i=owned[k]
                    if i>=len(levels) or (parent and not owned[parent]):continue
                    rank=levels[i];p=int(rank['cost'])
                    if gate(rank['gate'])>n or spent+p>allowance:continue
                    spent+=p;owned[k]+=1;changed=True;purchases[k+'/'+str(i+1)]=n
        left=gross-spent
        for k,v in shop.items():
            if k not in forecasts and left>=v:forecasts[k]=n
        ledger.append({'purchases':sum(owned.values()),'spend':spent,'remaining':left})
    return ledger,purchases,forecasts
def run(a):
    ec=read(DATA/'economy_v3.json');g=read(DATA/'s7_1c_growth.json'); world=read(DATA/'campaign_s7/world.json')
    src=(GAME/'economy/rules.gd').read_text(encoding='utf-8');assert 'config().campaign.get(id, authored)' in src
    gold_src=(ROOT/'game/tests/treasure_model.gd').read_text(encoding='utf-8');gold=json.loads(re.search(r'const GOLD = (\{.*?\})',gold_src).group(1))
    caps=read(a.geometry); assert not caps['failures'] and len(caps['stages'])==300
    indexed={s['id']:s for s in caps['stages']}
    total=first=chapter=near=full=replay=0;rows=[dict(level='G000',no_hunt=int(ec['opening']),treasure_none=0,treasure_near=0,treasure_all=0)]
    for r in world['regions']:
        for ch in r['chapters']:
            for entry in ch['levels']:
                id=entry['id']; stage=read(ROOT/'game'/entry['path'][6:]);q=ec['campaign'].get(id,stage.get('economy',{}))
                assert stage['id']==id and all(v in q for v in ('first','chapter_end','replay'))
                sites=indexed[id]['treasures']; assert len(sites) in [0,3]
                first+=q['first'];chapter+=q['chapter_end'];replay+=q['replay']
                near+=sum(gold[s['id']] for s in sites if s['id']=='box')
                full+=sum(gold[s['id']] for s in sites)
                rows.append(dict(level=id,base=q['first'],chapter=q['chapter_end'],replay=q['replay'],first_cum=first,chapter_cum=chapter,
                                 no_hunt=int(ec['opening'])+first+chapter,treasure_none=0,treasure_near=near,treasure_all=full))
    nodes=growth(ec,g);shop={};items=read(DATA/'s5_shop_catalog.json')['items']+read(DATA/'s5_shop_expansion.json')['items']
    prices={item['id']:int(item['price']*ec['shop'].get(item.get('kind',''),ec['shop']['standard'])) for item in items}
    highest=max(prices,key=prices.get);water=int(re.search(r'const PRICE := (\d+)',(GAME/'s7_harvest_water.gd').read_text()).group(1))
    shop['field_water']=water;shop['straw_hat']=prices['straw_hat'];shop[highest]=prices[highest]
    accounts={};purchase_log={};shop_timing={}
    for policy in ('none','near','all'):
        accounts[policy],purchase_log[policy],shop_timing[policy]=budget_run(rows,nodes,policy,shop)
    chapters=[]
    for n in range(10,len(rows),10):
        chunk=rows[n-9:n+1];last=rows[n]
        line={'chapter_ends':last['level'],'first':sum(r['base'] for r in chunk),'chapter_bonus':sum(r['chapter'] for r in chunk)}
        for key in ('none','near','all'):
            line[key+'_chapter_boxes']=last['treasure_'+key]-rows[n-10]['treasure_'+key]
            line[key+'_total']=last['no_hunt']+last['treasure_'+key]
            line[key+'_talent_ranks']=accounts[key][n]['purchases']
            line[key+'_talent_spend']=accounts[key][n]['spend']
        chapters.append(line)
    a.output.mkdir(parents=True,exist_ok=True)
    with (a.output/'chapters.csv').open('w',newline='',encoding='utf-8-sig') as f:
        w=csv.DictWriter(f,chapters[0]);w.writeheader();w.writerows(chapters)
    timely={k:{'earlier':{},'later':{},'only_here':{}} for k in ('near','all')}
    for mode,res in timely.items():
        for key,when in purchase_log[mode].items():
            deadline=purchase_log['none'].get(key)
            if deadline is None:res['only_here'][key]=when
            elif when<deadline:res['earlier'][key]=[deadline,when]
            elif when>deadline:res['later'][key]=[deadline,when]
    result={'method':'Static conditional envelope 300 clears once. No idle/other modes/mission tips/outpost/defeat/repeats. near=first 10-gold chest once per eligible win, all=all eligible boxes; neither is observed. Never force clearing.',
      'growth_assumption':'each completed stage entering G003 or later spends up to 52% cumulatively on valid talents alone, common branches first; no stars or shopping, one deterministic policy not player behaviour',
      'authoritative_index_sha':__import__('hashlib').sha256((DATA/'campaign_s7/world.json').read_bytes()).hexdigest(),
      'authored':{'stages':len(rows)-1,'first':first,'chapter_end':chapter,'opening':int(ec['opening']),'no_hunt_total':rows[-1]['no_hunt'],'replay_each_once':replay},
      'treasure_envelope':{'near':near,'full':full,'eligible_levels':300-len(caps['treasure_disabled']),'no_treasure':caps['treasure_disabled'],'narrow_sites':caps['sites_with_one_free_pad']},
      'talents':{'nodes':len(nodes),'rank_count':sum(len(l) for _,l in nodes.values()),'max_cost':sum(int(v['cost']) for _,l in nodes.values() for v in l),'star_ranks':sum(len(l['levels']) for l in g['partners'].values()),'star_cost':sum(int(rank['cost']) for l in g['partners'].values() for rank in l['levels'])},
      'chapter_detail':chapters,'purchase_at':purchase_log,'purchase_changes':timely,'shop_costs':shop,'shop_earliest_if_no_other_spending_after_simulated_talents':shop_timing}
    (a.output/'economy.json').write_text(json.dumps(result,indent=2,ensure_ascii=False),encoding='utf-8')
    print(result['authored'],result['treasure_envelope']['full'],result['talents'],shop,shop_timing)
    for mode,v in timely.items():print(mode,{k:len(vv) for k,vv in v.items()}, 'max_adv', max([i-j for i,j in v['earlier'].values()] or [0]), list(v['earlier'].items())[:5])
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--geometry',type=Path,default=ROOT/'tmp/checks/dot-preflight-1797856994353/rework_applicability_test.json')
    p.add_argument('--output',type=Path,default=ROOT/'tmp/checks/t10-economy-20261221')
    run(p.parse_args())
