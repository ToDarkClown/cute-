"""Manual final-registry HTTP smoke: launches only the local review service, never Godot.
Use after registration; keep immutable candidates, write receipts/sidecar witnesses in a new tmp run."""
from __future__ import annotations
import gzip
import hashlib
import json
import os
import sys
import subprocess
import time
import urllib.error
import urllib.request
from collections import Counter
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from m45_contract import canonical,digest,frozen_index,verify,box_cells
from m45_effective import ACTORS,POLICY,read_reference
from m45_live_v5 import write_play_packet
from m45_target_words import write_snapshot  # Same signed presentation-aware source as the legacy launcher/API.
FROZEN=ROOT/'game/tests/m45_frozen'
OLD=ROOT/'tmp/checks/m45-effective-1798125104458113800/old24-audit.json'

def sha(data):return hashlib.sha256(data).hexdigest()
def read(path):return json.loads(path.read_bytes())
def write(path,data):path.write_text(json.dumps(data,ensure_ascii=False,indent=2),'utf8')

def main():
    stamp=str(time.time_ns());e=ROOT/'tmp/checks'/('m45-effective-final-'+stamp);e.mkdir()
    print('evidence',e,flush=True)
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        d=ROOT/'tmp'/('s5_m45_effective_final_'+stamp)/key;d.mkdir(parents=True);os.environ[key]=str(d)
    os.environ['PYTHONDONTWRITEBYTECODE']='1'
    expected={f'Q{i:02d}' for i in range(1,31)}
    idx=frozen_index(FROZEN);assert set(idx['briefs'])==expected and len(idx['files'])==90
    assert len(read(FROZEN/'index.json')['files'])==24 and len(read(FROZEN/'index-v3.json')['files'])==66
    files={cid:FROZEN/name for cid,name in idx['files'].items()}
    pre={cid:sha(f.read_bytes()) for cid,f in files.items()}
    old_history=read(OLD)['rows']
    assert all(pre[cid]==old_history[cid]['signed_file_sha256_before_after'] for cid in old_history)
    p=subprocess.Popen([sys.executable,'-B','-X','utf8','tools/m45_review.py','--no-browser','--qa-root','m45-review-qa-'+stamp],
                       cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    rows={};status_list=[];failures=[];regions=Counter();goals=Counter();scans=Counter()
    try:
        line=p.stdout.readline().decode('utf8');port=line.partition('http://127.0.0.1:')[2].strip().strip('/')
        assert port.isdigit(),line
        base='http://127.0.0.1:'+port;s=json.load(urllib.request.urlopen(base+'/api/session',timeout=10))
        assert s['frozen']==idx['briefs'] and 'Q31' not in s['frozen']
        def request(path,payload=None,status=200):
            rq=urllib.request.Request(base+path,headers={'X-Review-Token':s['token'],'Origin':base,
                'Content-Type':'application/json','Accept-Encoding':'gzip'},data=json.dumps(payload).encode() if payload is not None else None)
            try:f=urllib.request.urlopen(rq,timeout=30)
            except urllib.error.HTTPError as ex:f=ex
            with f:
                b=f.read();raw=gzip.decompress(b) if f.headers.get('Content-Encoding')=='gzip' else b
                status_list.append({'path':path,'expected_status':status,'status':f.code})
                assert f.code==status,(path,f.code,status,raw[:240])
                return json.loads(raw)
        reject=request('/api/frozen',{'qid':'Q31'},400);assert reject.get('message')
        for q in sorted(expected):
            cards=request('/api/frozen',{'qid':q})['top']
            v5cards=request('/api/frozen',{'qid':q,'view':'trial_v5'})['top']
            assert len(cards)==len(v5cards)==3
            for card in cards:
                cid=card['raw']['id'];scans['candidate_attempts']+=1
                assert cid in files and cid.startswith(q+'-') and cid not in rows
                try:
                    raw=read(files[cid]);verify(raw);key=card['key'];cur=card['effective'];data=card['data'];n=cur['native']
                    assert raw==card['raw'] and key==digest(raw)[:32] and card['view']=='effective'
                    assert data['view_only'] and data['effective_id']==cur['effective_id'] and data['source_candidate_id']==raw['candidate_id']
                    assert 'hashes' in raw and 'hashes' not in data
                    h=request('/api/item/'+key+'?view=raw')
                    assert h['data']==h['raw']==raw and h['view']=='raw' and h['effective']==cur
                    original=request('/api/effective',{'key':key,'original_range':True});assert original['original_range']
                    assert not cur['original_range'] and original['effective_id']!=cur['effective_id']
                    assert original['native']['free_cells']==n['free_cells'] and original['native']['wave_spawns']==n['wave_spawns']
                    ref=read_reference(raw)
                    for actor in ACTORS:
                        o=ref['actors'][actor];v=n['actors'][actor];r=original['native']['actors'][actor]
                        assert v['original_radius']==r['radius']==o['radius'] and v['radius']==(o['radius']*9+5)//10
                        assert v['high_radius']-v['radius']==r['high_radius']-r['radius']==o['high_radius']-o['radius']
                        assert (v['unlocked'],v['cost'])==(o['unlocked'],o['cost'])
                    pads=set(n['pad_cells']);free=set(n['free_cells']);loot=set(box_cells(raw['goal']))
                    assert free==pads-set(raw['goal']['seals'])-loot and set(n['treasure_cells'])==loot
                    assert not (pads & set(raw['route']['road_cells'])) and not (pads & set(raw['scene']['solid']))
                    assert data['scene']['free_cells']==n['pad_cells'] and data['wave']['waves']==cur['wave']['waves']
                    assert all(len(w)>=15 for w in n['wave_spawns'])
                    assert len({i for m in n['entrances'] for i in m['lanes']})==len(raw['route']['expanded'])
                    for m in n['entrances']:
                        for k in m['lanes']:
                            x,y=raw['route']['expanded'][k][0];assert x+15*y==m['cell']
                    kind=raw['goal']['kind'];s0=cur['goal']['special'];assert s0['kind']==kind
                    observations={}
                    if kind=='outpost':
                        post=data['goal']['outpost'];assert post==data['route']['outpost']
                        assert 0<post['progress']<1 and post['face'] in [-1,1]
                        assert post['facing'] in ['west','east']
                        guard=sorted(set(post['guard_feet'])&free);assert guard
                        if q=='Q25':assert {i//15-post['cell']//15 for i in guard}=={-1,1}
                        observations={'outpost':{**post,'initial_free_guard_feet':guard}}
                    elif kind=='counterraid':
                        targets=n['counterraid']
                        assert len(targets)==2 and len({x['cell'] for x in targets})==2 and {t['enemy'] for t in targets}=={'shell_thrower','burrow_mole'}
                        for t in targets:
                            w=cur['wave']['waves'][t['wave']-1];branch=w['branches'][t['id']]
                            assert len(branch)>=15 and branch==[r for r in w['spawns'] if r.get('counterraid_group')!=t['id']]
                            assert all(r['enemy']==t['enemy'] for r in w['spawns'] if r.get('counterraid_group')==t['id'])
                        assert len(cur['scene']['released_legacy_footprints'])==(8 if q=='Q04' else 0)
                        observations={'counterraid_targets':targets}
                    elif kind=='escort':
                        assert len(s0['stations'])==7 and len(n['ambushes'])==8
                        assert all(a['at_tick']-a['warning_tick']==60 and a['world_clearance_px']>=78 for a in n['ambushes'])
                        observations={'ambush_warnings':len(n['ambushes']),'min_world_clearance_px':min(a['world_clearance_px'] for a in n['ambushes'])}
                    elif kind=='sluice':
                        assert len(n['entrances'])==2 and len(raw['route']['expanded'])==4
                        assert s0['wetland_cells'];observations={'physical_mouths':2,'logic_lanes':4}
                    elif kind=='dual':
                        assert len(s0['home_cells'])==len(set(s0['home_cells']))==2
                        observations={'homes':s0['home_cells']}
                    elif kind=='boss':
                        observations={'markers':s0['markers'],'events':s0['events']}
                        assert observations['markers'] and observations['events']
                    for profile,ef in (('effective',cur),('original-range',original)):
                        assert digest({k:v for k,v in ef.items() if k!='effective_id'})==ef['effective_id']
                        assert digest(raw)==ef['source_candidate_digest'] and digest(ref)==ef['reference_digest']
                        dir=e/'sidecars'/cid/profile;dir.mkdir(parents=True)
                        side_sha=write_snapshot(raw,dir,profile=='original-range')
                        sb=(dir/'effective.json').read_bytes();assert sha(sb)==side_sha and sb==canonical(ef)
                        observations[profile+'_sidecar_sha256']=side_sha
                    v5card=next(v for v in v5cards if v['raw']['id']==cid)
                    ep=v5card['trial_v5']; out=e/'sidecars'/cid/'trial_v5';out.mkdir(parents=True)
                    playable,p5,ch,eh=write_play_packet(raw,out)
                    assert v5card['raw']==raw and v5card['data']['effective_id']==ep['effective_id']
                    assert (out/'effective.json').read_bytes()==canonical(ep) and p5==ep and eh==sha(canonical(ep))
                    assert ch==sha(canonical(playable)) and ep['trial_v5']['source_digest']==digest(raw)
                    assert ep['native']['seals']==sorted(ep['trial_v5']['map']['seals']) and min(ep['trial_v5']['wave_counts'])>=15
                    if cur['goal']['special']['kind'] in ('dual','counterraid'):
                        assert ep['presentation']['schema']=='q-target-words/1' and ep['presentation']['targets']
                    if '--final-qa' in sys.argv:
                        qr=v5card['receipts_v5'];assert qr['status']=='matched' and qr['candidate_id']==ep['candidate_id'] and qr['effective_id']==ep['effective_id'],(cid,qr.get('status'))
                        active=[r for r in qr['model'] if r['suite']=='normal'];assert active and all(r['waves'] and all('ledger' in w for w in r['waves']) for r in active),cid
                        nw=qr['normal_grain'];assert nw['active_wins']==sum(r['outcome']=='victory' for r in active) and nw['active_losses']==sum(r['outcome']=='defeat' for r in active)
                        counts={'wins':nw['active_wins'],'losses':nw['active_losses'],'deliberate':nw['intentional_losses'],'native':len(qr['native']),'pressure':len(qr['pressure']),'exp':len([k for k,v in qr['comparisons'].items() if v['variant']=='exp'])}
                        observations['current_qa_receipts']=counts
                    observations['v5_snapshot_sha256']=eh
                    screen=cur.get('report',{}).get('special',{}).get('current_screen_rejection')
                    if screen:scans['current_screen_rejection']+=1
                    region=raw['brief']['region'];regions[region]+=1;goals[kind]+=1
                    rows[cid]={'region':region,'kind':kind,'source_sha256':pre[cid],'source_candidate_id':raw['candidate_id'],
                        'effective_id':cur['effective_id'],'original_range_id':original['effective_id'],
                        'current_radius':{a:n['actors'][a]['radius'] for a in ACTORS},'native_sha256':digest(n),
                        'profile_native_sha256':digest(original['native']),'wave_counts':[len(x) for x in n['wave_spawns']],
                        'free_count':len(free),'scope':'actual HTTP + local launcher sidecar, no Godot',
                        'current_screen_rejection':screen,**observations}
                except Exception as ex:
                    failures.append({'cid':cid,'error':repr(ex)})
            write(e/'rows.json',rows)
            print(q, len(rows),'pass,',len(failures),'fail',flush=True)
        assert {cid:sha(f.read_bytes()) for cid,f in files.items()}==pre
        assert set(rows)==set(files) and len(rows)==90,failures
        assert regions==Counter({z:15 for z in ['spring','summer','autumn','forest','snow','ancient']})
        assert all(goals[g]>=6 for g in ('outpost','counterraid','sluice','dual','escort','boss'))
    finally:
        p.terminate();p.wait(timeout=10)
        (e/'server.stderr.log').write_bytes(p.stderr.read());p.stdout.close();p.stderr.close()
        write(e/'http.json',status_list);write(e/'rows.json',rows)
        write(e/'summary.json',{'complete':len(rows)==90 and not failures,'registered':len(files),'processed':len(rows),
            'required_qa_signatures':'--final-qa' in sys.argv,'unchanged_old_archives':len(old_history),'unchanged_all_files':sum(sha(files[k].read_bytes())==d for k,d in pre.items()),
            'regions':regions,'goal_kinds':goals,'scans':scans,'http_requests':len(status_list)+1,'rejected_q31':bool(status_list and status_list[0]['status']==400),
            'failures':failures,'server_stopped':p.poll() is not None,'scope':'HTTP API, raw identity, launcher-projection bytes only; no native battle/visual assertions'})
        print('complete',len(rows),len(failures),flush=True)

if __name__=='__main__':main()
