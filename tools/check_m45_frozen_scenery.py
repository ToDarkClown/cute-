"""Check Q09–Q30 real compiled scenery. No Godot, PNG generation, or old-file writes."""
import argparse
import collections
import hashlib
import json
from pathlib import Path
from m45_scene import catalog
from m45_scene_production import stamped_input
from m45_contract import verify

def audit(root, expected_all=True):
    sha,src=stamped_input()
    recipes={g['id']:g for g in src['clusters']}
    result=[]
    for n in range(9,31):
        group=f'Q{n:02}'
        for letter in 'ABC':
            name=group+'-'+letter+'.json'
            file=root/name
            if not file.exists():file=root/group/name
            if not file.exists():
                if expected_all:raise ValueError('missing frozen candidate '+name)
                continue
            cand=json.loads(file.read_text('utf-8-sig'));verify(cand)
            if cand['id']!=name[:-5] or cand['qid']!=group:raise ValueError('wrong file '+name)
            s=cand['scene']; t=s['production_clusters']; meta=t['placements']
            assert t['input_sha256']==sha, name
            assert meta and s['region']==cand['brief']['region'], name
            keys=set();ex=set(); clids=[];subs=0;ground=0
            real=catalog()['regions'][s['region']]['art'];placed=s['props']+s['low']
            for g in meta:
                rec=recipes[g['cluster_id']]
                assert g['cluster_id'] not in keys and rec['region']==s['region'] and g['scale']==1 and g['rotation']==0, name
                keys.add(g['cluster_id']);clids.append(g['cluster_id'])
                if g['exclusive_group']:
                    assert g['exclusive_group'] not in ex, name
                    ex.add(g['exclusive_group'])
                assert len(g['members'])==len(rec['members'])==g['whole_members'],name
                true=[p for p in placed if p[4]==g['group']]
                assert sorted((p[0],p[1]) for p in true)==sorted((m['asset_id'],m['origin_cell']) for m in g['members']),name
                assert set(g['solid_cells'])<=set(s['solid']) and set(g['ground_visual_cells']).isdisjoint(s['solid']),name
                assert set(g['clearance_cells']).isdisjoint(cand['route']['road_cells']),name
                subs+=len(g['substitutions']);ground+=len(g['ground_visual_cells'])
            for o in s['objects']:
                assert o['scale']==[1,1] and o['rotation']==0,name
                dims=real[o['asset_id']]['display_size']
                assert all(abs(a-b)<.0011 for a,b in zip(o['world_rect'][2:],dims)),name
                assert o['kind']!='ground' or not o['footprint_cells'], name
            for skin,v in s['home']['skin_fits'].items():
                assert not v['covered_legal_foot_cells'] and not v['other_road_footprints'] and not v['cap_uncovered_samples'],name
                assert v.get('exposed_south_spur_px') is None or v['exposed_south_spur_px']>=9,name
            assert set(s['free_cells']).isdisjoint(s['solid']),name
            star=sum(p[0] in ('star','littleStar') for p in s['props'])
            assert s['region']!='snow' or star>=2,name
            result.append({'id':cand['id'],'version':cand['candidate_id'],'sha256':hashlib.sha256(file.read_bytes()).hexdigest(),
                 'region':s['region'],'accepted_source_groups':clids,'all_groups':len(s['groups']),'solids':len(s['solid']),
                 'deployable_before_loot':len(s['free_cells']),'ground_visual_cells_in_recipes':ground,'substitutions':subs,
                 'home_fits':len(s['home']['skin_fits']),'winter_stars':star,'visible_winter_pines':sum(p[0] in ('spruce','littlePine') for p in s['props']),
                 'rendered_scenic_assets':len(s['props'])+len(s['low']),'source_foot_hotspots':s['click_audit']['covered_foot_cells']})
    return {'scope':'frozen JSON and audited real asset dimensions only; not Godot play or performance',
            'source_sha256':sha,'total':len(result),'source_groups_exhibited':sorted({x for r in result for x in r['accepted_source_groups']}),
            'rows':result}

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root',type=Path,default=Path('game/tests/m45_frozen'))
    p.add_argument('--partial',action='store_true',help='audit existing staged subset, never label partial as all 66')
    p.add_argument('--out',type=Path)
    opt=p.parse_args();report=audit(opt.root,not opt.partial)
    if opt.out:
        for_root=(Path(__file__).resolve().parents[1]/'tmp/checks').resolve()
        if not opt.out.resolve().is_relative_to(for_root):raise ValueError('evidence belongs under tmp/checks')
        opt.out.parent.mkdir(parents=True,exist_ok=True)
        opt.out.write_text(json.dumps(report,ensure_ascii=False,indent=1),'utf-8')
    print('JUDGED FROZEN FILES',report['total'],'OF 66; actual source recipe IDs',len(report['source_groups_exhibited']))

