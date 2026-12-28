from pathlib import Path
import hashlib,json,zipfile,shutil
from PIL import Image, ImageFilter, ImageDraw
import numpy as np
from scipy import ndimage
base=Path(__file__).resolve().parent
names=['mushroom_burst_1','mushroom_burst_2','mushroom_mat_1','mushroom_mat_2']
target=[(76,104),(108,108),(76,97),(118,105)]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def rawsha(im): return hashlib.sha256(im.tobytes()).hexdigest()
def bbox(m):
 y,x=np.nonzero(m)
 return (int(x.min()),int(y.min()),int(x.max())+1,int(y.max())+1)
def sel_frames(n,wanted,out):
 p=base/(n+'.png'); A=np.array(Image.open(p).convert('RGBA')); H,W=A.shape[:2]
 a=A[:,:,3]; mask=a>=140
 labs,count=ndimage.label(mask,structure=np.ones((3,3)))
 sizes=np.bincount(labs.ravel()); ids=np.argsort(sizes[1:])[-9:]+1
 records=[(idx,bbox(labs==idx)) for idx in ids]
 records.sort(key=lambda t:(t[1][1]+t[1][3])/2)
 rows=[sorted(records[r:r+3],key=lambda t:t[1][0]+t[1][2]) for r in [0,3,6]]
 selected=[t for row in rows for t in row]
 print(n,(W,H),'components',[(s,int(sizes[idx])) for idx,s in selected])
 width=max(b[2]-b[0] for _,b in selected)
 if np.min(sizes[ids])<13500: raise ValueError(('body missing',n))
 # One uniform scale for all standing, hurt and prone drawings; size derived from the approved neutral silhouette.
 b0=selected[0][1]; scale=min(wanted[1]/(b0[3]-b0[1]),119/width)
 checked=[]
 for i,(idx,b) in enumerate(selected):
  x0,y0,x1,y1=b; pad=9; l=max(0,x0-pad);t=max(0,y0-pad);r=min(W,x1+pad);bt=min(H,y1+pad)
  body=(labs[t:bt,l:r]==idx)
  # Only the actual figure and its antialias halo; loose motion pictograms and the already-detached projectile must not be baked into the guardian.
  dist=ndimage.distance_transform_edt(~body)
  pix=A[t:bt,l:r].copy()
  pix[dist>5]=0
  pix[pix[:,:,3]<7]=0
  im=Image.fromarray(pix)
  # A falling actor must get shorter; never separately fit every pose to its cell.
  rw=max(1,round(im.width*scale));rh=max(1,round(im.height*scale))
  small=im.convert('RGBa').resize((rw,rh),Image.Resampling.LANCZOS).convert('RGBA')
  # Keep a sole-based pivot relative to the source neutral form, independent of raised hands and cape length.
  yy,xx=np.nonzero(body[max(0,y1-t-18):y1-t,:])
  fx=float(np.median(xx)+l)
  if i==0: shift=(fx-(x0+x1)/2)*scale
  # The standing source neutral bounding midpoint maps to 64, retaining its own natural asymmetry.
  ax=round(64+shift-(fx-l)*scale)
  sb=small.getchannel('A').point(lambda alpha: 255 if alpha>=8 else 0).getbbox()
  ax=max(2-sb[0],min(126-sb[2],ax));ay=116-sb[3]
  frame=Image.new('RGBA',(128,128))
  frame.alpha_composite(small,(ax,ay))
  ar=np.array(frame);ar[ar[:,:,3]<6]=0;frame=Image.fromarray(ar)
  b2=frame.getchannel('A').getbbox();assert b2 and min(b2[:2])>0 and b2[2]<128 and b2[3]<128,(n,i,b2)
  frame.save(out/(n+'-pose-'+str(i+1)+'.png'))
  checked.append(dict(source_sha256=sha(p),source_frame=i+1,source_core_bbox=list(b),source_crop=[l,t,r,bt],source_foot=[fx,float(y1)],frame_bbox=list(b2),scale=scale,frame_sha256=rawsha(frame),crop_to_frame=[ax,ay,rw,rh],component_alpha=140,alpha_halo=5))
 # Left-reaching cast centre, derived from the release drawing's projected hand/seed/staff tip; no projectile or damage produced by animation itself.
 a=checked[4];l,t,r,b=a['source_crop']; bb=a['source_core_bbox']; dx,dy,rw,rh=a['crop_to_frame']; rx,ry=(0.07,0.63) if n.startswith('mushroom_mat') else (0.065,0.62)
 source_hand=(bb[0]+rx*(bb[2]-bb[0]),bb[1]+ry*(bb[3]-bb[1])); attack=[round(dx+(source_hand[0]-l)*rw/(r-l)),round(dy+(source_hand[1]-t)*rh/(b-t))]
 meta=dict(source_sha256=sha(p),source_size=[W,H],source_file=n+'.png',source_method='Four separately reference-conditioned body-animation sheets generated from the project-approved transparent mushroom portraits. Only selection, antialias edge cleaning and proportional registration; no source or runtime image redrawing by the registration code.',poses=checked,attack_origin=attack)
 (out/(n+'-poses.json')).write_text(json.dumps(meta,ensure_ascii=False,indent=2),'utf8')
if __name__=='__main__':
 out=base/'registered';out.mkdir(exist_ok=True)
 for i,n in enumerate(names):sel_frames(n,target[i],out)

