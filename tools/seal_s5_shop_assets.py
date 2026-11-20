"""Create the separate reviewed shop increment once; never refresh approvals."""
import json
from pathlib import Path
from PIL import Image
from prepare_s5_shop_art import ROOT, GAME, RESEARCH, read, write, digest

def main():
    policy_path=ROOT/'tools/policy_garden_guard_s5_shop.json'
    manifest_path=RESEARCH.parent/'generated_art_manifest_s5_shop.json'
    if policy_path.exists() or manifest_path.exists():
        raise SystemExit('Shop approval already exists. Refusing automatic approval refresh.')
    config=read(GAME/'data/s5_cosmetic_art.json')
    processing=read(RESEARCH/'skin_processing.json')
    resources=read(RESEARCH/'visual_data_resources.json')
    coverage=read(RESEARCH/'mask_coverage.json')
    catalog=read(GAME/'data/s5_shop_catalog.json')
    assert config['ready'] and len(catalog['items'])==18
    assert len(processing)==48 and sum(x['frames'] for x in processing)==169
    assert len(resources)==6 and len(coverage)==96 and sum(x['frames'] for x in coverage)==338
    assert all(min(x['pixels'])>0 for x in coverage)
    images=[]
    sources={row['target'].split('/normalized/',1)[1]:row for row in processing}
    for path in sorted((GAME/'assets/garden_guard_s5_shop').rglob('*')):
        if path.suffix not in ['.png','.svg']:continue
        target='res://'+path.relative_to(GAME).as_posix()
        rel=path.relative_to(GAME/'assets/garden_guard_s5_shop').as_posix()
        kind=rel.split('/')[0]
        if path.suffix=='.png':
            with Image.open(path) as im: canvas=list(im.size)
        else:canvas=[128,128]
        id='shop_'+rel.rsplit('.',1)[0].replace('/','_')
        provenance={'method':'original native SVG' if path.suffix=='.svg' else 'explicit animation region-mask data','source':'tools/build_s5_shop_visual_data.py'}
        if kind=='skins':
            name=rel.removeprefix('skins/')
            item=sources[name]
            id='shop_'+name.rsplit('.',1)[0].replace('/','_')
            provenance={'method':'built-in image_gen outfit derivative; equal cells registered to original pose footprint','source':item['source'],'source_sha256':item['source_sha256'],'processing':'research/garden-guard/shop/skin_processing.json'}
        images.append({'id':id,'target':target,'canvas':canvas,'sha256':digest(path),'kind':kind,'status':'complete','license':'Project original generated/native vector artwork and cosmetic derivatives of approved existing sprites; original source notices retained','provenance':provenance})
    assert len(images)==162
    for resource in resources:
        resource['sha256']=digest(GAME/resource['resource'][6:])
    evidence={}
    for path in ['game/data/s5_shop_catalog.json','game/data/s5_cosmetic_art.json','research/garden-guard/shop/skin_processing.json','research/garden-guard/shop/mask_coverage.json','research/garden-guard/shop/generation_prompts.json','tools/prepare_s5_shop_art.py','tools/build_s5_shop_visual_data.py']:
        evidence[path]=digest(ROOT/path)
    sources={row['source']:row['source_sha256'] for row in processing}
    base={path:digest(ROOT/path) for path in ['tools/policy_garden_guard_s5.json','tools/policy_garden_guard_s5_hd.json','research/garden-guard/catalog_garden_guard_s5.json','research/garden-guard/generated_art_manifest_s5.json']}
    policy={'version':1,'images':images,'resources':resources,'evidence':evidence,'source_masters':sources,'frozen_baseline':base,'counts':{'images':162,'png':144,'svg':18,'resources':6,'animations':48,'frames':169,'body_poses':338,'head_poses':300,'products':18}}
    write(manifest_path,images)
    write(policy_path,policy)
    print('Sealed independent 162-image / 6-resource shop increment. Original S5/HD approvals unchanged.')

if __name__=='__main__':main()
