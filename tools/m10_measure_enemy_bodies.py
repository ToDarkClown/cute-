"""Measure original alpha occupancy, not the transparent frame canvas or center distance.
No dependency/download, no image modification, no game launch.
"""
import json,struct,zlib,re,statistics
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]/'game'
def read(p):return json.loads(p.read_bytes())
def rgba_crop(p,x,y,w,h):
 b=p.read_bytes(); W,H,depth,kind,_,_,inter=struct.unpack('>IIBBBBB',b[16:29]);assert depth==8 and kind==6 and inter==0,(p,W,H,kind)
 off=8;blocks=[]
 while off<len(b):
  n,kind=struct.unpack('>I4s',b[off:off+8]);data=b[off+8:off+8+n];off+=n+12
  if kind==b'IDAT':blocks.append(data)
 raw=zlib.decompress(b''.join(blocks));stride=W*4;last=bytearray(stride);alpha=[]
 for row in range(y+h):
  start=row*(stride+1);f=raw[start];r=bytearray(raw[start+1:start+1+stride])
  if f==0:pass
  elif f==1:
   for i in range(4,stride):r[i]=(r[i]+r[i-4])&255
  elif f==2:r=bytearray((a+c)&255 for a,c in zip(r,last))
  elif f in (3,4):
   for i in range(stride):
    a=r[i-4] if i>=4 else 0;c=last[i];z=last[i-4] if i>=4 else 0
    if f==3:v=(a+c)//2
    else:
     q=a+c-z;da,dc,dz=abs(q-a),abs(q-c),abs(q-z);v=a if da<=dc and da<=dz else c if dc<=dz else z
    r[i]=(r[i]+v)&255
  else:raise ValueError(f)
  if row>=y:alpha.append(list(r[4*x+3:4*(x+w):4]))
  last=r
 return alpha
def measure(a,scale):
 # Core alpha opaque enough to contribute visible occlusion, remove isolated decorations.
 coords={(x,y) for y,r in enumerate(a) for x,v in enumerate(r) if v>=120}
 parts=[]
 while coords:
  seed=coords.pop();part=[seed];stack=[seed]
  while stack:
   x,y=stack.pop()
   for q in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
    if q in coords:coords.remove(q);stack.append(q);part.append(q)
  parts.append(part)
 p=max(parts,key=len); xs=sorted(x for x,y in p);ys=sorted(y for x,y in p)
 # trim antialiasing and narrow accessories using 1st–99th area percentile.
 def span(v):return (v[int(.99*(len(v)-1))]-v[int(.01*(len(v)-1))]+1)*scale
 return [round(span(xs),1),round(span(ys),1)]
def main():
 actors=read(ROOT/'data/art_library.json')['actors']
 for source in ('s5_battle_support.json','s7_chestnut_slinger.json'):
  actors.update({k.split('/')[0]:v for k,v in read(ROOT/'data'/source)['frames'].items() if '/default/' in k})
 names=['slime','armadillo','sprout_slime','herb_snail','burrow_mole','shell_thrower','clover_medic','wind_hare','brass_beetle','frost_moth','chestnut_slinger']
 for name in names:
  t=(ROOT/actors[name].removeprefix('res://')).read_text(encoding='utf8')
  src={k:ROOT/p.removeprefix('res://') for p,k in re.findall(r'\[ext_resource[^\n]*?path="([^"]+)" id="([^"]+)"\]',t)}
  frames=[(k,tuple(map(int,q.split(',')))) for k,q in re.findall(r'atlas = ExtResource\("([^"]+)"\)\s*region = Rect2\(([^)]+)\)',t)]
  acc=[]; seen=set()
  for k,(x,y,w,h) in frames:
   if not ('idle' in src[k].name.lower() or 'move' in src[k].name.lower() or name=='chestnut_slinger') or k in seen:continue
   seen.add(k)
   acc.append(measure(rgba_crop(src[k],x,y,w,h),.68*(128/192 if name in ['clover_medic','wind_hare','brass_beetle','frost_moth'] else 1)))
  print(name,acc,tuple(round(statistics.median(v[i] for v in acc),1) for i in range(2)))
if __name__=='__main__':main()

