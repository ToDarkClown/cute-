"""Independent, read-only M15 source gate. Never creates a package or reads saves.
The earlier C package is NOT required: its positively validated member-name digest
and the four reviewed additions are explicit. This checks the *active* source preset,
not a generated preview and not an assertion that a new PCK was produced.
"""
import argparse
from collections import Counter
import fnmatch
import hashlib
import json
import re
from pathlib import Path
from m14_pck_inventory import forbidden
import m16_player_delta as m16
import m16r_player_delta as m16r
from opentracks_release import GATE, TERMS, main_preset, selected_paths

ROOT=Path(__file__).resolve().parents[1]
OFFICIAL='scenes/garden_guard/campaign.tscn'
HIST='scenes/garden_guard/m14_candidate.tscn'
OLD_POSITIVE_NAMES='ded3f4ee465d45296f015a58a9ccf41db4e43cc0a185036e3c7863022c45a4b1'
DELTA={'scripts/garden_guard/campaign_player_words.gd','scripts/garden_guard/m14/performance_geometry.gd',OFFICIAL, 'scripts/garden_guard/campaign.gd', 'scripts/garden_guard/player_media_stamp.gd', 'data/campaign/player_media.bin'}
STAMP,RAW='scripts/garden_guard/player_media_stamp.gd','data/campaign/player_media.bin'
AUX={'.import','.uid','.dll'}
def require(condition,message):
    if not condition:raise ValueError(message)
def sha(data):return hashlib.sha256(data).hexdigest()
def namesig(names):return sha(('\n'.join(sorted(names))+'\n').encode())
def positive_names(rows):
    names=set(rows)
    require(len(names)==len(rows)==len({p.casefold() for p in rows}),"duplicate/case-alias in source policy")
    require(DELTA<=names and HIST not in names and 'scenes/garden_guard/app.tscn' not in names,"formal topology does not supersede C")
    require(all(not forbidden(s) for s in names),"forbidden development member")
    reconstructed=(names-DELTA)|{HIST}
    require(len(reconstructed)==7715 and namesig(reconstructed)==OLD_POSITIVE_NAMES,
            "unapproved input added or approved input lost versus exact M14 C source members")
    return names
def field(text,name):
    [value]=re.findall('(?m)^'+re.escape(name)+r'="([^"]*)"\s*$',text)
    return value
def preset_matches(text,names):
    p=main_preset(text)
    require(field(p,'export_filter')=='resources',"formal export must use positive selected resources")
    require(field(p,'platform')=='Windows Desktop' and re.findall(r'(?m)^runnable=(true|false)$',p)==['true'],"wrong active Windows preset")
    selected=selected_paths(p)
    raw=field(p,'include_filter').split(',')
    require(len(raw)==len(set(raw)) and not any(any(c in s for c in '*?[]') for s in raw),"duplicate or wildcard raw include")
    expected_raw={s for s in names if Path(s).suffix in {'.json','.bin','.txt','.md'}}
    expected_resources={s for s in names if Path(s).suffix not in AUX}-expected_raw
    require(set(raw)==expected_raw and selected==expected_resources,"actual preset files differ from approved individual files")
    excluded={s.strip() for s in field(p,'exclude_filter').split(',')}
    require({'tests/*',HIST,'scenes/garden_guard/app.tscn','assets/garden_guard/s5_fruit_kit/result_blank.png'}<=excluded,"explicit historic/developer exclusions missing")
    require(not any(fnmatch.fnmatchcase(s,pattern) for pattern in excluded for s in names),"approved positive contradicts an active exclusion")
    require(re.findall(r'(?m)^custom_template/(?:debug|release)="(.*?)"$',text)==['',''],"machine-specific executable template path")
    return selected,raw
def active_loaders(text,entry):
    # Reviewed independently of the producer. Keep the historical C path intact.
    branch='if not (_verify_formal_package(v) if Engine.has_meta("garden_guard_player") and OS.has_feature("template") else _verify_runtime(v)):'
    body=text.split('static func verify_registry(',1)[1].split('\nstatic func ',1)[0]
    require(body.splitlines().count('\t'+branch)==1,'active registry does not gate template and source independently')
    for name,want in {'_verify_runtime':'d5c85ee25e6faad76d5b82af20384dbbabe9695334c08cfd9eff57eb54b62819','_verify_formal_package':'d70f7a9fb199724a04a125cc0e83975d2d3c51d70226f43b195c8e78d6bfb10e'}.items():
        key='static func '+name
        require(text.count(key)==1 and sha(text.split(key,1)[1].split('\nstatic func ',1)[0].encode())==want,'active verified media body changed: '+name)
    require('extends "res://scripts/garden_guard/m14/player.gd"' in entry.splitlines() and '\tEngine.set_meta("garden_guard_player",true)' in entry.splitlines(),'formal scene host no longer selects its own media gate')
