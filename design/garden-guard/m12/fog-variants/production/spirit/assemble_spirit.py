"""M12 spirit C approved identities. Rebuild only its V2 strips/metadata; no Godot."""
import csv, hashlib, json, shutil
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
HERE=Path(__file__).resolve().parent
APP=HERE.parents[1]
ROOT=HERE.parents[5]
GAME=ROOT/'game'
M12=ROOT/'design/garden-guard/m12'
OUT=GAME/'tests/m12_forms_v2'
assert APP==M12/'fog-variants' and (ROOT/'AGENTS.md').is_file()
OUT.mkdir(exist_ok=True);(OUT/'contrib').mkdir(exist_ok=True)
old=json.loads((GAME/'tests/m12_forms/manifest.json').read_text(encoding='utf-8-sig'))['forms']
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def rel(p):return p.relative_to(ROOT).as_posix()
def uri(p):return 'res://'+p.relative_to(GAME).as_posix()
def sha_rgba(im):return hashlib.sha256(im.convert('RGBA').tobytes()).hexdigest()
def write_json(p,obj):p.write_text(json.dumps(obj,ensure_ascii=False,indent=2,sort_keys=True)+'\n',encoding='utf-8')
def edge_alpha(im):
    v=np.array(im.convert('RGBA'))
    a=v[:,:,3]
    if np.percentile(a,25)<180: return im.convert('RGBA'),'original alpha'
    # Clear only near-neutral paper contiguous with the sheet margin (not gold, skin or cream clouds).
    rgb=v[:,:,:3].astype('int16')
    ach=(rgb.min(2)>188)&((rgb.max(2)-rgb.min(2))<28)
    mask=Image.fromarray((ach*255).astype('uint8')).copy()
    for pos in [(0,0),(mask.width-1,0),(0,mask.height-1),(mask.width-1,mask.height-1)]:
        if mask.getpixel(pos)==255:ImageDraw.floodfill(mask,pos,127)
    bg=np.array(mask)==127
    if bg.mean()<.15: raise ValueError('paper mask implausible')
    v[:,:,3]=np.where(bg,0,255)
    return Image.fromarray(v),'edge-connected light paper'
def connected(src,row,col):
    # The release breath may cross grid boundaries. Find the character as a full connected silhouette,
    # not by chopping at a guessed column. Keep antialiased edges via a two-pixel neighborhood.
    w,h=src.size
    x0=max(0,round((col-.28)*w/4));x1=min(w,round((col+1.28)*w/4))
    y0=round(row*h/2);y1=round((row+1)*h/2)
    roi=src.crop((x0,y0,x1,y1));a=roi.getchannel('A')
    mask=a.point(lambda v:255 if v>=44 else 0)
    cx=round((col+.5)*w/4)-x0;cy=round(.49*roi.height)
    if mask.getpixel((cx,cy))!=255:
        grid=np.array(mask);yy,xx=np.nonzero(grid)
        i=int(np.argmin((xx-cx)**2+(yy-cy)**2));cx,cy=int(xx[i]),int(yy[i])
    ImageDraw.floodfill(mask,(cx,cy),127)
    own=mask.point(lambda v:255 if v==127 else 0)
    bb=own.getbbox()
    assert bb and bb[2]-bb[0]>w/4*.45
    # Keep all touching strokes. Detached incidental specks are not part of a sprite.
    keep=np.array(own.filter(ImageFilter.MaxFilter(7)),dtype='uint8')>0
    opaque=np.array(a)
    roi.putalpha(Image.fromarray(np.where(keep,opaque,0).astype('uint8')))
    box=roi.getchannel('A').getbbox()
    x,y,ex,ey=box
    return roi.crop(box),(x+x0,y+y0,ex+x0,ey+y0)
