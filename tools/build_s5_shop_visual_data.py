"""Build explicit per-frame cosmetic pose and palette data for visual review.

No policy approval. Original sources and imagegen masters remain untouched.
"""
import argparse, json, shutil
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from prepare_s5_shop_art import ROOT, RESEARCH, GAME, contracts, write, read, digest

STAGE = RESEARCH / 'visual_data'

def items():
    result={}
    fits={
        'straw_hat':{'bigmouth':{'offset':[0,-11],'scale':.48},'claude':{'offset':[-5,-7],'scale':.30}},
        'night_cap':{'bigmouth':{'offset':[0,-9],'scale':.46}},
        'leaf_cap':{'slime':{'offset':[0,-9],'scale':.40}},
        'sprout_clip':{'bigmouth':{'offset':[17,8],'scale':.25},'claude':{'offset':[-13,11],'scale':.20}},
        'paper_bow':{'claude':{'offset':[-13,12],'scale':.23}},
        'flower_clip':{'bigmouth':{'offset':[17,9],'scale':.23},'claude':{'offset':[-13,12],'scale':.20}}
    }
    for path in sorted((RESEARCH/'vector').glob('*.svg')):
        target='res://assets/garden_guard_s5_shop/items/'+path.name
        dest=STAGE/target[6:];dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(path,dest)
        result[path.stem]={'texture':target}
        if path.stem in fits: result[path.stem]['fit']=fits[path.stem]
    # Product swatches are separate from the actual sparse body-surrounding art.
    # Everything stays within the existing companion window's 144px display area.
    surrounds={
        'fireflies':'<g fill="#f5db86" stroke="#aa8b46" stroke-width="1"><circle cx="7" cy="42" r="3.5"/><circle cx="121" cy="62" r="4"/><circle cx="96" cy="17" r="3"/><circle cx="20" cy="111" r="2.5"/></g><path d="M7 33v-4m-7 13H-3m124 11v-4m7 13h4M92 10l-2-3" stroke="#d7b85d" stroke-width="1.5"/>',
        'falling_leaves':'<g fill="#b0c28b" stroke="#79513c" stroke-width="1.2"><path d="M2 67q-2-18 13-16 2 15-13 16ZM112 34q-3-19 12-17 4 15-12 17ZM25 117q-7-12 6-17 10 13-6 17Z"/></g><path d="m3 65 8-10m103-24 7-10m-95 94 2-9" stroke="#79513c" stroke-width="1"/>',
        'bubbles':'<g fill="#e3eee3" fill-opacity="0.48" stroke="#809e8b" stroke-width="1.2"><circle cx="9" cy="35" r="7"/><circle cx="121" cy="74" r="6"/><circle cx="104" cy="14" r="5"/><circle cx="26" cy="117" r="4"/></g><path d="M5 34q-1-4 3-5m110 44q-1-3 2-4M102 13l2-2" stroke="#fffdf2" stroke-width="2" fill="none"/>',
        'paper_ring':'<ellipse cx="64" cy="65" rx="60" ry="54" fill="none" stroke="#b0c18e" stroke-width="1.2" stroke-dasharray="3 9"/><g fill="#d9e2bc" stroke="#79513c" stroke-width="1.2"><path d="m1 50 3-12 11 5-4 13ZM114 38l3-13 10 5-3 13Z"/></g>'
    }
    for id, shapes in surrounds.items():
        target='res://assets/garden_guard_s5_shop/items/'+id+'_surround.svg'
        dest=STAGE/target[6:]
        dest.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">'+shapes+'</svg>\n','utf8')
        result[id]['runtime_texture']=target
    colors={'bigmouth':[.89,.61,.39],'claude':[.53,.70,.39],'slime':[.60,.77,.39],'armadillo':[.45,.63,.36]}
    for actor,color in colors.items():
        id=actor+'_palette'
        target='res://assets/garden_guard_s5_shop/items/'+id+'.svg'
        rgb='#'+''.join(f'{round(x*255):02x}' for x in color)
        svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><path d="M27 45Q14 57 25 86q11 29 42 23 35-5 39-36 3-26-21-37-30-17-58 9Z" fill="#f1e6cc" stroke="#79513c" stroke-width="3"/><circle cx="44" cy="65" r="16" fill="{rgb}" stroke="#79513c" stroke-width="2"/><circle cx="78" cy="58" r="13" fill="#fff0d8" stroke="#79513c" stroke-width="2"/><circle cx="76" cy="88" r="12" fill="#d0b387" stroke="#79513c" stroke-width="2"/><path d="M65 36q-8-23 13-25 13 18-13 25Z" fill="#9db879" stroke="#79513c" stroke-width="3"/></svg>'
        dest=STAGE/target[6:];dest.parent.mkdir(parents=True,exist_ok=True);dest.write_text(svg+'\n','utf8')
        result[id]={'texture':target,'color':color}
        result[actor+'_garden']={'portrait_actor':actor}
    return result

