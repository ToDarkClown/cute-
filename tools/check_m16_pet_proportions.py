"""M16 offline fixed-scale measurements; no engine, save, external package or GPU."""
from pathlib import Path as P
import json,struct,zlib
def box(p,n,i,h_px=None):
 d=p.read_bytes();w,h,depth,ctype,*_=struct.unpack('>IIBBBBB',d[16:29]); assert (depth,ctype)==(8,6)
 pos=8; parts=[]
 while pos<len(d):
  ln=int.from_bytes(d[pos:pos+4],'big')
  if d[pos+4:pos+8]==b'IDAT':parts.append(d[pos+8:pos+8+ln])
  pos+=12+ln
 raw=zlib.decompress(b''.join(parts)); span=w*4+1; prev=bytearray((i+1)*n); bounds=[n,h,-1,-1]
 for y in range(n if h_px is None else h_px):
  f=raw[y*span]; row=bytearray(raw[y*span+4:y*span+(i+1)*n*4+1:4])
  for x in range(len(row)):
   a=row[x-1] if x else 0;b=prev[x];c=prev[x-1] if x else 0
   if f==1:row[x]=(row[x]+a)&255
   elif f==2:row[x]=(row[x]+b)&255
   elif f==3:row[x]=(row[x]+((a+b)//2))&255
   elif f==4:
    p0=a+b-c;d1,d2,d3=abs(p0-a),abs(p0-b),abs(p0-c);v=a if d1<=d2 and d1<=d3 else b if d2<=d3 else c;row[x]=(row[x]+v)&255
  for x,v in enumerate(row[i*n:]):
   if v>48:bounds=[min(x,bounds[0]), min(y,bounds[1]), max(x,bounds[2]),max(y,bounds[3])]
  prev=row
 return (bounds[0],bounds[1],bounds[2]+1,bounds[3]+1)

from pathlib import Path
import argparse, hashlib, math, re
ROOT=Path(__file__).resolve().parents[1]
def measure(override=None,cell=None):
 a=json.loads((ROOT/'game/data/art_library.json').read_text('utf-8-sig'))
 body_src=(ROOT/'game/scripts/garden_guard/s5_pet_profiles.gd').read_text('utf-8')
 scale_src=(ROOT/'game/scripts/garden_guard/s6_desktop_furniture.gd').read_text('utf-8')
 shape={k:(int(w),int(h)) for k,w,h in re.findall(r'"(\w+)": Vector2\((\d+),(\d+)\)',body_src.split('const LIFE_BODY := {')[1].split('}')[0])}
 unit,lo,hi=map(float,re.search(r'clampf\(([\d.]+) / sqrt\(extent.x \* extent.y\), ([\d.]+), ([\d.]+)\)',body_src).groups())
 sofa_factor=float(re.search(r'const ART_SCALE := ([\d.]+)',scale_src)[1])
 sofa_nom=int(re.search(r'"cushion": \["s5_pet_cushion", Vector2i\((\d+),',scale_src)[1])
 sofa=ROOT/'game'/a['textures']['s5_pet_cushion'][6:]
 w,h=struct.unpack('>II',sofa.read_bytes()[16:24]);sb=box(sofa,w,0,h)
 sofa_w=sofa_nom*(sb[2]-sb[0])/w
 result={}
 for k in a['life']:
  f=a.get('life_hd',{}).get(k,{}).get('idle') or a['textures']['s5_life_'+k+'_idle']
  p=ROOT/'game'/f[6:];n=512 if k in a.get('life_hd',{}) else 128;i=1 if k in ['claude','deepseek'] else 0
  if k=='bigmouth':p=Path(override) if override else ROOT/'game/tests/m12_corgi/life_default.png';n=cell or 128
  b=box(p,n,i);width=(b[2]-b[0])*128/n;height=(b[3]-b[1])*128/n
  sw,sh=shape[k];assert abs(width-sw)<=3 and abs(height-sh)<=3,(k,width,height,shape[k])
  factor=min(hi,max(lo,unit/math.sqrt(sw*sh)))
  visible_w=width*factor;visible_h=height*factor
  result[k]={'reference':str(p.relative_to(ROOT)) if p.is_relative_to(ROOT) else str(p),'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'idle_frame':i,'alpha_box':b,'old_size':[width,height],'new_size':[round(visible_w,2),round(visible_h,2)],'ratio_old_192dpi':round(sofa_w*2*1.45/width,3),'ratio_new_all_dpi':round(sofa_w*sofa_factor/visible_w,3)}
  assert 1.13<result[k]['ratio_new_all_dpi']<2.05
 return {'method':'Offline original PNG RGBA scanlines, alpha>48. No upscaling of pictures for measurement. Sorted by source idle identity; ratio = opaque cushion width / opaque pet width, not frame/window width. Other actions and skins may differ. Does not replace native screenshot or feeding checks.','corgi_source':'new life atlas supplied by caller' if override else 'M12 F1 source; new atlas pending independent measurement','sofa_image_px':[w,h],'sofa_box':sb,'new_sofa_opaque_width':round(sofa_w*sofa_factor,3),'rows':result}
if __name__=='__main__':
 ps=argparse.ArgumentParser();ps.add_argument('--output',type=Path);ps.add_argument('--corgi-sheet',type=Path);ps.add_argument('--corgi-cell',type=int);opt=ps.parse_args()
 out=json.dumps(measure(opt.corgi_sheet,opt.corgi_cell),indent=2,ensure_ascii=False)
 if opt.output:opt.output.write_text(out+'\n','utf-8')
 else:print(out)
