"""Link every historical path and dynamic site to its current *production decision*.
This is static engineering evidence, not runtime hit counts or permission to distribute.
"""
from m14_resources import *
def classify():
    audit=read(DOC/'M14-resource-provenance.json')
    formal=GAME/'scripts/garden_guard/m14';targets={}
    def res(p):return 'res://'+p.relative_to(GAME).as_posix()
    for p in (formal/'generated/core').rglob('*.gd'):
        targets.setdefault(p.name,[]).append(p)
    policy={'tests/m67_session.gd':('business projection',res(formal/'generated/session.gd')),'tests/m67_play.gd':('isolated scenario host replaced',res(formal/'player.gd')),'tests/m67_input.gd':('QA driver excluded; production controls use host',res(formal/'player.gd')),'tests/s5_map_editor.gd':('authoring editor excluded',''),'tests/m45_reference/Q07.json':('historical Q reference, real G escort bound to final release map','res://data/m14/index.json'),'tests/m45_batch3_briefs.json':('historical Q briefs not production 300 G maps',''),'tests/m11_waves/index.json':('offline source witness, effective wave table is precompiled','res://data/m14/index.json'),'tests/m12_corgi/source_0.png':('F1 creator intermediate; shipped approved action atlases instead',''),'tests/m12_corgi/source_1.png':('F1 creator intermediate; shipped approved action atlases instead',''),'tests/campaign_codex/preview.tscn':('authoring preview, excluded','')}
    rows=[]
    for row in audit['rows']:
        n=row['original'];klass=row['classification'];dst=row['emitted_resource']
        if n in policy:klass,dst=policy[n]
        elif n.endswith('.gd'):
            hits=targets.get(Path(n).name,[])
            if len(hits)==1:klass,dst='single production script projection',res(hits[0])
            elif len(hits)>1:raise ValueError(('ambiguous script disposition',n))
            else:klass,dst='controlled test, instrumentation, scripted player or authoring preview excluded',''
        rows.append({**row,'classification':klass,'emitted_resource':dst})
    dyn=[]
    for row in audit['historical_dynamic_sites']:
        k=row['category'];f=row['file'];op=row['operation'];name=Path(f).name
        if k.startswith('open '):action,proof='method not file IO','no resource path'
        elif '存档' in k:action,proof='persistent state IO outside resource registry','M14 save store and journal person responsible'
        elif '美术音频' in k:action,proof='registered business assets; no images from source originals','M14-resource-allowlist + active-poses manifest'
        elif '隔离启动输入' in k:action,proof='legacy launch/checkpoint IO removed','M14 player, signed built-in map and packet, M14 save store'
        elif '哈希见证' in k:action,proof='offline source witnessing or image/store payload identity','M14-resource-provenance + signed in-PCK data, never historical script hashes at launch'
        elif '开发工具' in k:action,proof='development operation excluded from shipping or reverse injected','formal player is not the development probe host'
        elif '候选装载' in k:action,proof='resolve active candidate or static rules inside package','M14-resource-allowlist and per-map packet records'
        elif '共享代码' in k:action,proof='shared mode dynamic loading; reconcile with owning scene and manifest in stage','shared stage/pck audit; do not approve a directory wildcard'
        else:action,proof='not reachable from prior literal player graph; check corresponding projection','source retained offline; no implicit signoff'
        mapped=targets.get(name,[]);match=(res(mapped[0]) if len(mapped)==1 else 'res://'+f if (GAME/f).is_file() and 'm13/' not in f and not f.startswith('tests/') else '')
        dyn.append({**row,'production_disposition':action,'how_verified':proof,'owner_path':match})
    return {'schema':'m14.source-disposition/1','counts':dict(collections.Counter(v['classification'] for v in rows)),'source_rows':rows,'dynamic_sites':dyn,'literal_total':sum(r['literal_player_edge'] for r in rows),'source_only_total':sum(not r['literal_player_edge'] for r in rows),'literal_and_witness':sum(bool(r['source_layers']) and r['literal_player_edge'] for r in rows),'dynamic_count':len(dyn),'limitation':'A static mapped row does not establish native coverage, stage completeness, or a license.'}
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--write',action='store_true');a=ap.parse_args()
    d=classify();b=canon(d);p=DOC/'M14-dependency-disposition.json'
    if a.write:p.write_bytes(b)
    elif not p.exists() or p.read_bytes()!=b:raise ValueError('classification drift')
    print(d['counts'],d['dynamic_count'],d['literal_total'],d['source_only_total'],d['literal_and_witness'])
