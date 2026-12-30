"""Explicit first registration of actual reviewed M16R artwork and formal inputs. Refuses refreshing a pre-existing approval."""
import argparse,json,struct
from pathlib import Path
from m16r_player_delta import ROOT,ART,POLICY,IMAGES,PREV,PREV_SHA,SEAL_SHA,OLD_SEAL,sha,art_registration
import m16_player_delta as old
D=ROOT/'design/garden-guard/m16/combat-r2-art'; GAME=ROOT/'game'
def write_once(p,d):
    if p.exists():raise ValueError('Existing approval preserved; do not auto-refresh '+str(p))
    p.write_text(json.dumps(d,sort_keys=True,indent=2,ensure_ascii=False)+'\n','utf8')
def approve_art():
    proof=json.loads((D/'derivation-proof.json').read_bytes());receipt=json.loads((D/'ai-source-receipt.json').read_bytes())['generated']
    sources={}
    for name,info in receipt.items():
        p=D/name;b=p.read_bytes()
        if (len(b),sha(b))!=(info['bytes'],info['sha256']):raise ValueError('Drawn source mismatch '+name)
        sources[p.relative_to(ROOT).as_posix()]=sha(b)
    images=[]
    for rel in sorted(IMAGES):
        p=GAME/rel;b=p.read_bytes();entry=proof['strips'][p.name]
        origins=sorted({(D/k).relative_to(ROOT).as_posix() for k in entry['source_sheet']})
        if not set(origins)<=set(sources):raise ValueError('unknown master source')
        images.append(dict(path=rel,sha256=sha(b),canvas=list(struct.unpack('>II',b[16:24])),source=origins,method='ImageGen distinct approved-identity pose drawings; real alpha crop, one uniform per-form projection to anchored 128 cell; frame and anchor evidence in derivation-proof.json'))
    manifest=GAME/'tests/m16r_corgi/manifest.json'
    policy=dict(schema='gg.m16r-corgi-art/1',images=images,source_hashes=sources,manifest_sha256=sha(manifest.read_bytes()))
    write_once(ROOT/ART,policy)
    registered,errors=art_registration(ROOT)
    if errors or set(registered)!=IMAGES:raise ValueError(errors)
    print('exact eight source atlases and five masters signed')
def approve_inputs():
    assert sha((ROOT/PREV).read_bytes())==PREV_SHA and sha((ROOT/OLD_SEAL).read_bytes())==SEAL_SHA
    approved,errors=art_registration(ROOT)
    if errors or set(approved)!=IMAGES:raise ValueError(errors)
    resource_prefix='data/m14/runtime/'
    media=sorted(resource_prefix+n.removeprefix('tests/') for n in IMAGES)
    raw=[resource_prefix+'m16r_corgi/manifest.json']
    scripts=['scripts/garden_guard/m14/generated/core/m16r_corgi_strikes.gd','scripts/garden_guard/m16r_corgi_impact.gd']
    names=sorted(media+[n+'.import' for n in media]+raw+scripts+[s+'.uid' for s in scripts]);previous=set(old.current_names(ROOT))
    if any(n in previous for n in names):raise ValueError('new input overlaps old')
    rows=[]
    for n in names:
        if n in media: kind='new atlas';origin='M16R independently drawn source atlas'
        elif n in raw: kind='derived manifest';origin='M16R known four-form manifest with explicit namespace rewrite'
        elif n.endswith('.import'):kind='actual import settings';origin='actual approved source atlas import sidecar through deterministic namespace rewrite'
        else:kind='code or UID';origin='real M16R combat/presentation module or its actual Godot identity'
        rows.append(dict(path=n,sha256=sha((GAME/n).read_bytes()),kind=kind,origin=origin))
    write_once(ROOT/POLICY,dict(schema='gg.m16r-player-delta/1',m16_policy_sha=PREV_SHA,m16_media_sha=SEAL_SHA,art_policy_sha=sha((ROOT/ART).read_bytes()),additions=rows,new_logical_media=['res://'+n for n in media],new_raw_media=['res://'+n for n in raw]))
    print('exact revision player inputs signed',len(rows),len(old.current_names(ROOT)))
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('phase',choices=('art','inputs'));a=parser.parse_args();(approve_art if a.phase=='art' else approve_inputs)()
