"""Deterministic grid slicing, uniform clip scale and foot registration of imagegen strips.

No synthetic poses, mirroring or frame duplication. Originals remain untouched.
"""
import json
import statistics
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'research/garden-guard/s3/originals'
OUT=ROOT/'game/assets/garden_guard_s3'

def strip(actor,clip,count):
    source=SRC/f'{actor}_{clip}.png'
    if not source.exists(): return
    im=Image.open(source).convert('RGBA'); pieces=[]
    for i in range(count):
        piece=im.crop((round(i*im.width/count),0,round((i+1)*im.width/count),im.height))
        box=piece.getchannel('A').point(lambda a:255 if a>32 else 0).getbbox()
        if not box: raise ValueError(source)
        pieces.append(piece.crop(box))
    ratio=min(100/statistics.median(p.width for p in pieces),106/max(p.height for p in pieces))
    result=Image.new('RGBA',(count*128,128))
    bounds=[]
    for i,p in enumerate(pieces):
        p=p.resize((round(p.width*ratio),round(p.height*ratio)),Image.Resampling.LANCZOS)
        x=i*128+(128-p.width)//2;y=116-p.height
        result.alpha_composite(p,(x,y));bounds.append([x-i*128,y,p.width,p.height])
    target=OUT/'actors'/actor/f'{clip}.png';target.parent.mkdir(parents=True,exist_ok=True);result.save(target)
    if clip=='idle':
        face=result.crop((0,0,128,128)).resize((96,96),Image.Resampling.LANCZOS);face.save(target.with_name('portrait.png'))
    return {'source':str(source.relative_to(ROOT)), 'target':str(target.relative_to(ROOT)), 'scale':ratio,'bounds':bounds,'operations':['equal-column slice','uniform clip scale','foot y=116','Lanczos downsample']}

def frames(actor,clips):
    lines=['[gd_resource type="SpriteFrames" format=3]'];animations=[]
    for n,c in enumerate(clips):
        alias='res://assets/garden_guard_s3/actors/'+actor+'/'+c['name']+'.png'
        lines.append(f'[ext_resource type="Texture2D" path="{alias}" id="t{n}"]')
    for n,c in enumerate(clips):
        refs=[]
        for i in range(c['frames']):
            key=f'f{n}_{i}';lines.append(f'[sub_resource type="AtlasTexture" id="{key}"]\natlas = ExtResource("t{n}")\nregion = Rect2({i*128}, 0, 128, 128)\nfilter_clip = true')
            refs.append('{"duration": 1.0, "texture": SubResource("'+key+'")}')
        animations.append('{"frames": ['+', '.join(refs)+'], "loop": '+str(c['loop']).lower()+', "name": &"'+c['name']+'", "speed": '+str(float(c['fps']))+'}')
    lines.append('[resource]\nanimations = ['+',\n'.join(animations)+']')
    path=ROOT/'game/assets/animations/garden_guard/s3'/f'{actor}.tres';path.parent.mkdir(parents=True,exist_ok=True);path.write_text('\n\n'.join(lines)+'\n','utf8')

def main():
    plan=json.loads((ROOT/'design/garden-guard/s3_plan.json').read_text('utf8'));log=[]
    for actor in plan['actors_added']:
        if not all((SRC/f'{actor["id"]}_{c["name"]}.png').exists() for c in actor['clips']): continue
        for c in actor['clips']:log.append(strip(actor['id'],c['name'],c['frames']))
        frames(actor['id'],actor['clips'])
    (ROOT/'research/garden-guard/s3/processing.json').write_text(json.dumps(log,indent=2)+'\n','utf8')

if __name__=='__main__':main()
