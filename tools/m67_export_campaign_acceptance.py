"""Export exactly 300 current M67 campaign rows from signed real-model receipts, no Godot."""
from pathlib import Path
import argparse,csv,json
from m67_qa_build import ROOT,model_build
from m67_review_receipts import specialized_current
from m67_effective import load
from run_m67_qa import stamp
Q=ROOT/'tmp/checks/m67-qa'
MECH={'warehouse':'守仓','multilane':'多路守仓','outpost':'前哨守护','dual':'双筐分防','escort':'运菜护送','boss':'首领','sluice':'自动水闸','counterraid':'反攻拆窝','harvest':'收获/订单'}
TAG={'teaching':'教学','relief':'缓冲','normal':'普通','boss':'首领','tactical':'战术','challenge':'挑战'}
END={'victory':'胜','defeat':'败','prep':'备战未终局','battle':'战斗未终局'}
def read(p):return json.loads(Path(p).read_bytes())
def pathof(location):
    p=(Q/location/'m67_qa_runner.json' if location.startswith('batch-') else ROOT/location).resolve()
    if not p.is_relative_to(ROOT) or not p.is_file():raise ValueError(p)
    return p.relative_to(ROOT).as_posix()
def uniq(paths):return ' | '.join(dict.fromkeys(pathof(str(x)) for x in paths if x))
def recap(r):return str(r['profile'])+'：'+END.get(r['outcome'],r['outcome'])+'；'+('双筐 '+','.join(map(str,r['special_goal']['dual_hp'])) if r.get('special_goal',{}).get('dual_hp') else '仓 '+str(r.get('hp','')))
def main():
    pa=argparse.ArgumentParser();pa.add_argument('summary',type=Path);pa.add_argument('output',type=Path);args=pa.parse_args()
    s=read(args.summary);assert s['model_build']==model_build() and s['frozen_count']==300 and s['wave_qualification']['maps']==300
    out=[];vs=0;winner_cols=['C胜证来源','C获胜策略','C获胜原始证据'];allfail=0
    for n in range(1,301):
        g=f'G{n:03}';v=s['levels'][g];c,e=load(g,'C');b=c['brief'];pro=v['profiles'];proof=[]
        for a in ('A','C','D'):
            cc,ee=(c,e) if a=='C' else load(g,a); sid=stamp(g,a,cc,ee);assert pro[a].get('loaded')
            # Every accepted ordinary record and the C wave table must still
            # identify the live candidate, profile, rules and waves.
            names={z['proof'] for z in pro[a]['attempts']}|({v['references']['qualification']} if a=='C' else set())
            for name in names:
                d1=read(ROOT/pathof(name));actual=next(x for x in d1['results'] if x['level']==g and x['growth_profile']==a)
                assert all(actual.get(k)==val for k,val in sid.items() if k!='growth_hash'),(g,a,name)
        cw=pro['C']['waves'];refs=[v['references']['qualification']];cor=pro['C'].get('qualification_resolution',{});refs.extend(x for x in (cor.get('original'),cor.get('independent_proof')) if x)
        row={'关号':g,'名称':b['title'],'区域':b['region_title'],'机制':MECH[v['mechanism']],'难度标签':TAG[b['difficulty']],'波数':len(cw),'每波真实直接来敌':' / '.join(str(w['actual']) for w in cw),'本关直接来敌合计':sum(w['actual'] for w in cw),'关卡候选签名':c['candidate_id'],'实际波表签名':stamp(g,'C',c,e)['waves_sha']}
        for a in ('A','C','D'):
            z=pro[a];rs=z['attempts'];mixed=[(z2['proof'],r) for z2 in z.get('mixed_job_facts',[]) for r in z2.get('observations',[])]
            row[a+'常规策略与真实终局']=' | '.join([recap(r) for r in rs]+[r['strategy']+'：'+END.get(r['phase'],r['phase'])+'（同包局部）' for _,r in mixed])
            row[a+'常规完整包真败局数']=sum(r['outcome']=='defeat' for r in rs)
            row[a+'常规完整包已真实重试败局数']=sum(r['outcome']=='defeat' and bool((r.get('retry') or {}).get('applied')) for r in rs)
            row[a+'常规原件']=uniq([r['proof'] for r in rs]+[p for p,_ in mixed])
            if a=='C':
                proof.extend(('常规',r['profile'],r['proof']) for r in rs if r['outcome']=='victory')
                row['C混合包补记真败局数']=sum(r['event']=='real_terminal_sibling_not_in_ordinary_totals' and r['phase']=='defeat' for _,r in mixed)
                row['C混合包补记已真实重试败局数']=sum(r['event']=='real_terminal_sibling_not_in_ordinary_totals' and r['phase']=='defeat' and bool((r.get('retry') or {}).get('applied')) for _,r in mixed)
                row['C备战等未确认终局数']=sum(r['event']=='not_a_confirmed_terminal_outcome' for _,r in mixed)
        spec=specialized_current(g)['challenge'] if g in s.get('specialist_separate',{}) else []
        if g in s.get('specialist_separate',{}):
            settle=s['specialist_separate'][g]['current']
            assert sorted((x['proof'],x['strategy'],x['outcome']) for x in spec if not x.get('gate_failures'))==sorted((x['proof'],x['strategy'],x['outcome']) for x in settle if not x.get('gate_failures')),g
        spec=[x for x in spec if not x.get('gate_failures')]
        for x in spec:
            if x['outcome']=='victory': proof.append(('独立正常粮专项',x['strategy'],x['proof']))
        SF=sum(x['outcome']=='defeat' for x in spec);SR=sum(x['outcome']=='defeat' and bool((x.get('retry') or {}).get('applied')) for x in spec)
        ss=[x['proof'] for x in spec]
        extra_fail=[]
        for op in s.get('objective_independent',{}).get(g,[]):
            ss.append(op['proof'])
            for x in op['records']:
                if x.get('deliver_orders') and x['resolved']=='victory' and not any(x['missing'].values()):proof.append(('独立正常粮订单',x['style'],op['proof']))
                elif x.get('deliver_orders') and x['resolved']=='defeat': SF+=1;SR+=bool(x.get('retry'))
                elif not x.get('deliver_orders') and x['resolved']=='defeat' and x.get('retry'):
                    extra_fail.append('订单故意漏交：真实败，已重试第'+str(x.get('restored_wave'))+'波')
        it=pro['C'].get('intentional',[]);ir=[]
        for p,x in it:
            ir.append(END.get(x['outcome'],x['outcome'])+('，原波重试'+str(x['retry']['wave']) if x.get('retry',{}).get('restored') else '，未触发重试'));ss.append(p)
        row['C专项主动真败局数']=SF;row['C专项主动败局已记录重试数']=SR;row['定向与故意失守原件']=uniq(ss);row['故意失败与重试（不计策略败局）']=' | '.join(ir+extra_fail)
        assert proof,(g,'no signed victory');vs+=1;src,st,pr=proof[0];row.update(dict(zip(winner_cols,(src,st,pathof(pr)))));row['当前C合法胜局数（只计实际记录）']=len(proof)
        row['逐波原件与独立补证']=uniq(refs)
        row['备注']={'G035':'常规三套中2真败并重试、1套备战0粮不算败；专项正常粮通关。','G015':'通用撤防探针只到W2备战，真实目标失败/重试另由漏交专项证明。','G041':'正常粮守仓胜时前哨已倒，不等于1000保护奖。','G062':'保仓胜不等于前哨生存。','G088':'保仓与保前哨有实际取舍。','G143':'原生密集水闸压力仍超帧预算。','G260':'原候选、无删怪；右侧补医师后3种真实胜。'}.get(g,'')
        out.append(row)
    assert vs==len(out)==300 and len({r['关号'] for r in out})==300 and sum(r['波数'] for r in out)==1596 and sum(r['本关直接来敌合计'] for r in out)==30059
    assert sum(r['A常规完整包真败局数'] for r in out)==221 and sum(r['D常规完整包真败局数'] for r in out)==114 and sum(r['C常规完整包真败局数'] for r in out)==214
    with args.output.open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(out[0]));w.writeheader();w.writerows(out)
    with args.output.open(encoding='utf-8-sig',newline='') as f: assert len(list(csv.DictReader(f)))==300
    print(args.output, "300 rows,",len(out[0]),"columns")
if __name__=='__main__':main()
