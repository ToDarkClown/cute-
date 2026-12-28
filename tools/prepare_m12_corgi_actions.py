from pathlib import Path as P
import hashlib,json
from PIL import Image,ImageDraw,ImageFont
import numpy as np
from scipy.ndimage import label,binary_dilation
from collections import Counter
ROOT=P(__file__).resolve().parent
OUT=ROOT/'m12-ready'/'game'/'tests'/'m12_forms'
DOC=ROOT/'m12-ready'/'design'/'garden-guard'/'m12'
SOURCES=DOC/'art-sources'/'corgi_actions'
h=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def cut_cell(im,row,col):
 w,h=im.size
 box=(round(w*col/4),round(h*row/3),round(w*(col+1)/4),round(h*(row+1)/3))
 src=im.crop(box).convert('RGBA'); ar=np.array(src); a=ar[:,:,3]; core=a>90
 labs,n=label(core);counts=np.bincount(labs.ravel());counts[0]=0
 if counts.max()<500:raise ValueError(f'no distinct actor {row}/{col}')
 principal=labs==int(counts.argmax()); mask=binary_dilation(principal,iterations=5)
 # The author included no separate projectiles; remove disconnected alpha dust,
 # without eroding or changing the color of the connected ink contour.
 a[~mask]=0;a[a<10]=0;ar[:,:,:3][a==0]=0
 obj=Image.fromarray(ar);bb=obj.getchannel('A').getbbox()
 if bb is None:raise ValueError('empty')
 return obj.crop(bb),[box[0]+bb[0],box[1]+bb[1],box[0]+bb[2],box[1]+bb[3]]
def build():
 OUT.mkdir(parents=True,exist_ok=True);SOURCES.mkdir(parents=True,exist_ok=True)
 forms={}
 gamepose={'idle':([0,1],8,[10,1]),'attack':([2,3,0],10,[.65,1.05,1.5]), 'm12_bite':([0,2,3,0],13,[.4,.8,1.1,1.86]),'m12_paw':([0,4,5,0],13,[.4,.8,1.1,1.86]),'m12_bump':([0,6,7,6,0],12,[.6,1.1,1.15,.55,1.3]),'hurt':([8,0],10,[.7,1.6]),'death':([8,9,10],9,[.6,1,3.5]),'recover':([10,11,0],8,[.5,1.4,1.0])}
 evidence=[]
 for name in ['bump1','bump2','guard1','guard2']:
  path=ROOT/('corgi_action_'+name+'.png')
  ids='bigmouth_'+('bump' if name.startswith('bump') else 'cover')
  stage=int(name[-1]);key=ids+':'+str(stage);slug=ids+'_'+str(stage)
  master=Image.open(path);original_size=list(master.size); frames0=[cut_cell(master,i//4,i%4) for i in range(12)]
  # Locked scale per action set; no pose is individually inflated or squeezed.
  im0=frames0[0][0]
  scale=min(99/im0.width,100/im0.height,min(119/f.width for f,_ in frames0),min(104/f.height for f,_ in frames0))
  cells=[]
  for i,(f,b) in enumerate(frames0):
   size=tuple(max(1,round(x*scale)) for x in f.size);q=f.resize(size,Image.Resampling.LANCZOS)
   dx=0 if i not in (3,5,7) else (-2 if i==3 else -3)
   dy= -6 if name.startswith('bump') and i==7 else 0
   cell=Image.new('RGBA',(128,128));cell.alpha_composite(q,((128-q.width)//2+dx,116-q.height+dy));cells.append(cell)
  aliases={};sha=h(path);evidence.append((slug,cells)); base=cells[0].getchannel('A')
  for pose,(ii,fps,durations) in gamepose.items():
   strip=Image.new('RGBA',(128*len(ii),128))
   for j,idx in enumerate(ii):strip.paste(cells[idx],(128*j,0))
   fn=slug+'_'+pose+'.png';dest=OUT/fn;strip.save(dest,optimize=True)
   aliases[pose]={'path':'res://tests/m12_forms/'+fn,'frames':len(ii),'fps':fps,'durations':durations,'sha256':h(dest),'source_keyframes':ii,'source_sha256':sha,'source_crops':[frames0[idx][1] for idx in ii]}
  def anchor_guess(tx,ty):
   yy,xx=np.where(np.array(base)>180);ii=int(np.argmin((xx-tx)**2+(yy-ty)**2));return [int(xx[ii]),int(yy[ii])]
  forms[key]={'cell':[128,128],'foot':52,'foot_anchor':[64,116],'attack_origin':anchor_guess(32,87),'hit_anchor':anchor_guess(57,78),'idle_opaque_pixels':sum(base.histogram()[128:]),'idle_alpha_bounds':list(base.point(lambda v:255 if v>=20 else 0).getbbox()),'actor':'bigmouth','route':ids,'tier':stage,'source_size':original_size,'source_sha256':sha,'source_file':'art-sources/corgi_actions/'+path.name,'clips':aliases}
  dst=SOURCES/path.name
  if path.resolve()!=dst.resolve():dst.write_bytes(path.read_bytes())
 (SOURCES/'corgi_contribution.json').write_text(json.dumps({'forms':forms},indent=2),encoding='utf-8')
 sheet=Image.new('RGB',(12*142,4*154),(239,235,222))
 for r,(slug,cells) in enumerate(evidence):
  for j,c in enumerate(cells):sheet.paste(c,(j*142+7,r*154+18),c)
  ImageDraw.Draw(sheet).text((4,r*154+3),slug,fill=(58,62,66))
 sheet.save(DOC/'M12-corgi-original-action-contact.png')
 print('CORGI ASSETS',len(forms),sum(len(s['clips']) for s in forms.values()))
if __name__=='__main__':
 import argparse
 a=argparse.ArgumentParser();a.add_argument('--source-dir',type=P,required=True);a.add_argument('--project-root',type=P,required=True);o=a.parse_args();ROOT=o.source_dir.resolve();root=o.project_root.resolve();OUT=root/'game/tests/m12_forms';DOC=root/'design/garden-guard/m12';SOURCES=DOC/'art-sources/corgi_actions';build()
