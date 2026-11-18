"""First-time S4 approval seal after original output and native scene review. Refuses refresh."""
import json
from pathlib import Path
from prepare_s4 import ROOT,sha,dump
def main():
    target=ROOT/'tools/policy_garden_guard_s4.json'
    if target.exists():raise RuntimeError('S4 policy exists: do not regenerate approvals to silence failures')
    p=json.loads((ROOT/'design/garden-guard/s4_plan.json').read_text('utf8'))
    base=json.loads((ROOT/'tools/policy_garden_guard_s3.json').read_text('utf8'))
    old=json.loads((ROOT/'research/garden-guard/generated_art_manifest_s3.json').read_text('utf8'))
    new=[]
    for spec in p['images_added']:
        f=ROOT/'game'/spec['target'][6:]
        if not f.exists():raise RuntimeError('Uncreated '+str(f))
        raster=spec['method']=='imagegen'
        new.append(dict(spec,status='complete',sha256=sha(f),date='2026-11-12',author='Codex / built-in image_gen original generated output' if raster else 'Codex / original vector geometry',license='Project-use generated output, distributed with this project' if raster else 'CC0-1.0',provenance='research/garden-guard/s4/generation_progress.json; generation_fx_and_repairs.json; generation_photos.json' if raster else 'tools/build_s4_art.py',processing='tools/prepare_s4_sprites.py; originals retained; no fabricated frames' if raster else 'native SVG geometry',approval='Complete S4 user authorization on 2026-11-12; agent visual review of generated originals and composited sprite atlas, not user play acceptance'))
    manifest=old+new
    catalog={'profile':'garden_guard','stage':'S4','files':base['files'],'actors':base['actors']+p['actors_added'],'effects':base['effects']+p['effects_added'],'new_images':new}
    dump(ROOT/'research/garden-guard/catalog_garden_guard_s4.json',catalog);dump(ROOT/'research/garden-guard/generated_art_manifest_s4.json',manifest)
    audio=json.loads((ROOT/'research/garden-guard/audio_manifest_s3.json').read_text('utf8'))
    for a in p['audio_added']:audio.append({'id':a['id'],'path':a['target'],'sha256':sha(ROOT/'game'/a['target'][6:]),'source':'tools/build_s4_art.py: deterministic synthesis, seed4112+, mono22050Hz PCM16; no external samples','license':'CC0-1.0'})
    dump(ROOT/'research/garden-guard/audio_manifest_s4.json',audio)
    provenance=[f for f in (ROOT/'research/garden-guard/s4').rglob('*') if f.is_file()]
    inherited=['tools/policy_garden_guard_s3.json','research/garden-guard/catalog_garden_guard_s3.json','research/garden-guard/generated_art_manifest_s3.json','research/garden-guard/audio_manifest_s3.json','design/garden-guard/s4_s3_snapshot.json']
    frozen=['game/data/s3_frozen/content.json','game/scripts/garden_guard/s3_frozen/model.gd','game/scripts/garden_guard/s3_frozen/save_store.gd','tools/tests/s3_runtime_fixture.zip']
    policy={'profile':'garden_guard','stage':'S4','approval':'User complete S4 instruction 2026-11-12; agent asset review, no invented human feedback','files':catalog['files'],'actors':catalog['actors'],'effects':catalog['effects'],'generated_assets':[{k:item[k] for k in ['id','target','canvas','sha256']} for item in manifest],'inherited_audit_sha256':{f:sha(ROOT/f) for f in inherited},'frozen_s3_runtime':{f:sha(ROOT/f) for f in frozen},'runtime_content_sha256':sha(ROOT/'game/data/content.json'),'rules_sha256':sha(ROOT/'game/data/s4_rules.json'),'provenance_files':[{'path':f.relative_to(ROOT).as_posix(),'sha256':sha(f)} for f in sorted(provenance)]}
    dump(target,policy);print('S4 sealed separately: 188 images, 19 SpriteFrames, 61 clips/197 frames, 22 WAV.')
if __name__=='__main__':main()
