"""Audit the real source-game resource graph without importing/starting Godot or building an export.
Classifications are conservative: structural proofs, dynamic family, former source witness, QA and historical origins are distinct.
Never glob the entire tests/ directory into a ship-list. Generated evidence is local M13 only."""
from __future__ import annotations
import argparse,collections,hashlib,json,re
from pathlib import Path
from m45_contract import canonical
ROOT=Path(__file__).resolve().parents[1]; GAME=ROOT/'game'; DOC=ROOT/'design/garden-guard/m13/evidence'
TEXT={'.gd','.tscn','.tres','.gdshader','.json','.godot'}
RESOURCE=TEXT|{'.png','.webp','.svg','.jpg','.jpeg','.ogg','.wav','.mp3','.ttf','.otf','.woff2','.map','.gz','.res','.glb','.webm','.csv'}
URL=re.compile(r'''["']res://([^"'\r\n]*)["']''')
LOAD=re.compile(r'\b(?:load|preload|load_threaded_request|get_file_as_string|get_file_as_bytes|get_sha256|file_exists|dir_exists_absolute|open|load_from_file)\(')
AROOT=[
'scripts/garden_guard/m13/player.gd','scenes/garden_guard/app.tscn',
'tests/m12_theme_index.json','tests/m67_plan.json','tests/m67_growth.json','tests/m45_trial_v5_rules.json','tests/m45_v5_growth_rules.json','tests/m45_v5_reward_rules.json','tests/m45_v5_guard_scale.json',
'tests/m12_corgi_library.gd','tests/m12_corgi_view.gd','tests/m12_form_view.gd','tests/m12_perf_hud.gd','tests/m10_enemy_hud.gd','tests/m12_perf_flowers.gd',
'tests/m67_special.gd','tests/campaign_codex/book.gd','tests/campaign_codex/catalog.gd',
'data/m13/catalog.json']
# Some directories are enumerated by actor/skin/clip, not via a literal res://file.
# V1 files retained for the twenty non-V2 forms (and V1 audit); avoid treating all V1 as active V2.
FAMILIES={
'data/m13/maps':'active-candidate-map','data/m13/homes':'active-directional-native-resource',
'tests/m12_forms_v2':'art-v2-registered',
'tests/m12_forms':'m12-baseline-and-v1-overlap',
'tests/m12_corgi':'corgi-base-and-crossmode',
'tests/m32_home_art':'regional-shop-home-directions',
'tests/m3c_art':'interactive-art',
'tests/m10_badges':'route-markers',
'tests/m11_fx':'battle-fx','tests/m11_fx_audio':'battle-audio','tests/m9_fire':'persistent-fire',
'tests/m8_forms':'remaining-actor-forms-and-legacy-sources',
'tests/m9_waves':'native-legacy-attestation','tests/m11_waves':'native-legacy-attestation'}
QA_FILE=re.compile(r'(?:^|_)(?:probe|runner|compare|test|qa|native_probe|gallery)(?:_|$)')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def audit():
    entries={};edges=set();dyn=set();missing=set(); reasons=collections.defaultdict(set);todo=[];external=[];past=[]
    def add(n,kind,src=None):
        if not n or '..' in Path(n).parts:return
        p=GAME/n
        if not p.is_file():return
        reasons[n].add(kind)
        if src:edges.add((src,n))
        if n not in entries:
            entries[n]={'bytes':p.stat().st_size,'sha256':sha(p)};todo.append(n)
    for n in AROOT:add(n,'explicit-root')
    for f,why in FAMILIES.items():
        for p in (GAME/f).rglob('*'):
            if p.is_file() and p.suffix.lower() in RESOURCE:add(p.relative_to(GAME).as_posix(),why)
    # Only the actual 300 G origins used by the old signature gate. Never include its history directory.
    for p in (GAME/'tests/m67_frozen').glob('G[0-9][0-9][0-9].json'):add(p.relative_to(GAME).as_posix(),'native-legacy-attestation')
    for n in ['tests/m67_frozen/index.json','tests/m9_waves/index.json','tests/m11_waves/index.json']:add(n,'native-legacy-attestation')
    cat=json.loads((GAME/'data/m13/catalog.json').read_bytes())
    for gid,row in cat['maps'].items():
        if not (GAME/row['resource'][6:]).is_file() or sha(GAME/row['resource'][6:])!=row['compressed_sha256']:raise ValueError('candidate map mismatch '+gid)
        add(row['bgm'].removeprefix('res://'),'region-bgm','data/m13/catalog.json')
    while todo:
        n=todo.pop();p=GAME/n
        if p.suffix.lower() not in TEXT:continue
        s=p.read_text('utf8',errors='replace')
        for m in URL.finditer(s):
            target=m[1]
            if target and len(target)<512 and not any(c in target for c in '*?#') and (GAME/target).is_file():
                add(target,'literal',n)
            elif target in ('','tests/','assets/','data/') or (target and len(target)<512 and ('%' in target or '{' in target or target.endswith('/') or not Path(target).suffix)):pass
            elif len(target)<512 and not any(c in target for c in '*?#') and p.suffix in ('.gd','.tscn','.tres'):missing.add((n,target))
        if p.suffix=='.gd':
            for i,line in enumerate(s.splitlines(),1):
                l=line.strip()
                if l.startswith('#'):continue
                if LOAD.search(l) and (('+' in l or '%' in l or '.path_join(' in l or 'res://' not in l) and len(l)<1100):
                    dyn.add((n,i,l))
        if p.suffix=='.json' and 'forms' in n:
            def descend(o):
                if isinstance(o,dict):
                    for k,v in o.items():
                        if isinstance(v,str) and v.startswith('design/') and k.startswith(('approved','source','original')):external.append((k,v))
                        elif isinstance(v,(list,dict)):descend(v)
                elif isinstance(o,list):
                    for v in o:descend(v)
            descend(json.loads(s))
    # Explicit baseline manifest samples are source evidence, not runtime downloadable resources.
    for n,row in sorted(entries.items()):
        p=Path(n);tags=sorted(reasons[n]); is_test=n.startswith('tests/')
        if is_test and p.suffix=='.gd' and QA_FILE.search(p.stem):cl='qa-or-legacy-reachability-review'
        elif 'native-legacy-attestation' in tags:cl='old-native-signature-or-preview-input'
        elif is_test:cl='candidate-shared-source-export-excluded'
        elif n.startswith('data/m13/'):cl='candidate-own-raw-data'
        elif n.startswith('scripts/garden_guard/m13'):cl='candidate-own-code'
        else:cl='formal-shared'
        row.update(category=cl,reasons=tags)
    # Actual player-root literal graph is narrower than the source-attestation inventory.
    children=collections.defaultdict(set)
    for src,dst in edges:children[src].add(dst)
    player=set();stack=['scripts/garden_guard/m13/player.gd']
    while stack:
        n=stack.pop()
        if n not in player:
            player.add(n);stack.extend(children[n])
    index=json.loads((GAME/'scripts/garden_guard/m13/generated/index.json').read_bytes())
    origins={'tests/'+name for name in index['modules']}
    for n in origins:
        if n in entries and n not in player:entries[n]['category']='authoring-source-native-sha-witness'
    still_in_tests=sorted(n for n in player if n.startswith('tests/') and n.endswith('.gd'))
    for n in still_in_tests:entries[n]['player_root_literal_edge']=True
    current={}
    for tag,dirname in [('m8','m8_forms'),('v1','m12_forms'),('v2','m12_forms_v2')]:
        for key,spec in json.loads((GAME/'tests'/dirname/'manifest.json').read_bytes())['forms'].items():
            actor=spec['actor'];want='v2' if actor in ('bigmouth','mushroom','fog') else 'v1' if actor=='bell' else 'm8'
            if tag!=want:continue
            for st in spec['clips'].values():current[st['path'][6:]]=key
            if spec.get('portrait_texture'):current[spec['portrait_texture'][6:]]=key
    for n,row in entries.items():
        if n.startswith('data/m13/maps/') and n.endswith('.map.gz'):row['category']='producer-witness-not-runtime'
        if n in current:row['active_form']=current[n]
        elif n.startswith(('tests/m8_forms/','tests/m12_forms/','tests/m12_forms_v2/')) and n.endswith('.png'):row['category']='retained-art-comparison-never-copy-all'
    facts={'player_root_physical_legacy_script_refs':still_in_tests,'player_root_literal_script_count':sum(n.endswith('.gd') for n in player),'linked_business_scripts':len(index['modules']),'current_form_texture_paths':len(current),'formal_main':'res://scenes/garden_guard/app.tscn','m13_player':'res://scripts/garden_guard/m13/player.gd','m13_isolation_driver':'res://tests/m13_play.gd','m12_historical_driver':'res://tests/m67_play.gd','catalog_sha256':sha(GAME/'data/m13/catalog.json'),'map_count':len(cat['maps']),'windows_export_preset_sha256':sha(GAME/'export_presets.cfg'),'windows_excludes_tests':'tests/*' in (GAME/'export_presets.cfg').read_text('utf8'),'windows_default_main_preserved':'res://scenes/garden_guard/app.tscn' in (GAME/'project.godot').read_text('utf8'),'counts':dict(sorted(collections.Counter(v['category'] for v in entries.values()).items())),'literal_edges_and_explicit_bgm':len(edges),'dynamic_call_sites_for_review':len(dyn),'missing_literal_candidates':len(missing),'export_or_native_claim':False}
    return {'schema':'m13.runtime-inventory/1','facts':facts,'files':dict(sorted(entries.items())),'edges':[list(t) for t in sorted(edges)],'dynamic_calls':[list(t) for t in sorted(dyn)],'missing_literal_review':[list(t) for t in sorted(missing)],'archive_sources_not_runtime':[list(t) for t in sorted(set(external))],'not_collected':['tests/* wildcard','debug launchers, policy runners, screenshot fixtures','historical G map versions and Q dump directories','design documents and approved-art source canvases'],'limits':['A literal graph can overinclude disabled paths. Dynamic site listings are evidence, not proof that every such call executed.','Old native packet signature gates still reopen authoring wave layers; raw files and test-path references must be explicitly remapped before a release.','all_resources does not guarantee raw JSON, gzip or decoded PNG bytes are included; export not authorized.']}
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--write',action='store_true');q=parser.parse_args()
    result=audit();payload=canonical(result);dst=DOC/'runtime-dependencies.json'
    if q.write:DOC.mkdir(parents=True,exist_ok=True);dst.write_bytes(payload)
    elif not dst.is_file() or dst.read_bytes()!=payload:raise SystemExit('M13 graph differs; regenerate after reviewing worktree changes')
    print(json.dumps(result['facts'],ensure_ascii=False,indent=2));print('sha256',hashlib.sha256(payload).hexdigest())
if __name__=='__main__':main()
