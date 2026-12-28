from pathlib import Path
from PIL import Image, ImageDraw
from scipy import ndimage
import numpy as np, json, hashlib
root=Path('/workspace/scratch/e9b28fbad97a/fog_actions').resolve()
assert root == Path('/workspace/scratch/e9b28fbad97a/fog_actions')
atlas=root/'atlas'
atlas.mkdir(exist_ok=True)
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
forms={}
preview = Image.new('RGBA',(8*128,4*128),(244,238,221,255))
for j,(route,tier,orig,hit) in enumerate([('fog_corridor',1,[64,96],[64,79]),('fog_corridor',2,[64,96],[64,77]),('fog_runner',1,[38,93],[44,92]),('fog_runner',2,[32,93],[43,91])]):
    key=f'{route}_{tier}'
    p=root/f'{key}.png'
    tmp=root/f'{key}.png.part'
    assert tmp.exists() and not p.exists()
    source=Image.open(tmp).convert('RGBA')
    source.load()
    tmp.rename(p)
    w,h=source.size
    print(key, w,h,sha(p))
    cells=[]; bounds=[]; opaque_areas=[]
    for n in range(8):
        y,x=divmod(n,4)
        crop_box=(x*w//4,y*h//2,(x+1)*w//4,(y+1)*h//2)
        arr=np.array(source.crop(crop_box))
        a=arr[:,:,3]
        # Keep actual painted silhouette/drop components and original
        # semitransparency. Suppress transparent raster speckles beyond its edge.
        labels,n_labels=ndimage.label(a>10)
        counts=np.bincount(labels.ravel(),minlength=n_labels+1)
        counts[0]=0
        keep_ids=[k for k in range(1,len(counts)) if counts[k]>=60 and np.any(a[labels==k]>100)]
        painted=np.isin(labels, keep_ids)
        assert painted.sum()>12000
        keep=ndimage.binary_dilation(painted,iterations=2)
        arr[:,:,3]=np.where(keep,a,0)
        arr[~keep,:3]=0
        cleaned=Image.fromarray(arr,'RGBA')
        b=cleaned.getbbox(); assert b
        assert b[0]>=1 and b[1]>=1 and b[2]<=cleaned.width-1 and b[3]<=cleaned.height-1,(key,n,b,cleaned.size)
        cells.append(cleaned.crop(b))
        bounds.append([crop_box[0]+b[0],crop_box[1]+b[1],crop_box[0]+b[2],crop_box[1]+b[3]])
    # All eight poses use one scale within each independently painted form.
    # E1 max width 106px; E2 up to 116px. No axis stretch.
    maxw=max(f.width for f in cells);maxh=max(f.height for f in cells)
    scale=min((106 if tier==1 else 116)/maxw,104/maxh)
    frames=[]
    for i,f in enumerate(cells):
        f=f.resize((max(1,round(f.width*scale)),max(1,round(f.height*scale))),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(128,128))
        canvas.alpha_composite(f,(round(64-f.width/2),116-f.height))
        b=canvas.getbbox()
        assert b[0]>0 and b[1]>=0 and b[2]<128 and b[3]<=116,(key,i,b)
        frames.append(canvas)
        preview.alpha_composite(canvas,(i*128,j*128))
        opaque_areas.append(int((np.asarray(canvas)[:,:,3]>128).sum()))
    record={'actor':'fog','route':route,'tier':tier,'cell':[128,128],'foot':52,'foot_anchor':[64,116],'attack_origin':orig,'hit_anchor':hit,'source_id':key,'source_sha256':sha(p),'source_file':f'design/garden-guard/m12/art-sources/fog_actions/{key}.png','idle_opaque_pixels':opaque_areas[0],'idle_alpha_bounds':list(frames[0].getbbox()),'clips':{}}
    for clip,idx,fps,poses in [('idle',[0,1],4,['idle','breathe_blink']),('attack',[2,3,4,5],8,['anticipate','buildup','release','recover']),('death',[6,7],6,['defeat_recoil','fallen'])]:
        strip=Image.new('RGBA',(128*len(idx),128));origins=[]
        for k,i in enumerate(idx):
            strip.alpha_composite(frames[i],(k*128,0))
            origins.append({'source_id':key,'sha256':sha(p),'bounds':bounds[i],'scale_per_form':scale,'atlas_foot':[64,116]})
        target=atlas/f'{key}_{clip}.png'
        assert not target.exists()
        strip.save(target,optimize=True)
        record['clips'][clip]={'path':f'res://tests/m12_forms/{target.name}','frames':len(idx),'fps':fps,'sha256':sha(target),'authored_poses':poses,'source_frame_origins':origins}
        print(clip,strip.size,target.stat().st_size,opaque_areas)
    forms[f'{route}:{tier}']=record
(root/'fog_contribution.json').write_text(json.dumps({'schema':'m12.forms-contribution/1','generation_method':'built-in ImageGen real 8-pose action sheets, each clipped to original painted alpha, no invented pose','forms':forms},ensure_ascii=False,indent=2),encoding='utf8')
preview.save(root/'fog_contact.png',optimize=True)

