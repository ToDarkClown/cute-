"""Build S3 runtime configuration from the approved scope; never rewrite S2 audits."""
import copy
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def dump(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2)+'\n', encoding='utf8')

def main():
    plan = json.loads((ROOT/'design/garden-guard/s3_plan.json').read_text('utf8'))
    base = json.loads((ROOT/'game/data/s2_frozen/content.json').read_text('utf8'))
    content = copy.deepcopy(base)
    content.update(status='implemented_s3', balance_revision='S3-1', content_version='GG1.1.0-s3')
    for m in content['maps']:
        p = next(p for p in plan['maps'] if p['id']==m['id'])
        m.update(pads=p['pads'], team_cap=p['team_cap'], facility_path_fraction=p['facility_path_fraction'])
    for g in plan['guardians_added']:
        g=copy.deepcopy(g)
        g['interval_ticks']=g.get('interval_ticks',g.get('pulse_ticks',60))
        g['role']='范围 · 爆散' if g['id']=='mushroom' else '辅助 · 节拍'
        content['guardians'].append(g)
    names=['孢子更饱满','小小爆散圈','铃声传远','多一位合拍']
    for u,name in zip(plan['upgrades_added'],names):
        content['upgrades'].append(dict(u,name=name))
    for l in content['levels']:
        l['hp_multiplier']=plan['main_hp_multipliers'][l['map']]
        l['team_cap']=next(m['team_cap'] for m in content['maps'] if m['id']==l['map'])
    for l in plan['challenges']:
        l=copy.deepcopy(l); l['first_clear_unlocks']=[]
        content['levels'].append(l)
    content['facilities']=plan['facilities']; content['desktop_s3']=plan['desktop']
    dump(ROOT/'game/data/content.json',content)

if __name__=='__main__': main()
