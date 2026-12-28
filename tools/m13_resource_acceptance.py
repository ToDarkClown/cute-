"""Concrete M13 package-candidate identity, geometry and resource audit. No renderer/export.
Proves active bytes/UID/source mapping, not gameplay or image appeal."""
from pathlib import Path
import argparse,base64,collections,hashlib,json,re,struct
from m13_maps import OUT,verify_or_write,build as maps
from m13_payloads import build as payloads
from m13_homes import build as homes
from m13_core_projection import build as business,BASE,G
from m45_contract import canonical
from m13_payload_v2_witness import audit as archive_audit
DOC=G.parent/'design/garden-guard/m13/evidence'
def h(b):return hashlib.sha256(b).hexdigest()
def raw(p):return json.loads(p.read_bytes())
def inspect():
    model=business();catalog=maps();payloads();homes()
    manifest={key:raw(G/'tests'/folder/'manifest.json')['forms'] for key,folder in [('v2','m12_forms_v2'),('v1','m12_forms'),('m8','m8_forms')]}
    selected={};groups=collections.Counter()
    if len(manifest['m8'])!=32:raise ValueError('unexpected original route count')
    for key,old in sorted(manifest['m8'].items()):
        actor=old['actor'];src='v2' if actor in ('bigmouth','mushroom','fog') else 'v1' if actor=='bell' else 'm8'
        entry=manifest[src][key];groups[src]+=1
        row={'actor':actor,'tier':entry['tier'],'source_generation':src,'clips':{},'provenance':{k:v for k,v in entry.items() if k.startswith('approved_')}}
        for state,clip in sorted(entry['clips'].items()):
            path=clip['path']
            if not path.startswith('res://tests/') or '..' in Path(path).parts:raise ValueError((key,state))
            b=(G/path[6:]).read_bytes();W,H=struct.unpack('>II',b[16:24]);w,hh=entry['cell']
            if h(b)!=clip['sha256'] or [W,H]!=[int(w)*clip['frames'],int(hh)]:raise ValueError((key,state,path,'changed bytes/atlas'))
            row['clips'][state]={'path':path,'sha256':h(b),'frames':clip['frames'],'atlas':[W,H],'fps':clip['fps']}
        path=entry.get('portrait_texture')
        if path:
            b=(G/path[6:]).read_bytes();row['portrait']={'path':path,'sha256':h(b)}
            expected=entry.get('portrait_texture_sha256')
            if expected and h(b)!=expected:raise ValueError((key,'wrong portrait'))
        if src=='v2' and not {'idle','attack','death','hurt'}<=row['clips'].keys():raise ValueError((key,'required poses'))
        selected[key]=row
    if groups!={'v2':12,'v1':4,'m8':16}:raise ValueError(groups)
    biz=raw(BASE/'index.json');uids={v['uid']:n for n,v in biz['modules'].items()}
    if len(uids)!=len(biz['modules']):raise ValueError('nonunique UID')
    for fp in G.rglob('*.gd.uid'):
        if ('.godot' in fp.parts):continue
        tag=fp.read_text('utf8').strip()
        if tag in uids:
            expected=G/(biz['modules'][uids[tag]]['candidate']+'.uid')
            if fp!=expected:raise ValueError('UID collision '+str(fp)+' and '+str(expected))
    # Every serialized Godot module reference under this owned payload is physically present.
    total=0
    for p in OUT.rglob('*.tres'):
        s=p.read_text('utf8');targets=re.findall(r'ext_resource[^\n]*path="res://([^"]+)"',s)
        if len(targets)!=1 or not (G/targets[0]).is_file():raise ValueError(('resource script',p))
        total+=1
    if total!=300+1+124:raise ValueError(('unexpected or missing resources',total))
    archive=archive_audit(True)
    return {'schema':'m13.active-package-qualification/2','payload_format':2,'archive_verified_source_count':len(archive['resources']),'archive_serialization_set_sha256':h(canonical(archive['resources'])),'model':model,'maps':catalog,'uid_uniqueness_checked_against_all_project_scripts':len(uids),'resource_references':total,'direct_sources':{'maps':300,'homes':124,'warehouse_styles':31,'active_form_sources':groups},'active_forms':selected,'not_engine_tested_here':True,'export_performed':False}
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--write',action='store_true');q=p.parse_args()
    result=inspect();b=canonical(result);verify_or_write(DOC/'candidate-resource-qualification.json',b,q.write)
    print(result['direct_sources'], 'active paths',sum(len(x['clips']) for x in result['active_forms'].values()),'uid count',result['uid_uniqueness_checked_against_all_project_scripts'],'sha',h(b))
