"""M21: reproducible per-frame tube lighting from the authorized M18 source, not regeneration.
Requires Pillow and numpy (offline developer tools only). --write writes an independent
delta; default independently rebuilds and compares every pixel to the installed revision.
The store titles/accent chips are not used to infer membership or actual body hue.
"""
from __future__ import annotations
from pathlib import Path
import argparse, hashlib, json
from PIL import Image, ImageFilter, ImageDraw
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'game/assets/garden_guard_m18_shop'
DST=ROOT/'game/assets/garden_guard_m21/neon'
DOC=ROOT/'design/garden-guard/m21'
# Hue sampled from the actual drawn default strokes, not a translated SKU title.
COLOR={
 'm18_skin_corgi_stickdog':'37ffd2', 'm18_skin_chicken_stick':'ffb728',
 'm18_skin_cat_neon':'ff8525', 'm18_skin_healer_neon':'23fa98',
 'm18_skin_fog_neon':'ad83ff', 'm18_skin_mushroom_neon':'ff4f65',
 'm18_skin_bell_neon':'ffbf19','m18_skin_chicken_neon':'ffb81f',
 'm18_skin_longneck_neon':'12f4e5',
 'm18_plot_neon':'91ef25','m18_cart_neon':'ff8924','m18_basket_neon':'ffc426',
 'm18_seed_neon':'5aedad','m18_wing_tube':'32efc2','m18_comp_copy':'32ef93',
}
SEED={'daikon':'ff9832','leafy':'69ed63','edamame':'67ddcc'}
def sha(b):return hashlib.sha256(b).hexdigest()
def rgb(s):return np.array(tuple(bytes.fromhex(s)),np.float32)/255
def sat(x): return np.clip(x,0.,1.)
def smooth(x): x=sat(x); return x*x*(3.-2.*x)
def expand(a,r,op=np.maximum):
 # separable square extrema, per cell; bevel by a subpixel-width Gaussian.
 if r<1:return a
 for ax in (0,1):
  pad=[(0,0),(0,0)]; pad[ax]=(r,r); p=np.pad(a,pad,mode='constant')
  out=a.copy()
  for k in list(range(r))+list(range(r+1,2*r+1)):
   off=[slice(None)]*2;off[ax]=slice(k,k+a.shape[ax]);op(out,p[tuple(off)],out=out)
  a=out
 return a
def blur(a,r):
 return np.asarray(Image.fromarray((sat(a)*255+.5).astype('uint8')).filter(ImageFilter.GaussianBlur(r)),dtype='float32')/255
def tube(im,hx,legacy=False):
 original=np.asarray(im.convert('RGBA'),dtype='float32')/255.
 body=original[:,:,:3]; a=original[:,:,3]
 hue=rgb(hx)
 # Fit by hue direction, detecting the luminous line through coloured matte and AA
 # without converting eye ink, hair, floor shadows, or unrelated evolution badges.
 chroma=body-body.min(axis=2,keepdims=True)
 saturation=chroma.max(axis=2)
 ref=hue-hue.min()
 radiance=(chroma*ref).sum(axis=2)/(np.sqrt((chroma**2).sum(axis=2))*np.linalg.norm(ref)+1e-6)
 conf=smooth((radiance-(.68 if legacy else .73))/.23)*smooth((saturation-.055)/.25)
 if legacy: conf*=smooth((body.max(2)-.23)/.36)
 mask=smooth((a-.27)/.52)*conf
 u=1.*min(im.size)/128.
 # Keep the existing white filament contiguous with its surrounding painted glass.
 white_near=smooth((body.min(2)-.68)/.24)*expand(mask,max(1,round(u*1.2)))*a
 mask=np.maximum(mask,white_near)
 if mask.max()<.30: return im
 # Distance across the tube: interior erosion supplies a near-white core on fine
 # strokes; thick opaque painted regions retain their original face/volume instead.
 first=expand(mask,max(1,round(u*.68)),np.minimum)
 ink=expand(mask,max(1,round(u*.67)))
 edge=blur(expand(ink,max(1,round(u*.65))),max(.32,u*.23))
 local=blur(mask,max(.9,u*1.1))
 broad=blur(ink,max(1.3,u*3.3))
 near=blur(ink,max(.5,u*.87))
 halo=sat(.20*broad+.99*np.power(broad,.77)+.23*near)
 # Preserve broad coloured fills and foreign details; do not silhouette a pose.
 thick=expand(mask,max(2,round(2.3*u)),np.minimum)
 tube_weight=sat(ink-0.80*thick)
 core=sat(.82*first*(1.-thick)+.97*white_near)
 if legacy:
  core*=.35+.65*smooth((body.max(2)-.70)/.24)
  tube_weight*=.70+.30*(1.-thick)
 under_rgb=hue*.89+.06
 # straight-alpha compositing in premultiplied space (no fringe discolouration)
 accum=np.zeros_like(body);alpha=np.zeros_like(a)
 def over(col,opacity):
  nonlocal accum,alpha
  v=sat(opacity); accum=accum*(1.-v[:,:,None])+col*v[:,:,None]; alpha=alpha*(1.-v)+v
 over(under_rgb,halo)
 over(.045+.19*hue,edge*(.86 if not legacy else .66))
 over(hue,tube_weight)
 over(body,a)                 # the original details and gestures remain present
 # Bring the saturated glass back to the original line, not over white eye highlights.
 white=smooth((body.min(2)-.74)/.18)
 over(hue,mask*(1.-.70*thick)*(1.-white*.86)*.76)
 over(.85+.15*hue,core*.94)
 new=np.concatenate([accum/np.maximum(alpha[:,:,None],1e-8),alpha[:,:,None]],2)
 return Image.fromarray(np.uint8(sat(new)*255.+.5))
