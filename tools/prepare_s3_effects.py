"""Slice generated effect frames without inventing poses or expanding source counts."""
import json
import shutil
from pathlib import Path
from PIL import Image
from prepare_s3_sprites import ROOT,SRC,OUT

def main():
    plan=json.loads((ROOT/'design/garden-guard/s3_plan.json').read_text('utf8'))
    for name,size in [('spore_projectile',64),('haste_mark',32)]:
        im=Image.open(SRC/(name+'.png')).convert('RGBA')
        box=im.getchannel('A').point(lambda a:255 if a>160 else 0).getbbox();im=im.crop(box)
        im.thumbnail((size-8,size-8),Image.Resampling.LANCZOS)
        out=Image.new('RGBA',(size,size));out.alpha_composite(im,((size-im.width)//2,(size-im.height)//2))
        path=OUT/'fx'/(name+'.png');path.parent.mkdir(parents=True,exist_ok=True);out.save(path)
    for spec in plan['effects_added']:
        name=spec['source_alias'][3:];im=Image.open(SRC/(name+'.png')).convert('RGBA');pieces=[]
        for i in range(4):
            p=im.crop((round(im.width*i/4),0,round(im.width*(i+1)/4),im.height))
            box=p.getchannel('A').point(lambda a:255 if a>32 else 0).getbbox();pieces.append(p.crop(box))
        ratio=min(106/max(p.width for p in pieces),106/max(p.height for p in pieces))
        strip=Image.new('RGBA',(512,128))
        for i,p in enumerate(pieces):
            p=p.resize((round(p.width*ratio),round(p.height*ratio)),Image.Resampling.LANCZOS)
            strip.alpha_composite(p,(i*128+(128-p.width)//2,(128-p.height)//2))
        path=OUT/'fx'/(name+'.png');path.parent.mkdir(parents=True,exist_ok=True);strip.save(path)
        source='res://assets/garden_guard_s3/fx/'+name+'.png'
        lines=['[gd_resource type="SpriteFrames" format=3]',f'[ext_resource type="Texture2D" path="{source}" id="t0"]'];refs=[]
        for i in range(4):
            lines.append(f'[sub_resource type="AtlasTexture" id="f{i}"]\natlas = ExtResource("t0")\nregion = Rect2({i*128}, 0, 128, 128)\nfilter_clip = true')
            refs.append('{"duration": 1.0, "texture": SubResource("f'+str(i)+'")}')
        lines.append('[resource]\nanimations = [{"name": &"play", "loop": false, "speed": 12.0, "frames": ['+', '.join(refs)+']}]')
        (ROOT/'game'/spec['resource'][6:]).write_text('\n\n'.join(lines)+'\n','utf8')
    art=json.loads((ROOT/'game/data/art_library.json').read_text('utf8'))
    for item in plan['images_added']:art['textures'][item['id']]=item['target']
    for actor in plan['actors_added']:art['actors'][actor['id']]=actor['resource']
    art['effects']={Path(e['resource']).stem:e['resource'] for e in plan['effects_added']}
    (ROOT/'game/data/art_library.json').write_text(json.dumps(art,ensure_ascii=False,indent=2)+'\n','utf8')
    for item in plan['images_added']:
        src=ROOT/'game'/item['target'][6:];dest=ROOT/'research/garden-guard/s3/final'/src.relative_to(OUT);dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(src,dest)

if __name__=='__main__':main()
