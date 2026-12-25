"""Independent frozen-coordinate estimate for roof badges; not native render proof."""
from pathlib import Path
import argparse,json,collections,math,time
ROOT=Path(__file__).resolve().parents[1]
root=ROOT/'game/tests/m45_frozen';count=0
rpt=[]
point=lambda i:(60+56*(i%15),88+56*(i//15))
clamp=lambda v,a,b:max(a,min(b,v))
def inter(a,b):
 return max(0,min(a[0]+a[2],b[0]+b[2])-max(a[0],b[0]))*max(0,min(a[1]+a[3],b[1]+b[3])-max(a[1],b[1]))
def solve(body,obs):
 x,y,w,h=body;cx=x+w/2
 base=(clamp(cx,61,899),clamp(y-20,18,521))
 dxmax=max(23,59.0)
 xs=[base[0],cx-dxmax,cx+dxmax]+[cx+d*sgn for d in range(4,math.ceil(dxmax)+1,4) for sgn in [-1,1]]
 trials=[]
 for rise in [0,4,8,12,16,20,24,28,29,-4,-8,-12,-16,-20]:
  for xx in xs:
   p=(clamp(xx,63,897),clamp(base[1]-rise,22,516))
   if abs(p[0]-cx)>dxmax+.01:continue
   box=(p[0]-63,p[1]-22,126,46)
   hits=[(a,b) for a,b in obs if inter(box,b)>0]
   cost=abs(p[0]-base[0])+abs(p[1]-base[1])*.72 + max(0,abs(p[0]-cx)-max(23.0,w*.46))*2.0 + max(0,p[1]-base[1])*3.0+sum(10000+inter(box,b) for a,b in hits)
   trials.append((cost,p,hits,box))
 return min(trials,key=lambda r:r[0])
def center_rect(cx,cy,w,h,ax=.5,ay=.5):return (cx-w*ax,cy-h*ay,w,h)
for f in sorted(root.glob('Q*-?.json')):
 c=json.loads(f.read_bytes());home=c['scene']['home'];goal=c['goal'];route=c['route'];obs=[]
 if goal['kind']=='dual':continue
 for k in goal['seals']:
  px,py=point(k);obs.append(('seal'+str(k),(px-28,py-28,56,55)))
 for k,cell in goal['boxes'].items():
  feet=goal.get('box_footprints',{}).get(k,[cell]);a,b=map(point,[feet[0],feet[-1]]);px,py=(a[0]+b[0])/2,(a[1]+b[1])/2;sc=2 if len(feet)==4 else 1
  obs.append(('treasure-'+k,(px-28*sc,py-28*sc,56*sc,56*sc)))
 for m in route['mouths']:
  cell=m['cell'];px,py=point(cell)
  path=route['expanded'][m['lanes'][0]];dx=path[1][0]-path[0][0];dy=path[1][1]-path[0][1]
  # Frozen mouth.entry may be an approach designation; current native entry for
  # a physical border is determined by its position and inward tangent.
  if cell%15==0:side='west'
  elif cell%15==14:side='east'
  elif cell//15==0:side='north'
  elif cell//15==7:side='south'
  else:side='interior'
  inner=side=='interior'
  nx,ny=(-1,0) if side in ['north','south'] else (0,-1)
  fx,fy=px-dx*18+nx*38,py-dy*18+ny*38
  if goal['kind']=='sluice':fx,fy=px-dx*18,py-dy*18+61
  b=center_rect(px,py,48,44,.5,.54) if inner else center_rect(fx,fy,36,36,.5,.86)
  if side in ['north','south']:bx,by=fx-18,fy
  else:bx,by=fx+20,fy-14
  if inner:
   if abs(dy)>.5:bx,by=px+38,py+3
   else:bx,by=px-dx*22,py+32
  bx,by=clamp(bx,14,946),clamp(by,14,526)
  p=center_rect(bx,by,25,25)
  for k,v in [('entry',b),('number',p)]:obs.append((k+str(cell),(v[0]-1,v[1]-1,v[2]+2,v[3]+2)))
 fits=home['skin_fits']
 for key,v in fits.items():
  body=v['world_rect']
  a=solve(body,obs)
  count+=1
  if a[2] or f.stem=='Q15-A':rpt.append({'id':f.stem,'skin':key,'roof':body,'position':a[1],'box':a[3],'overlap':a[2]})
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--out',type=Path,default=ROOT/'tmp/checks'/('m45-roof-badges-'+str(time.time_ns()))/'audit.json')
out=parser.parse_args().out;out.parent.mkdir(parents=True,exist_ok=True)
out.write_text(json.dumps({'scope':'Offline reconstruction from frozen warehouse body, exact seal/cache/physical-entry bounds; native Q15 check is separate. Dual basket HP untouched.', 'skin_slots':count,'blocked':[x for x in rpt if x['overlap']], 'q15': [x for x in rpt if x['id']=='Q15-A']},ensure_ascii=False,indent=2)+'\n','utf-8')
print('skin slots',count,'blocked',sum(1 for x in rpt if x['overlap']),'map counts',collections.Counter(x['id'] for x in rpt if x['overlap']))
if count<435 or any(x['overlap'] for x in rpt):raise SystemExit(1)