def records():
 for sku,hx in COLOR.items():
  category='skins' if sku.startswith('m18_skin_') else ('icons' if sku in ('m18_wing_tube','m18_comp_copy') else 'scenes')
  dd=SRC/category
  for f in sorted((dd/sku).glob('*.png')) if category!='icons' else [dd/(sku+'.png')]:
   # Preserve each crop's actual colour. Damage states retain the original warning ink.
   yield f,sku,SEED.get(f.stem,hx) if sku=='m18_seed_neon' else hx
def generate(f,sku,hue):
 im=Image.open(f).convert('RGBA')
 n=4 if sku.startswith('m18_skin_') and f.stem!='thumb' else 1
 assert im.width%n==im.height%n==0
 out=Image.new('RGBA',im.size)
 for r in range(n):
  for c in range(n):
   w,h=im.width//n,im.height//n;box=(c*w,r*h,(c+1)*w,(r+1)*h)
   out.paste(tube(im.crop(box),hue,sku in ['m18_skin_corgi_stickdog','m18_skin_chicken_stick']),(c*w,r*h))
 return out
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--write',action='store_true');opt=ap.parse_args()
 rows=[];sheet=Image.new('RGB',(660,9*114),'#272b33');d=ImageDraw.Draw(sheet);row=-1;prev=None;columns={}
 for f,sku,hue in records():
  rel=f.relative_to(SRC);target=DST/rel;im=generate(f,sku,hue)
  if opt.write:
   target.parent.mkdir(parents=True,exist_ok=True);im.save(target,compress_level=7)
  if not target.exists() or not np.array_equal(np.asarray(im),np.asarray(Image.open(target).convert('RGBA'))):raise RuntimeError('M21 derivative mismatch '+str(rel))
  assert not np.array_equal(np.asarray(im),np.asarray(Image.open(f).convert('RGBA'))),str(rel)
  rows.append(dict(sku=sku,original=f.relative_to(ROOT).as_posix(),original_sha256=sha(f.read_bytes()),path=target.relative_to(ROOT).as_posix(),sha256=sha(target.read_bytes()),size=list(im.size),tube='#'+hue))
  if sku.startswith('m18_skin_') and (f.name=='battle.png' or f.name.startswith('evo_')):
   if sku!=prev:row+=1;prev=sku;columns[sku]=0
   x=columns[sku]*127;y=row*114;columns[sku]+=1;tile=im.crop((0,0,im.width//4,im.height//4));tile=tile.resize((100,100),Image.Resampling.LANCZOS);sheet.paste(tile,(x+13,y),tile);d.text((x+2,y+99),(sku[9:] if f.name=='battle.png' else f.stem[4:])[:18],fill='white')
 table={'schema':'m21-stick-neon-bake/1','mode':'per-frame-source-projection','assets':rows}
 manifest=DOC/'neon-assets-v1.json'
 if opt.write:
  manifest.write_text(json.dumps(table,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');folder=DOC/'evidence'/'neon';folder.mkdir(parents=True,exist_ok=True);sheet.save(folder/'all-45-battle-forms.png')
 else:assert json.loads(manifest.read_text(encoding='utf-8'))==table
 print(len(rows),'reproducible PNGs;',len(columns),'eligible skin SKUs;',sum(columns.values()),'actual battle forms.')
if __name__=='__main__':main()