NAMES=['fog_corridor_1','fog_corridor_2','fog_runner_1','fog_runner_2']
NN={'fog_corridor':'云中雨龙','fog_runner':'御风白虎'}
definitions={
 'idle':([(-1,'approved-rest'),(1,'breath-eye-curl'),(0,'soft-release')],3),
 'attack':([(0,'prepare'),(2,'draw-in'),(3,'cast-release-left'),(4,'follow-through')],8),
 'hurt':([(5,'checked-recoil'),(4,'regain-posture')],9),
 'death':([(5,'lose-balance'),(6,'turn-and-fall'),(7,'settled-down')],6),
}
forms={};sheet=Image.new('RGB',(1164,588),(241,235,220));draw=ImageDraw.Draw(sheet)
for j,n in enumerate(NAMES):
    route,t=n.rsplit('_',1);tier=int(t); key=f'{route}:{tier}'
    approved=APP/'portraits'/('spirit_'+n+'.png');spr=APP/'sprites'/('spirit_'+n+'.png')
    design=APP/'originals/spirit.png';srcp=HERE/(n+'.png');normal=Image.open(spr).convert('RGBA')
    assert normal.size==(128,128)
    rp=OUT/(n+'_portrait.png')
    if not rp.exists() or sha(rp)!=sha(approved):shutil.copyfile(approved,rp)
    source_open=Image.open(srcp);src,matte=edge_alpha(source_open)
    poses=[]; boxes=[]
    for i in range(8):
        img,bb=connected(src,i//4,i%4);poses.append(img);boxes.append(bb)
    neutral=poses[0];refbb=normal.getchannel('A').point(lambda v:255 if v>=16 else 0).getbbox()
    scale=min((refbb[2]-refbb[0])/neutral.width,(refbb[3]-refbb[1])/neutral.height,
              124/neutral.width,112/neutral.height)
    frames=[]; rec=[]
    for i,im in enumerate(poses):
        pose_scale=min(scale,124/im.width,112/im.height)
        ww,hh=[max(1,round(q*pose_scale)) for q in im.size]
        obj=im.resize((ww,hh),Image.Resampling.LANCZOS)
        anchor_y=(0,0,0,-2,0,-2,0,1)[i]
        x=(128-ww)//2
        y=116-hh+anchor_y
        assert 0<=x<=128-ww and 0<=y<=128-hh
        can=Image.new('RGBA',(128,128));can.alpha_composite(obj,(x,y))
        frames.append(can);rec.append({'source_id':n,'sha256':sha(srcp),'bounds':list(boxes[i]),'source_crop_rgba_sha256':sha_rgba(im),'base_scale':scale,'scale_per_form':pose_scale,'frame_sha256':sha_rgba(can),'placement':[x,y,ww,hh],'atlas_foot':[64,116]})
    ar=np.array(normal.getchannel('A'))
    ry,rx=np.nonzero(ar>=128)
    # Source is front-on at rest; every release faces left.
    s={k:v for k,v in old[key].items() if k not in ['clips','source_file','source_id','source_sha256','source_size','idle_alpha_bounds','idle_opaque_pixels']}
    s.update({'name':NN[route],'native_right':False,'source_id':n,'source_file':srcp.relative_to(M12).as_posix(),'source_sha256':sha(srcp),'source_size':list(src.size),'source_matte':matte,
              'approved_original':rel(design),'approved_original_sha256':sha(design),'approved_portrait':rel(approved),'approved_portrait_sha256':sha(approved),'approved_sprite':rel(spr),'approved_sprite_sha256':sha(spr),'portrait_texture':uri(rp),'portrait_texture_sha256':sha(rp),'foot_anchor':[64,116],'foot':52,'idle_alpha_bounds':[int(rx.min()),int(ry.min()),int(rx.max()+1),int(ry.max()+1)],'idle_opaque_pixels':int((ar>=128).sum()),'clips':{}})
    for name,(keys,fps) in definitions.items():
        strip=Image.new('RGBA',(128*len(keys),128))
        metadata=[]
        for k,(idx,label) in enumerate(keys):
            frame=normal if idx==-1 else frames[idx];strip.paste(frame,(k*128,0));metadata.append(rec[idx] if idx!=-1 else {'source_id':'spirit_'+n,'sha256':sha(spr),'bounds':[0,0,128,128],'source_crop_rgba_sha256':sha_rgba(normal),'frame_sha256':sha_rgba(normal),'scale_per_form':1.0,'atlas_foot':[64,116]})
        path=OUT/f'{n}_{name}.png';strip.save(path,optimize=True)
        assert Image.open(path).size==(128*len(keys),128)
        assert all(0<np.count_nonzero(np.array(strip.crop((k*128,0,(k+1)*128,128)))[:,:,3])<128**2 for k in range(len(keys)))
        s['clips'][name]={'fps':fps,'frames':len(keys),'native_right':False,'path':uri(path),'sha256':sha(path),'source_frame_origins':metadata,'authored_poses':[label for idx,label in keys]}
    assert sha_rgba(Image.open(OUT/f'{n}_idle.png').crop((0,0,128,128)))==sha_rgba(normal)
    forms[key]=s
    row=j*146
    for k,frame in enumerate([normal]+frames):
        sheet.paste(frame,(k*128+6,row+15),frame)
    draw.text((7,row+1),n+'  |  approved / neutral / breath / windup / release / follow / hurt / fall / down',fill=(53,44,36))
    print(n,matte,scale,'approved',refbb,'source',boxes,flush=True)
js={'version':'m12-v2-spirit-c','forms':forms}
write_json(OUT/'contrib/spirit.json',js);write_json(HERE/'spirit_contribution.json',js)
sheet.save(HERE/'spirit_contact.png',optimize=True)
