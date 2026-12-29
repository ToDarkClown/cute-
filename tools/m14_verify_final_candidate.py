"""Independently recheck a previously built local M14 candidate's exact working-tree positives,
revised yard art, actual PCK payloads and installed rights. Read-only unless --record is given."""
import argparse,json,re
from pathlib import Path
import m14_candidate_build as c
from m14_pck_inventory import directory,extract
import opentracks_release as music
from m14_deployment_stamp import stage_stamp
from m14_asset_registration import DEPLOYED
from hashlib import sha256

def verify_deployed_media(stage, pack, rows):
    # Independently regenerate the real stage identity without any writes,
    # then match every claimed imported payload against the actual PCK.
    proof=stage_stamp(stage,write=False)
    manifest=extract(pack,rows,DEPLOYED[6:])
    source=(stage/DEPLOYED[6:]).read_bytes()
    if source!=manifest or sha256(manifest).hexdigest()!=proof['sha256']:
        raise ValueError('actual packed deployment manifest differs from real imported stage')
    sealed=json.loads(manifest)
    for resource,(length,digest) in sealed['bytes'].items():
        actual=rows.get(resource[6:],{})
        if not resource.startswith('res://') or actual.get('bytes')!=length or actual.get('sha256')!=digest:
            raise ValueError('packed deployment manifest payload differs: '+resource)
    if len(sealed['bytes'])!=proof['actual_packed_items'] or len(sealed['media'])!=proof['imported_logical_resources']:
        raise ValueError('packed deployment coverage differs')
    return proof

def verify(root):
    root=c.play.clean(root)
    if root.is_relative_to(c.R):raise ValueError('only an external candidate')
    builds=list(root.glob('*/GardenGuardCandidateM14.exe'))
    if len(builds)!=1:raise ValueError('expected one candidate EXE')
    exe=builds[0];pack=exe.with_suffix('.pck');stage=root/'cold project'
    src={r['path']:r['sha256'] for r in c.select()}
    staged={r['path']:r['sha256'] for r in c.rj(root/'evidence/selected-inputs.json')}
    diff=dict(added=sorted(src.keys()-staged.keys()),removed=sorted(staged.keys()-src.keys()),changed=sorted(k for k in src.keys()&staged.keys() if src[k]!=staged[k]))
    receipt=c.rj(root/'evidence/actual-packed-files.json')
    rows=directory(pack,True);music.check_pack(pack,rows)
    deployment=verify_deployed_media(stage,pack,rows)
    actual=c.sh(pack),c.sh(exe)
    if not receipt['ok'] or actual!=(receipt['pck_sha256'],receipt['exe_sha256']) or len(rows)!=receipt['member_count']:raise ValueError('candidate pair or table differs')
    license_result=c.licenses.check_staged(exe.parent)
    if not license_result['ok'] or (exe.parent/'AUDIO-TERMS.txt').read_bytes()!=(c.GAME/music.TERMS).read_bytes():raise ValueError('installed rights mismatch')
    yard=c.rj(c.R/'tools/policy_garden_guard_yard_v3.json')['assets']
    images={}
    for symbol,r in yard.items():
        k=r['target'][6:]
        if src.get(k)!=r['sha256']:raise ValueError('current approved yard source missing '+k)
        remap=k+'.import'
        if remap not in rows:raise ValueError('missing packaged yard '+k)
        targets=re.findall(r'(?m)^path(?:\.[\w.-]+)?\s*=\s*"res://([^"]+)"',extract(pack,rows,remap).decode('utf8'))
        if not targets or any(t not in rows or not (stage/t).is_file() or c.sh(stage/t)!=rows[t]['sha256'] for t in targets):raise ValueError('wrong actual imported yard texture '+k)
        images[symbol]={'registered':k,'source_sha256':r['sha256'],'packed':{t:rows[t]['sha256'] for t in targets}}
    product=c.rj(stage/'data/m14/index.json')
    p=(stage/'project.godot').read_text('utf8')
    if not ('run/main_scene="'+c.play.SCENE+'"' in p and 'config/custom_user_dir_name="'+c.play.NAMESPACE+'"' in p):raise ValueError('wrong staged entry')
    ret=dict(schema='m14.final-package/1',matches_current=not any(diff.values()),location=str(exe),pck_sha256=actual[0],exe_sha256=actual[1],entries=len(rows),source_inputs=len(src),stage_input_diff=diff,actual_yard_assets=images,staged_license=license_result,actual_streams=len(music.tracks()),candidate_maps=len(product['maps']),deployment=deployment,staged_entry=c.play.SCENE,namespace=c.play.NAMESPACE,scope='local packaged assets and current-source identity, not proof of scene playback, human acceptance or public release')
    if not ret['matches_current']:raise ValueError('local candidate stale: '+str(diff))
    return ret
if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('stage',type=Path);a.add_argument('--record',type=Path);q=a.parse_args();result=verify(q.stage)
    if q.record:
        if q.record.exists():raise FileExistsError(q.record)
        c.play.write_json(q.record,result)
    print({k:v for k,v in result.items() if k not in ('actual_yard_assets','staged_license')},'yard',len(result['actual_yard_assets']))