def pose(actor, clip, frame, image):
    p = np.array(image.resize((128,128)), dtype=np.int16)
    rr,gg,bb,aa = [p[:,:,i] for i in range(4)]
    yy,xx = np.indices(aa.shape)
    bounds = image.getchannel('A').point(lambda a:255 if a>128 else 0).getbbox()
    unit = image.width / 128
    bounds = [v/unit for v in bounds]
    head = None
    if actor == 'claude':
        pixels = (aa>160)&(rr>150)&(rr-gg>38)&(gg>65)&(bb<145)&(xx>20)&(xx<104)
        counts = pixels.sum(axis=1)
        # The narrow hair curl is above the scalp and must not become a hat pivot.
        rows = np.flatnonzero(counts>=22)
        if not len(rows): raise ValueError(f'Missing Claude scalp {clip}:{frame}')
        top = int(rows[0])
        band = pixels & (yy>=top)&(yy<top+5)
        y,x = np.nonzero(band)
        point = [round(float(x.mean()),2), top+2]
        rotation = {'held':[-12,9], 'sleep_start':[0,-18], 'sleep_loop':[-18,-16,-14,-17], 'wake':[-15,0,0,-5]}.get(clip, [])
        angle = rotation[frame] if frame<len(rotation) else 0
        head = {'position':[point[0]-64,point[1]-64], 'rotation_deg':angle,'scale':[1,1],'layer':'front'}
    elif actor in ['bigmouth','slime']:
        pixels = (aa>160)&(rr>175)&(gg>125)&(bb>105)&(rr-gg>8)&(gg-bb<70)
        if actor == 'bigmouth': pixels &= xx<76
        counts = pixels.sum(axis=1)
        rows = np.flatnonzero(counts >= (9 if actor=='bigmouth' else 7))
        if not len(rows): raise ValueError(f'Missing head {actor}/{clip}:{frame}')
        top = int(rows[0])
        band = pixels & (yy>=top)&(yy<top+7)
        y,x = np.nonzero(band)
        point = [round(float(x.mean()),2),top+2]
        rotation = {'pet_loop':[-5,7,-3,4], 'pet_start':[0,-8], 'pet_end':[-8,0], 'held':[-10,8], 'land':[-5,0]}.get(clip,[]) if actor=='bigmouth' else []
        angle = rotation[frame] if frame<len(rotation) else 0
        sy = .65 if actor=='slime' and clip=='attack' and frame<2 else 1
        head = {'position':[point[0]-64,point[1]-64], 'rotation_deg':angle,'scale':[1,sy],'layer':'front'}
    result = {'aura':{'position':[round((bounds[0]+bounds[2])/2-64,2),round((bounds[1]+bounds[3])/2-64,2)]}}
    if head: result['head'] = head
    return result

def palette_mask(actor, skin, clip, image, frame_poses, count):
    p=np.array(image,dtype=np.int16)
    r,g,b,a=[p[:,:,i] for i in range(4)]
    yy,xx=np.indices(a.shape)
    cell=image.height
    u=cell/128
    localx=(xx%cell)/u
    localy=yy/u
    opaque=a>160
    if actor=='slime':
        use=opaque&(r>175)&(g>130)&(b>110)
    elif actor=='armadillo':
        use=opaque&(r-g>42)&(g-b>27)&(g>95)&(localx>45)&(localy<112)
    elif skin!='default':
        # Sage fabric only. Face, hair, cream apron, carrot and linework stay original.
        use=opaque&(g>75)&(g>r*.96)&(g>b*1.13)&(r-b>8)
    elif actor=='bigmouth':
        use=opaque&(r>180)&(g>135)&(b>115)
    else:
        use=np.zeros(a.shape,dtype=bool)
        for i in range(count):
            head=frame_poses[str(i)]['head']['position']
            hx,hy=head[0]+64,head[1]+64
            section=(xx>=i*cell)&(xx<(i+1)*cell)
            garment=((abs(localx-hx)<22)&(localy>hy+.73*(112-hy))&(localy<114)) if clip not in ['sleep_loop'] and not (clip=='sleep_start' and i==1) and not (clip=='wake' and i==0) else ((localx>hx+25)&(localx<hx+47)&(localy>hy+14)&(localy<114))
            use |= section&garment&opaque&(r>205)&(g>180)&(b>135)&(r-g<27)&(g-b<65)
    # Black RGB outside the region. Mask alpha is opaque: UV sampling uses red.
    coverage=use.astype(float)
    if actor=='bigmouth' and skin=='default':
        # The original animal has no garment seam. A soft rear-coat region avoids
        # drawing an artificial straight stripe across the cheek or eye.
        for i in range(count):
            hx=frame_poses[str(i)]['head']['position'][0]+64
            coverage[:,i*cell:(i+1)*cell] *= np.clip((localx[:,i*cell:(i+1)*cell]-hx-40)/7,0,1)
    mask=Image.fromarray((coverage*255).astype('uint8')).convert('RGB')
    return mask, [int((coverage[:,i*cell:(i+1)*cell]>0).sum()) for i in range(count)]

