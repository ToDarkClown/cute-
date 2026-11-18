"""Import generated keyframes to fixed 128px cells; originals are never changed."""
import json,statistics
from pathlib import Path
from PIL import Image,ImageOps
ROOT=Path(__file__).resolve().parents[1];SRC=ROOT/'research/garden-guard/s4/originals'
def resource(path,clips):
    lines=['[gd_resource type="SpriteFrames" format=3]'];animations=[]
    for n,c in enumerate(clips):lines.append(f'[ext_resource type="Texture2D" path="{c["source"]}" id="t{n}"]')
    for n,c in enumerate(clips):
        refs=[]
        for i in range(c['frames']):
            key=f'f{n}_{i}';lines.append(f'[sub_resource type="AtlasTexture" id="{key}"]\natlas = ExtResource("t{n}")\nregion = Rect2({i*128}, 0, 128, 128)\nfilter_clip = true')
            refs.append('{"duration": 1.0, "texture": SubResource("'+key+'")}')
        animations.append('{"frames": ['+', '.join(refs)+'], "loop": '+str(c['loop']).lower()+', "name": &"'+c['name']+'", "speed": '+str(float(c['fps']))+'}')
    lines.append('[resource]\nanimations = ['+',\n'.join(animations)+']')
    dest=ROOT/'game'/path[6:];dest.parent.mkdir(parents=True,exist_ok=True);dest.write_text('\n\n'.join(lines)+'\n','utf8')

def main():
    plan=json.loads((ROOT/'design/garden-guard/s4_plan.json').read_text('utf8'));log=[]
    by_id={item['id']:item for item in plan['images_added']}
    for item in plan['images_added']:
        if item['method']!='imagegen':continue
        dest=ROOT/'game'/item['target'][6:];dest.parent.mkdir(parents=True,exist_ok=True)
        if item['id'].endswith('_portrait'):continue
        name=item['id'][3:];source=SRC/(name+'_clean.png')
        if not source.exists():source=SRC/(name+'.png')
        if not source.exists():continue
        image=Image.open(source).convert('RGBA')
        count=item.get('frames',1)
        if name.startswith('photo_'):
            ImageOps.fit(image,tuple(item['canvas']),Image.Resampling.LANCZOS).save(dest)
            log.append({'source':source.relative_to(ROOT).as_posix(),'target':item['target'],'operation':'aspect fit and Lanczos downsample; full illustration'});continue
        pieces=[]
        for i in range(count):
            piece=image.crop((round(image.width*i/count),0,round(image.width*(i+1)/count),image.height))
            box=piece.getchannel('A').point(lambda a:255 if a>48 else 0).getbbox()
            if not box:raise ValueError('empty frame '+str(source))
            pieces.append(piece.crop(box))
        factor=min(106/max(p.width for p in pieces),108/max(p.height for p in pieces))
        strip=Image.new('RGBA',(128*count,128));bounds=[]
        for i,p in enumerate(pieces):
            p=p.resize((max(1,round(p.width*factor)),max(1,round(p.height*factor))),Image.Resampling.LANCZOS)
            x=(128-p.width)//2;y=116-p.height
            if name.startswith('fx_'):y=(128-p.height)//2
            strip.alpha_composite(p,(128*i+x,y));bounds.append([x,y,p.width,p.height])
        strip.save(dest)
        if name.endswith('_idle'):
            portrait=dest.with_name('portrait.png');strip.crop((0,0,128,128)).resize((96,96),Image.Resampling.LANCZOS).save(portrait)
        log.append({'source':source.relative_to(ROOT).as_posix(),'target':item['target'],'operation':'equal columns, shared clip scale, fixed foot y116; no invented or duplicated poses','scale':factor,'bounds':bounds})
    for actor in plan['actors_added']:
        clips=[dict(c,source=by_id[c['source_alias']]['target']) for c in actor['clips']]
        if all((ROOT/'game'/c['source'][6:]).exists() for c in clips):resource(actor['resource'],clips)
    for effect in plan['effects_added']:
        source=by_id[effect['source_alias']]['target']
        if (ROOT/'game'/source[6:]).exists():resource(effect['resource'],[dict(effect,name='play',source=source)])
    (ROOT/'research/garden-guard/s4/processing.json').write_text(json.dumps(log,ensure_ascii=False,indent=2)+'\n','utf8')
    print('Imported',len(log),'S4 PNG assets; missing inputs remain uncreated.')
if __name__=='__main__':main()
