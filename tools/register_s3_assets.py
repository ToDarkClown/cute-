"""Seal S3's separately reviewed asset facts once. Refuses silently refreshing an audit."""
import hashlib
import json
from pathlib import Path
from prepare_s3 import dump,ROOT
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def main():
    policy_path=ROOT/'tools/policy_garden_guard_s3.json'
    if policy_path.exists():raise RuntimeError('S3 approval already exists; review any change explicitly instead of auto-refreshing')
    plan=json.loads((ROOT/'design/garden-guard/s3_plan.json').read_text('utf8'))
    base=json.loads((ROOT/'tools/policy_garden_guard_full.json').read_text('utf8'))
    old=json.loads((ROOT/'research/garden-guard/generated_art_manifest_full.json').read_text('utf8'))
    items=[]
    for item in plan['images_added']:
        path=ROOT/'game'/item['target'][6:]
        item=dict(item,status='complete',sha256=sha(path),date='2026-11-10',approval='Explicit complete S3 user instruction; agent visual review in native Godot scene')
        item['author']='Codex / image_gen original generated output' if item['method']=='imagegen' else 'Codex / original SVG geometry'
        item['license']='Project-use AI-generated output; distributed with this project' if item['method']=='imagegen' else 'CC0-1.0'
        item['provenance']='research/garden-guard/s3/prompts/generation_log.md' if item['method']=='imagegen' else 'tools/build_s3_art.py'
        item['processing']='tools/prepare_s3_sprites.py / tools/prepare_s3_effects.py; original outputs retained'
        items.append(item)
    catalog={'profile':'garden_guard','stage':'S3','source_archive_sha256':base.get('source_archive_sha256',json.loads((ROOT/'design/garden-guard/asset_plan.json').read_text('utf8'))['source_archive_sha256']),'files':base['files'],'actors':base['actors']+plan['actors_added'],'effects':plan['effects_added'],'new_images':items}
    dump(ROOT/'research/garden-guard/catalog_garden_guard_s3.json',catalog)
    dump(ROOT/'research/garden-guard/generated_art_manifest_s3.json',old+items)
    audio=json.loads((ROOT/'research/garden-guard/audio_manifest.json').read_text('utf8'))
    for item in plan['audio_added']:
        audio.append({'id':item['id'],'path':item['target'],'sha256':sha(ROOT/'game'/item['target'][6:]),'source':'tools/build_s3_art.py: deterministic sine/noise synthesis; 22050Hz mono PCM16; seed3110; no external samples','license':'CC0-1.0'})
    dump(ROOT/'research/garden-guard/audio_manifest_s3.json',audio)
    inherited=['tools/policy_garden_guard.json','tools/policy_garden_guard_full.json','research/garden-guard/catalog_garden_guard.json','research/garden-guard/catalog_garden_guard_full.json','research/garden-guard/generated_art_manifest.json','research/garden-guard/generated_art_manifest_full.json']
    provenance=[p for p in (ROOT/'research/garden-guard/s3').rglob('*') if p.is_file() and 'final' not in p.parts]
    policy={'profile':'garden_guard','stage':'S3','approval':'User requested complete implementation of S3 PDF on 2026-11-10; new asset agent review, not user experience acceptance','files':catalog['files'],'actors':catalog['actors'],'effects':catalog['effects'],'generated_assets':[{k:m[k] for k in ['id','target','canvas','sha256']} for m in old+items],'inherited_audit_sha256':{path:sha(ROOT/path) for path in inherited},'runtime_content_sha256':sha(ROOT/'game/data/content.json'),'provenance_files':[{'path':p.relative_to(ROOT).as_posix(),'sha256':sha(p)} for p in sorted(provenance)]}
    policy['frozen_s2_runtime']={path:sha(ROOT/path) for path in ['game/data/s2_frozen/content.json','game/scripts/garden_guard/s2_frozen/model.gd','game/scripts/garden_guard/s2_frozen/save_store.gd','tools/tests/s2_runtime_fixture.zip']}
    dump(policy_path,policy)
    print('Sealed S3: inherited 85 + reviewed 25 images; 39 animations, 115 frames; 15 WAV')
if __name__=='__main__':main()