def disk_digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def check(root=ROOT):
    game=root/'game'
    active_loaders((game/'scripts/garden_guard/m14/resource_catalog.gd').read_text('utf8'),(game/'scripts/garden_guard/campaign.gd').read_text('utf8'))
    rows=(root/'tools/policy_m15_player_inputs.txt').read_text('utf8').splitlines()
    positive_names(rows)
    names=set(m16.current_names(root))
    physical=(game/'project.godot').read_text('utf8')
    require(field(physical,'run/main_scene')=='res://'+OFFICIAL and field(physical,'config/custom_user_dir_name')=='GardenGuard' and 'config/use_custom_user_dir=true' in physical.splitlines(),"unapproved main scene, save namespace or historical fallback")
    cfg=(game/'export_presets.cfg').read_text('utf8')
    selected,raw=preset_matches(cfg,names)
    for s in names:
        require((game/s).is_file(),"missing exact source "+s)
    terms=game/TERMS
    require(GATE in selected and TERMS in raw and terms.stat().st_size>0,"agreement source chain")
    policy=json.loads((root/'tools/policy_garden_guard_opentracks.json').read_bytes())
    songs={t['file'][6:]:t['sha256'] for t in policy['tracks']}
    require(len(songs)==11 and set(songs)=={s for s in names if s.lower().endswith('.mp3')},"eleven original tracks")
    require(all(s in selected and disk_digest(game/s)==v for s,v in songs.items()),"real source track changed/missing")
    reg=game/'data/m14/index.json'
    idx=json.loads(reg.read_bytes()); data=(game/RAW).read_bytes()
    stamp=(game/STAMP).read_text('utf8')
    require(re.findall(r'(?m)^const SHA := "([0-9a-f]{64})"$',stamp)==[sha(data)] and re.findall(r'(?m)^const SIZE := (\d+)$',stamp)==[str(len(data))],"media stamp is not derived from actual bytes")
    seal=json.loads(data); im=seal['media']; bs=seal['bytes']
    want=set(r['path'] for r in idx['runtime'].values())|set(idx['world_assets'])
    originals={s for s in want if s.endswith(('.png','.svg','.wav','.ogg','.mp3','.webp','.ttf','.otf'))}
    require(set(im)==originals,"imported logical media set differs")
    m16.verify_media(im,bs,root)
    actual={s for s in want if s.endswith(('.json','.bin'))}
    for uri,targets in im.items():
        side=game/(uri[6:]+'.import')
        dep=side.read_text('utf8').split('[deps]',1)[0]
        refs=sorted(set(re.findall(r'(?m)^path(?:\.[\w.-]+)?\s*=\s*"(res://\.godot/imported/[^"]+)"$',dep)))
        require(bool(refs) and refs==targets,"missing/changed engine remap "+uri)
        actual.update(refs)
    require(set(bs)==actual and RAW in raw,"incomplete real imported/raw target set")
    checked_bytes=0
    for uri,(n,h) in bs.items():
        f=game/uri[6:]
        require(f.stat().st_size==n and disk_digest(f)==h,"imported target changed: "+uri)
        checked_bytes+=n
    code={s:disk_digest(game/s) for s in sorted(names) if Path(s).suffix in {'.gd','.gdshader','.tscn','.gdextension'}}
    identity=dict(entry=OFFICIAL,namespace='GardenGuard',project_sha=disk_digest(game/'project.godot'),preset_sha=disk_digest(game/'export_presets.cfg'),input_name_sha=namesig(names),resource_index_sha=disk_digest(reg),import_seal_sha=sha(data),code_sha=sha(json.dumps(code,sort_keys=True,separators=(',',':')).encode()))
    return dict(schema='m15.formal.source-qualification/1',identity=identity,formal_identity=sha(json.dumps(identity,sort_keys=True,separators=(',',':')).encode()),source_members=len(names),selected=len(selected),raw=len(raw),aux=len(names)-len(selected)-len(raw),native_logical=len(im),native_media=len(bs),verified_native_bytes=checked_bytes,real_registered_music=len(songs),full_source_code=code,scope='Current source plus real local Godot imports. No export, no package test and no public-release approval.')
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--evidence',action='store_true')
    args=p.parse_args();res=check()
    if args.evidence:
        path=ROOT/('design/garden-guard/m16/revision/evidence/engineering/formal-source-qualification.json' if m16r.active() else 'design/garden-guard/m16/evidence/engineering/formal-source-qualification.json' if m16.active() else 'design/garden-guard/m15/evidence/engineering/formal-source-qualification.json')
        path.parent.mkdir(exist_ok=True,parents=True)
        path.write_text(json.dumps(res,indent=2,ensure_ascii=False)+'\n','utf8')
    print(json.dumps({k:v for k,v in res.items() if k!='full_source_code'},ensure_ascii=False))
