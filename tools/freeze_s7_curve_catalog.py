"""Freeze every *production* stage byte before a balancing rollout. Never overwrites an earlier snapshot."""
from pathlib import Path
import json,shutil
from run_s7_campaign_curve_audit import PROJECT,ROOT,sha,bundle
OUT=ROOT/'tmp/checks/campaign-curve-20261220/catalog-before-balancing'
def freeze():
    from datetime import datetime,timezone
    W=PROJECT/'data/campaign_s7/world.json'
    w=json.loads(W.read_text('utf-8-sig'))
    entries={e['id']:e for region in w['regions'] for ch in region['chapters'] for e in ch['levels']}
    expected={f'G{i:03}' for i in range(1,301)}
    assert set(entries)==expected and sha(W)=='0ad0e3c01338593b461bed0ddda9f09f5146be05cba937a58daff26e799d1433'
    dest=OUT/'levels';dest.mkdir(parents=True,exist_ok=True)
    manifest=[]
    for k,entry in sorted(entries.items()):
        q=PROJECT/entry['path'][6:];t=dest/(k+'.json')
        if not t.exists():shutil.copyfile(q,t)
        assert sha(q)==sha(t);manifest.append({'id':k,'formal_path':entry['path'],'revision':entry['revision'],'sha':sha(t)})
    if not (OUT/'world.json').exists():shutil.copyfile(W,OUT/'world.json')
    assert sha(W)==sha(OUT/'world.json')
    extra={}
    for n in ['content.json','economy_v3.json','s4_rules.json','s5_balance_v2.json','s5_battle_support.json','s5_battle_tuning.json','s5_rules.json','s5_shell_thrower.json','s7_1c_growth.json','s7_chestnut_slinger.json','campaign_s7/progression.json','campaign_s7/auto_sluice_rollout.json']:
        extra[n]=sha(PROJECT/'data'/n)
    contents={'world_sha':sha(W),'formal_guard_code':bundle((PROJECT/'scripts/garden_guard').glob('*.gd')),'config_files':extra,'levels':manifest}
    receipt=OUT/'manifest.json'
    if receipt.exists():assert json.loads(receipt.read_text('utf-8-sig'))==contents
    else:receipt.write_text(json.dumps(contents,ensure_ascii=False,indent=2),encoding='utf8')
    print('300 production map bytes preserved; manifest',sha(receipt))
if __name__=='__main__':freeze()
