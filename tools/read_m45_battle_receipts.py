"""Read back native runs for the current nine frozen IDs. Never launches Godot.
Old design iterations cannot fulfill a current candidate. Failed/partial runs stay visible."""
import argparse,json
from pathlib import Path
from collections import defaultdict,Counter
ROOT=Path(__file__).resolve().parents[1]
QA=ROOT/'tmp/checks'
FROZEN=ROOT/'game/tests/m45_frozen'


def read(p):return json.loads(p.read_text(encoding='utf-8-sig'))


def row_natural(n):
    first=n['waves'][0] if n['waves'] else {}
    actors=[]
    for x in first.get('actions',[]):
        if x and x[0]=='recruit':actors.append([x[1],x[2],x[3]])
    wings=[]
    for w in n['waves']:
        special={k:v for k,v in w.items() if any(q in k for q in ('first_hit','first_guard','actual_first','treasure_events','hunt_events','hunt_receipts','first_chest','first_box','treasure_receipts','contact_receipt','guard_hit','first_impact','box_receipt','treasure_hits','guard_receipts','treasure_timeline','hit_receipt','strike_receipt','hit_site','attack_source','actual_tactics','combat_receipts','native_trace','native_receipts'))}
        post=w.get('outpost',{})
        wings.append({'w':w['wave'],'start_food':w['grain0'],'prep_food':w['prepared_food'],'end_food':w['grain1'],'spawns':w['direct_count'],'first_combat_tick':w.get('first_hit',-1),'last_hit':w.get('last_hit',-1),'real_guard_actions':w['actions'],'kills':w['kills'],'leaks':w['leaks'],'warehouse_after':w['hp1'],'native_ranged':w['ranged_phases'],'treasure_hp':w['treasure'],'native_extra':special,'outpost':{k:post[k] for k in ('hp','max_hp','swings','landed','recover','recoveries') if k in post}})
    return {'policy':n['policy'],'phase':n['phase'],'hp':n['hp'],'grain':n['grain'],'sim_reward':n['paid'],'starting_grain':n['start_food'],'opening_units':actors,'retry':n.get('retry'),'first_real_guard_hits':n.get('first_real_guard_hits',{}),'real_chest_breaks':n.get('real_chest_breaks',{}),'waves':wings}


def collect():
    docs={}
    for p in sorted(FROZEN.glob('Q*-?.json')):
        c=read(p);docs[c['candidate_id']]={'id':c['id'],'candidate_id':c['candidate_id'],'waves':[w['spawns'] for w in c['wave']['waves']],'qualification':None,'natural':None,'failed_or_incomplete':[]}
    ignored=0
    for p in sorted(QA.glob('m45-Q*/m45_battle.json'),key=lambda p:p.parent.name.split('-')[-1]):
        try:d=read(p)
        except (ValueError,OSError):continue
        build=d.get('builds',[])
        if not build:continue
        b=build[0];ident=b.get('candidate_id','')
        if ident not in docs:ignored+=1;continue
        doc=docs[ident];rp=p.relative_to(ROOT).as_posix()
        if d.get('failures') or not d.get('complete'):
            doc['failed_or_incomplete'].append({'path':rp,'errors':d.get('failures',[]),'done':d.get('complete',False)});continue
        q=b.get('qualification')
        if q and q.get('entries'):doc['qualification']={'path':rp,'entries':q['entries'],'note':q['technical_notes'],'actor_radius_checks':q.get('actor_radius_checks',q.get('actor_ranges'))}
        if d.get('natural'):doc['natural']={'path':rp,'runs':[row_natural(n) for n in d['natural']]}
    errors=[];counts=Counter()
    for doc in docs.values():
        q=doc['qualification'];n=doc['natural'];ws=doc.pop('waves')
        if q:
            if len(q['entries'])!=len(ws):errors.append(doc['id']+' missing native wave')
            for r,s in zip(q['entries'],ws):
                counts['qualified_waves']+=1;counts['enemies']+=r['actual'];counts['unforced']+=len(r['unforced_pairs']);counts['same']+=r['same_tick'];counts['controlled_frames']+=r['external_frames']
                if r['actual']!=len(s) or r['last_spawn']!=s[-1]['at_tick'] or r['same_tick'] or r['unforced_pairs'] or r['unforced_frames']:errors.append(doc['id']+'/W'+str(r['wave'])+' native queue/overlap/endpoint mismatch')
        else:errors.append(doc['id']+' 没有本版逐波时序')
        if n:
            ids=set()
            for run in n['runs']:
                if run['policy'] in ids:errors.append(doc['id']+' 重复策略凭据')
                ids.add(run['policy'])
                for i,r in enumerate(run['waves']):
                    if i>=len(ws) or r['spawns']!=len(ws[i]):errors.append(doc['id']+' 自然局波表不符')
                if run['phase']=='victory':
                    counts['wins']+=1
                    if len(run['waves'])!=len(ws):errors.append(doc['id']+'胜利时未走全波')
                elif run['phase']=='defeat':
                    counts['losses']+=1
                    if not run['retry']:errors.append(doc['id']+' 战败未验证重试')
            if doc['id'].endswith('-A') and not {'spread','forward','unattended'}.issubset(ids):errors.append(doc['id']+' 推荐图欠三种正常经济对照')
        elif doc['id'].endswith('-A'):errors.append(doc['id']+' 推荐图缺正常经济实战')
    if len(docs)!=9:errors.append('冻结注册表非9候选')
    return {'candidates':sorted(docs.values(),key=lambda x:x['id']),'counts':dict(counts),'ignored_obsolete_runs':ignored,'errors':errors}


