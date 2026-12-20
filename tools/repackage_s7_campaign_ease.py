"""Freeze a versioned single candidate catalog without ever mutating its earlier evidence."""
import argparse,json
from pathlib import Path
from copy import deepcopy
from audit_s7_campaign_ease import OUT,directory,HARNESS,WORLD,dig,dump
from calibrate_s7_campaign_ease import tag,read,canonical,exclusive
from catalog_s7_curve_legality import normalized,errors
def merge(label,sources):
    db=directory();base=tag(label);base.mkdir(exist_ok=True);all=[]
    for parent,ids in sources.items():
        pack=read(tag(parent)/'batch.json')
        assert pack['world']==dig(WORLD.read_bytes())
        for original in pack['stages']:
            k=original['id']
            if k not in ids:continue
            row=deepcopy(original);old=db[k][1];assert dig(db[k][2])==row['before_sha']
            obj=read(tag(parent)/'maps'/f'{k}.json');assert dig(canonical(obj))==row['after_sha']
            v,edits,d=normalized(old,obj,row['changes']);assert not errors(v)
            if not edits:continue
            # A preannounced ranged unit may have a stronger throw, already supported by the real catalog.
            # Only this designated 2-map pilot; no stat/HP change to all enemies, biomes or waves.
            if k in ('G254','G258')and any(c.get('wave')==1 for c in edits):
                for w in v['waves']:
                    if w['wave']not in (1,len(v['waves'])):continue
                    rs=[s for s in w['spawns']if s['enemy']=='shell_thrower'and 'throw_damage'in s]
                    if not rs:continue
                    unit=rs[0];old_unit=deepcopy(unit);unit['throw_damage']=min(17,unit['throw_damage']+2)
                    if unit==old_unit:continue
                    matched=[c for c in edits if c.get('wave')==w['wave'] and isinstance(c.get('new'),dict)and c['new'].get('lane')==unit['lane']and c['new'].get('at_tick')==unit['at_tick']]
                    if matched:
                        assert len(matched)==1;matched[0]['new']=deepcopy(unit)
                    else:edits.append(dict(wave=w['wave'],tick=old_unit['at_tick'],lane=old_unit['lane'],old=old_unit,new=deepcopy(unit)))
            data=canonical(v);exclusive(base/'maps'/f'{k}.json',data)
            row.update(changes=edits,after_sha=dig(data),threat_change=round(row['threat_change']+d,3),parent_experiment=parent,source_formal_rule_check='one ordinary eligible elite per wave, no debut or objective changes')
            all.append(row)
    assert len(all)==len({r['id']for r in all})
    dump(base/'batch.json',dict(scope='legalized candidate-only consolidation, not automatically applied',world=dig(WORLD.read_bytes()),harness=HARNESS,stages=all))
    print(len(all),','.join(r['id']for r in all))
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--output',required=True);p.add_argument('--sources',type=Path,required=True);a=p.parse_args();merge(a.output,json.loads(a.sources.read_bytes()))
