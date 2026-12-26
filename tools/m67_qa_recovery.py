"""Submit a bounded independent legal-C tactical exploration only AFTER documented
routine and fallback losses on the same native map build. No tier/resource changes."""
import sys,json,re
from pathlib import Path
from run_m67_qa import BASE,read,model_build,load,stamp
from m67_sluice_qa import valid_projection
from m67_review_receipts import specialized_current
def from_batch(folder):
    meta=read(folder/"model-build.json"); now=model_build()
    if meta.get("start")!=now or meta.get("finish")!=now:return
    data=read(folder/"m67_qa_runner.json")
    if not data.get("complete") or data.get("failures"):return
    for row in data["results"]:
        r=valid_projection(folder,row);g=r['level'];attempts=r.get('runs',[])
        if r['growth_profile']!="C" or not r.get('technical_pass') or len(attempts)<2 or any(x.get('gate_failures') or x.get('outcome')!='defeat' for x in attempts):continue
        if any(x.get('outcome')=='victory' and not x.get('gate_failures') for x in specialized_current(g)['challenge']):continue
        if g=="G015":
            from m67_review_receipts import order_current
            if any(z.get("resolved")=="victory" and not any(z["missing"].values()) for f in order_current(g)["current"] if f.get("technical_pass") for z in f["records"]):continue
        c,e=load(g,'C'); expected=stamp(g,'C',c,e)
        if any(r.get(k)!=v for k,v in expected.items() if k!='growth_hash'):continue
        safe=r['effective_id'][:12]
        p=BASE/f'request-tactical-{g}-generic-{safe}.json'
        if p.exists():continue
        p.write_text(json.dumps({'gid':g,'group':'generic','authorized':True,'source':folder.name,'candidate_id':r['candidate_id'],'effective_id':r['effective_id'],'rule':'2 or more routine or fallback real losses; distinct specialized is eligible, no extra resources or edits'},ensure_ascii=False),'utf8')
        print("Queued independent C supplement",g,folder.name,flush=True)