def text_report(data):
    msg=['# M4/M5 第一阶段：最终候选真实战斗回执','',
         '以当前 9 个绝对候选 ID 配对原始 Godot 结果；试生成旧 ID、未完成或失败运行不会充作通过。选定波次的远端单守卫验证，与从头到尾的正常粮实战分开。','',
         '|候选|真实每波来敌|同口同帧 / 无外力持续对|受外力靠近帧¹|','|---|---|---:|---:|']
    for x in data['candidates']:
        if not x['qualification']:msg.append('|'+x['id']+'|未收到|未测|未测|');continue
        q=x['qualification'];es=q['entries'];msg.append('|[{}](../../{})|{}|{} / {}|{}|'.format(x['id'],q['path'],'、'.join(str(r['actual']) for r in es),sum(r['same_tick'] for r in es),sum(len(r['unforced_pairs']) for r in es),sum(r['external_frames'] for r in es)))
    msg+=['','¹ 已发生控制、被拦、施法停步或速度改变的单位单列；不是把所有怪无条件清零，也不是掉帧或画面性能。逐波真值含最小/P10间距、出场末tick、首接战和真实前哨挥击。','','|推荐/投资|W1 首次战斗 tick²|仓血 / 结果|宝物模拟金|开局投入（角色@真实格）|','|---|---:|---|---:|---|']
    names={'bigmouth':'大嘴','longneck':'长颈','mushroom':'蘑菇','healer':'医师','bell':'铃铛','deepseek':'鸡太美','claude':'萝卜猫','fog':'雾团'}
    strategy={'spread':'分散投资','forward':'前压花粮','unattended':'单大嘴不补防'}
    for x in data['candidates']:
        if not x['id'].endswith('-A') or not x['natural']:continue
        for r in x['natural']['runs']:
            w=r['waves'];msg.append('|[{} {}](../../{})|{}|{} / {}|{}|{}|'.format(x['id'],strategy.get(r['policy'],r['policy']),x['natural']['path'],w[0]['first_combat_tick'] if w else '未测',r['hp'],{'victory':'胜','defeat':'败'}.get(r['phase'],r['phase']),r['sim_reward'],'、'.join(names.get(k,k)+'@'+str(site) for k,site,_ in r['opening_units'])))
    msg+=['','² 主线真实战斗报告中的首个 hit/拦截/弹道等已登记事件；不是“潜在射程”或以动画第一帧推算。真实守卫造成伤害的实例 ID / 地图脚格、宝物击碎时刻下列另报。起始粮不含当波可合法收成；模拟宝物金不进正式钱包。','']
    for x in data['candidates']:
        if not x['id'].endswith('-A') or not x['natural']:continue
        for r in x['natural']['runs']:
            receipts=r.get('first_real_guard_hits',{})
            hits=[(k,v) for k,v in (receipts.items() if isinstance(receipts,dict) else enumerate(receipts)) if v and isinstance(v,dict)]
            hits.sort(key=lambda item:int(item[0]))
            if not hits:continue
            first=hits[0][1];br=r.get('real_chest_breaks',{})
            treasures='、'.join({'box':'木箱','hay':'草垛','vault':'金库'}.get(k,k)+' W'+str(v['wave'])+'/'+str(v['tick'])+'t' for k,v in br.items()) if isinstance(br,dict) else ''
            msg.append('{} {}：W{} 守卫首击 {} #{} @格{}，{}t 命中 {}；清箱 {}。'.format(x['id'],strategy.get(r['policy'],r['policy']),int(hits[0][0])+1,names.get(first.get('actor'),first.get('actor')),first.get('id'),first.get('foot'),first.get('tick'),first.get('target'),treasures or '本局没有击碎'))
    for x in data['candidates']:
        if x['id'].startswith('Q02') and x['natural']:
            vals=[]
            for r in x['natural']['runs']:
                hp=[str(w['outpost']['hp']) for w in r['waves'] if 'hp' in w['outpost']]
                sw=[int(w['outpost'].get('landed',0)) for w in r['waves']]
                vals.append(strategy.get(r['policy'],r['policy'])+' 波末前哨血 '+'→'.join(hp)+'，末次累计命中 '+str(sw[-1] if sw else '未测'))
            msg.append('**'+x['id']+' 前哨**：'+'；'.join(vals)+'。')
    msg+=['','原生战斗记录见表内链接，另有 [同ID汇总JSON](../../tmp/checks/m45-battle-readback/receipts.json)。正常经济的两种投入能否产生足够有趣的取舍仍须本人试玩；胜负只是可运行性，不代表平衡已定。']
    if data['errors']:msg+=['','**仍待验证**：'+'；'.join(data['errors'])+'。']
    return '\n'.join(msg)+'\n'


def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--publish',action='store_true',help='write current-ID readback to QA dir and repo handoff');a=ap.parse_args()
    d=collect();print(d['counts'],d['errors'])
    if not a.publish:return
    out=QA/'m45-battle-readback/receipts.json';out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(d,ensure_ascii=False,indent=1),encoding='utf-8')
    (ROOT/'design/garden-guard/M4-M5第一阶段-真战斗波量与战术回执.md').write_text(text_report(d),encoding='utf-8',newline='\n')
    if d['errors']:raise SystemExit(2)
if __name__=='__main__':main()
