"""Extract new keyed corgi poses; leave approved artwork unchanged.
Run from the repo root using Python with Pillow installed. No Godot required.
"""
from pathlib import Path
import hashlib, json, shutil
from PIL import Image, ImageDraw, ImageFilter

design=Path("design/garden-guard/m12")
prod=design/"evolution-v2/production/corgi"
ref=design/"evolution-v2"
data=Path("game/tests/m12_forms_v2")
legacy=json.loads(Path("game/tests/m12_forms/manifest.json").read_text("utf-8"))
ids=["bigmouth_bump_1","bigmouth_bump_2","bigmouth_cover_1","bigmouth_cover_2"]
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
th=lambda im, t=12: im.point(lambda v: 255 if v>=t else 0)
def rsrc(p): return "res://"+p.relative_to("game").as_posix()
def dump(p,x): p.write_text(json.dumps(x,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
def formkey(ident): return ident[:-2]+":"+ident[-1]

def find_shapes(im):
    # Connected islands instead of fixed cell cuts: a few lunge silhouettes cross a tile boundary.
    a=im.getchannel("A"); W,H=im.size
    mini=th(a.resize(((W+3)//4,(H+3)//4),Image.Resampling.BOX),60)
    mask=mini.copy()
    shapes=[]
    for y in range(mask.height):
        for x in range(mask.width):
            if mask.getpixel((x,y))!=255: continue
            ImageDraw.floodfill(mask,(x,y),128)
            island=mask.point(lambda n: 255 if n==128 else 0)
            n=island.histogram()[255]
            box=island.getbbox()
            mask.paste(0,mask=island)
            if n<200 or box is None: continue
            # Expand only the matte; preserve original RGB and alpha including antialiased outlines.
            l,t,r,b=box
            broad=island.filter(ImageFilter.MaxFilter(5)).resize(im.size,Image.Resampling.NEAREST)
            alpha=Image.composite(a,Image.new("L",a.size,0),broad)
            bb=th(alpha,10).getbbox()
            if bb is None: continue
            l,t,r,b=bb
            bb=(max(0,l-2),max(0,t-2),min(W,r+2),min(H,b+2))
            rgba=im.crop(bb); rgba.putalpha(alpha.crop(bb))
            row=min(2,int(((bb[1]+bb[3])/2)/H*3))
            shapes.append((row,(bb[0]+bb[2])/2,list(bb),rgba))
    shapes.sort(key=lambda z:(z[0],z[1]))
    assert len(shapes)==12 and [x[0] for x in shapes]==[0]*4+[1]*4+[2]*4, [(z[0],z[2]) for z in shapes]
    return shapes

# Key 12 denotes the supplied pixel-approved idle, deliberately not a newly drawn standing pose.
clips={
"idle":([12,1,12],[10,1.1,2],8),
"attack":([2,3,11,12],[.55,1,.50,1.15],10),
"hurt":([8,9,12],[.67,.62,1.01],10),
"death":([8,9,10],[.65,1,3.5],9),
"m12_bite":([12,2,3,11,12],[.35,.65,1,.55,1.6],13),
"m12_paw":([12,4,5,4,12],[.36,.63,1.05,.45,1.67],13),
"m12_bump":([12,6,7,6,11,12],[.6,1,.95,.45,.46,1.24],12),
"recover":([10,11,12],[.5,1.4,1],8),
}
native_labels=["standing","blink","open-jaw anticipation","bite release","forepaw lift","paw strike","brace","shoulder rush","impact","buckled knees","down","push up"]
staged_names=["反撞护田·一进","反撞护田·二进","替身护卫·一进","替身护卫·二进"]
data.mkdir(parents=True,exist_ok=True)
(data/"contrib").mkdir(exist_ok=True)
forms={}
contact=Image.new("RGB",(13*128,4*(128+25)+30),(244,234,211))
cd=ImageDraw.Draw(contact)
for col,l in enumerate(["APPROVED","standing","blink","bite prep","bite","paw prep","paw","brace","bump","hurt","stumble","down","recover"]):
    cd.text((col*128+8,8),l,fill=(64,51,42))
for row,ident in enumerate(ids):
    key=formkey(ident); orig=ref/"originals/corgi.png"; portrait=ref/"portraits"/(ident+".png"); sprite=ref/"sprites"/(ident+".png")
    source=prod/(ident+"_m12v2_actions.png")
    im=Image.open(source).convert("RGBA"); approved=Image.open(sprite).convert("RGBA")
    assert approved.size==(128,128)
    figures=find_shapes(im)
    l,t,r,b=th(approved.getchannel("A"),12).getbbox()
    # One fixed projection scale per character; no fitting short/fallen poses to upright height.
    norm=min((r-l)/figures[0][3].width,(b-t)/figures[0][3].height,119/max(f[3].width for f in figures),112/max(f[3].height for f in figures))
    foot_y=b; target_x=(l+r)/2
    positions=[]; frames=[]
    for i,(_,_,crop,fig) in enumerate(figures):
        w=max(1,round(fig.width*norm));h=max(1,round(fig.height*norm))
        # Foot anchor fixed throughout. Contact is animated by actual key drawings, not runtime offsets.
        x=max(2,min(126-w,round(target_x-w*.5))); y=foot_y-h
        assert 1<=y and y+h<=127 and x+w<=127,(ident,i,x,y,w,h)
        frame=Image.new("RGBA",(128,128))
        frame.alpha_composite(fig.resize((w,h),Image.Resampling.LANCZOS),(x,y))
        positions.append([x,y,w,h]);frames.append(frame)
    frames.append(approved)
    dest_port=data/(ident+"_portrait.png")
    shutil.copyfile(portrait,dest_port)
    form=dict(legacy["forms"][key])
    form.update({"name":staged_names[row],"source_file":source.relative_to(design).as_posix(),
    "source_sha256":sha(source),"source_size":list(im.size),"approved_original":orig.as_posix(),
    "approved_original_sha256":sha(orig),"approved_portrait":portrait.as_posix(),"approved_portrait_sha256":sha(portrait),
    "approved_sprite":sprite.as_posix(),"approved_sprite_sha256":sha(sprite),"portrait_texture":rsrc(dest_port),
    "portrait_sha256":sha(dest_port),"portrait_texture_sha256":sha(dest_port),"native_right":False,"foot_anchor":[64,116],
    "idle_alpha_bounds":[l,t,r,b],"idle_opaque_pixels":th(approved.getchannel("A"),128).histogram()[255],
    "pose_labels":native_labels,"pose_destination_boxes":positions,"clips":{}})
    for k,(seq,holds,fps) in clips.items():
        sheet=Image.new("RGBA",(128*len(seq),128))
        for j,index in enumerate(seq):sheet.paste(frames[index],(128*j,0))
        out=data/(ident+"_"+k+".png");sheet.save(out,optimize=True)
        form["clips"][k]={"path":rsrc(out),"frames":len(seq),"fps":fps,"durations":holds,"native_right":False,
        "sha256":sha(out),"source_sha256":sha(source),"source_keyframes":seq,
        "source_crops":[figures[n][2] if n<12 else [0,0,128,128] for n in seq],
        "source_frames":[{"file":source.as_posix(),"sha256":sha(source),"frame":n,"crop":figures[n][2]} if n<12 else {"file":sprite.as_posix(),"sha256":sha(sprite),"frame":0,"crop":[0,0,128,128]} for n in seq]}
    assert Image.open(data/(ident+"_idle.png")).crop((0,0,128,128)).tobytes()==approved.tobytes()
    assert Image.open(data/(ident+"_recover.png")).crop((256,0,384,128)).tobytes()==approved.tobytes()
    assert sha(portrait)==sha(dest_port)
    forms[key]=form
    y=30+row*153;cd.text((8,y),ident+" | left facing | native 128px",fill=(60,47,31))
    for col,f in enumerate([approved]+frames[:12]):
        contact.paste(f,(col*128,y+19),f)
    print(ident,im.size,len(figures),"poses",len(form["clips"]),"clips")
contact.save(prod/"M12-V2-corgi-pose-contact.png",optimize=True)
dump(data/"contrib/corgi.json",{"version":"m12-corgi-v2","forms":forms})
print("Verified approved idle and recovery pixels, exact portraits, all 32 clips. Offline only.")

