"""Compile or verify the M14 player resource library, its release input list and offline receipts.
Verified name-specific input lists, never a wholesale copy of tests or a release licence override.
python -B -X utf8 tools/m14_resource_registry.py --write ; repeat without --write to verify.
"""
from m14_resources import *
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--write',action='store_true');ap.add_argument('--formal',action='store_true',help='M15: store offline evidence separately from historic C');ap.add_argument('--m16',action='store_true',help='M16: new independent verification receipts');ap.add_argument('--m16r',action='store_true',help='M16 AAA revision receipts');a=ap.parse_args()
    if sum((a.m16,a.formal,a.m16r))>1:ap.error('Choose one receipt revision')
    if a.write and not (a.m16 or a.m16r):ap.error('M16 producer must not overwrite historical M14/M15 evidence')
    dest=ROOT/'design/garden-guard/m16/revision/evidence/resources' if a.m16r else ROOT/'design/garden-guard/m16/evidence/resources' if a.m16 else ROOT/'design/garden-guard/m15/evidence/resources' if a.formal else DOC
    rev='M16R' if a.m16r else 'M16' if a.m16 else 'M15' if a.formal else 'M14'
    reg=Builder(a.write,m16=a.m16,m16r=a.m16r);reg.make_runtime();reg.make_homes();reg.make_maps()
    index={'schema':'garden-guard.player-resources/1','maps':reg.maps,'homes':reg.homes,'runtime':reg.runtime,'world_assets':sorted(reg.world_edges)}
    b=canon(index);meta=reg.emit(OUT/'index.json',b,'release-index')
    stamp=GAME/'scripts/garden_guard/m14/resource_stamp.gd'
    reg.emit(stamp,('extends RefCounted\n## Generated production identity, not a file system or old dev-tree signature.\nconst SIZE := %d\nconst SHA := "%s"\n'%(len(b),h(b))).encode(),'register-script')
    loader=stamp.with_name('resource_catalog.gd');reg.emit(loader,loader.read_bytes(),'register-script')
    deployment=stamp.with_name('deployment_stamp.gd');reg.emit(deployment,deployment.read_bytes(),'stage-template-script')
    for path in sorted(reg.world_edges):
        p=GAME/path[6:];b=p.read_bytes();reg.whitelist[path]={'path':path,'bytes':len(b),'sha256':h(b),'kind':'current-map-world-asset'}
    if len({x['uid'] for x in reg.options.values()})!=len(reg.options):raise ValueError('colliding import UIDs')
    # Explicit per-path accounting for the old audit, preserving witness-only vs player edges.
    inv=[]
    for row in list(csv.reader((REVIEW/'M13-runtime.csv').open(encoding='utf-8-sig')))[1:]:
        name,lit,layers=row; short=name.removeprefix('tests/')
        if short in reg.runtime:out='player-resource';target=reg.runtime[short]['path']
        elif name.endswith('.gd'):out='player-or-diagnostic-script: see runtime-code disposition';target=''
        elif short.startswith(('m8_forms/','m12_forms/','m12_forms_v2/')):out='inactive historic form or source witness';target=''
        else:out='offline source witness or separately derived resource';target=''
        inv.append({'original':name,'literal_player_edge':lit=='是','source_layers':layers.split(',') if layers else [],'classification':out,'emitted_resource':target})
    dyn=list(csv.reader((REVIEW/'M13-dynamic.csv').open(encoding='utf-8-sig')))[1:]
    counts=dict(collections.Counter(x[0] for x in dyn))
    if len(inv)!=393 or len(dyn)!=250:raise ValueError('Historical baseline moved; inspect changed audit input')
    details={'schema':'m14.development-resource-disposition/1','historical_runtime_rows':len(inv),'literal':sum(x['literal_player_edge'] for x in inv),'witness_only':sum(not x['literal_player_edge'] for x in inv),'rows':inv,'historical_dynamic_sites':[{'category':x[0],'file':x[1],'line':x[2],'operation':x[3]} for x in dyn],'dynamic_groups':counts,'sources':reg.witness,'active_poses':reg.formlog,'scope':'Resource inventory; runtime script and IO decisions are independently verified by the code audit.'}
    if a.m16r:details['revision_battle_poses']=reg.revision_formlog
    reg.sync(dest/(rev+'-resource-provenance.json'),canon(details))
    reg.sync(dest/(rev+'-resource-allowlist.json'),canon({'schema':'m14.release-resource-inputs/1','coverage':'M14 player data + resource catalog only; union with host dependency closure, engine imports, legally cleared existing assets and required license files','files':[reg.whitelist[n] for n in sorted(reg.whitelist)],'import_inputs':list(reg.options.values())}))
    stats={'schema':'m14.resource-production/1','maps':len(reg.maps),'warehouses':len(reg.homes),'faces':sum(map(len,reg.homes.values())),'unique_runtime_resources':len(reg.runtime),'resource_sha256':meta['sha256'],'waves':sum(x['waves'] for x in reg.maps.values()),'direct_before_player_choices':sum(x['direct_before_choices'] for x in reg.maps.values()),'active_forms':len(reg.formlog),'active_pose_sheets':sum(len(x['clips']) for x in reg.formlog.values()),'categories':dict(collections.Counter(x['kind'] for x in reg.whitelist.values())),'offline_only':True}
    if a.m16r:stats.update(revised_corgi_forms=len(reg.revision_formlog),revised_corgi_battle_atlases=sum(len(v['clips']) for v in reg.revision_formlog.values()))
    reg.sync(dest/(rev+'-resource-summary.json'),canon(stats));print(json.dumps(stats,ensure_ascii=True))
if __name__=='__main__':main()