def sprite_resource(path, clips):
    lines=['[gd_resource type="SpriteFrames" format=3]']
    animations=[]
    for n,c in enumerate(clips): lines.append(f'[ext_resource type="Texture2D" path="{c["source"]}" id="t{n}"]')
    for n,c in enumerate(clips):
        size=c['cell'][0];refs=[]
        for i in range(c['frames']):
            key=f'f{n}_{i}'
            lines.append(f'[sub_resource type="AtlasTexture" id="{key}"]\natlas = ExtResource("t{n}")\nregion = Rect2({i*size}, 0, {size}, {size})\nfilter_clip = true')
            refs.append('{"duration":1.0,"texture":SubResource("'+key+'")}')
        animations.append('{"frames":['+','.join(refs)+'],"loop":'+str(c['loop']).lower()+',"name":&"'+c['name']+'","speed":'+str(float(c['fps']))+'}')
    lines.append('[resource]\nanimations = ['+',\n'.join(animations)+']')
    target=STAGE/path[6:];target.parent.mkdir(parents=True,exist_ok=True);target.write_text('\n\n'.join(lines)+'\n','utf8')

def main(install=False):
    config={'version':1,'ready':False,'frames':{},'poses':{},'masks':{},'items':items()}
    resources=[];coverage=[]
    for spec in contracts():
        actor,context=spec['actor'],spec['context']
        for skin in ['default',actor+'_garden']:
            key=actor+'/'+skin+'/'+context
            config['poses'][key]={};config['masks'][key]={}
            review=Image.new('RGB',(900,len(spec['clips'])*148),'#f5edda');draw=ImageDraw.Draw(review)
            ready_clips=[]
            for n,c in enumerate(spec['clips']):
                src=GAME/c['source'][6:] if skin=='default' else RESEARCH/'normalized'/actor/context/(c['name']+'.png')
                if not src.exists(): continue
                image=Image.open(src).convert('RGBA');cell=c['cell'][0]
                assert image.size==(cell*c['frames'],cell)
                poses={}
                for i in range(c['frames']):
                    poses[str(i)]=pose(actor,c['name'],i,image.crop((i*cell,0,(i+1)*cell,cell)))
                config['poses'][key][c['name']]=poses
                mask,counts=palette_mask(actor,skin,c['name'],image,poses,c['frames'])
                path=f'res://assets/garden_guard_s5_shop/masks/{actor}/{skin}/{context}/{c["name"]}.png'
                target=STAGE/path[6:];target.parent.mkdir(parents=True,exist_ok=True);mask.save(target)
                config['masks'][key][c['name']]=path
                coverage.append({'key':key,'clip':c['name'],'pixels':counts,'frames':c['frames']})
                source=c['source']
                if skin!='default':
                    source=f'res://assets/garden_guard_s5_shop/skins/{actor}/{context}/{c["name"]}.png'
                    target=STAGE/source[6:];target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,target)
                ready_clips.append(dict(c,source=source,source_alias='shop_'+actor+'_'+context+'_'+c['name']))
                draw.text((3,n*148+12),c['name'],fill='#493326')
                for i in range(c['frames']):
                    piece=image.crop((i*cell,0,(i+1)*cell,cell)).resize((128,128))
                    review.paste(piece,(100+i*132,n*148),piece)
                    point=poses[str(i)].get('head',{}).get('position')
                    if point:
                        x,y=100+i*132+point[0]+64,n*148+point[1]+64
                        draw.line((x-6,y,x+6,y),fill='#007b80',width=2)
                        draw.line((x,y-6,x,y+6),fill='#007b80',width=2)
                    draw.text((100+i*132,n*148+129),str(i),fill='#493326')
            review.save(RESEARCH/(actor+'_'+skin+'_'+context+'_anchors.png'))
            if skin!='default' and len(ready_clips)==len(spec['clips']):
                path=f'res://assets/animations/garden_guard/s5_shop/{actor}_{context}.tres'
                sprite_resource(path,ready_clips)
                config['frames'][key]=path
                resources.append({'id':'shop_'+actor+'_'+context,'context':context,'resource':path,'clips':ready_clips})
    write(RESEARCH/'visual_data_config.json',config)
    write(RESEARCH/'visual_data_resources.json',resources)
    write(RESEARCH/'mask_coverage.json',coverage)
    print('Staged pose and region-mask data:',sum(x['frames'] for x in coverage),'poses;',len(resources),'/6 skin resources.')
    if install:
        assert len(resources)==6 and sum(x['frames'] for x in coverage)==338
        assert len(coverage)==96 and all(min(x['pixels'])>0 for x in coverage)
        assert len(config['items'])==18 and not read(RESEARCH/'skin_pending.json')
        for path in STAGE.rglob('*'):
            if path.is_file():
                dest=GAME/path.relative_to(STAGE);dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(path,dest)
        config['ready']=True
        write(GAME/'data/s5_cosmetic_art.json',config)
        print('Installed reviewed shop artwork and explicit pose/mask data; frozen policies unchanged.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--install',action='store_true')
    main(parser.parse_args().install)
