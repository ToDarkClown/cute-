from pathlib import Path
import gzip,json,math,re
from PIL import Image
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
def run():
 baseline=ROOT/'design/garden-guard/m20/evidence/battle-home-faces-final-459b0daf/m20_home_edges.json'
 rs=json.loads(baseline.read_bytes())['probe']['facings'];out=[]
 rx=lambda s:list(map(float,re.findall(r'-?[\d]+(?:\.\d+)?',s)))
 a=[np.array(Image.open(ROOT/'game/assets/garden_guard_m21/home_neon'/(s+'.png')))[:,:,3] for s in ['default','damaged']]
 for row in [v for v in rs if v['sku']=='m18_home_neon' and v['variant']=='default']:
  f=row['uniform_fit_bounds'];old=np.array(rx(f['draw'])).reshape(2,2);door=np.array(rx(row['road_arrival']));start=(old[0]-[f['dx'],f['dy']]-door)/f['ratio']+door;size=old[1]/f['ratio']
  gid=row['gid'];m=json.loads(gzip.decompress((ROOT/f'game/data/m14/levels/{gid}.map.bin').read_bytes()));pk=json.loads(gzip.decompress((ROOT/f'game/data/m14/levels/{gid}.packet.bin').read_bytes()))
  routes=m['route'];road=routes['expanded'];last=routes['paths'][0];dx,dy=[(x>y)-(x<y) for x,y in zip(last[-1],last[-2])];end=np.array(last[-1])*56+[60,88]
  pts=np.array([end+np.array([-dy*math.sin(th)+dx*.6*math.cos(th),dx*math.sin(th)+dy*.6*math.cos(th)])*27*r for i in range(11) for th in [-math.pi/2+i*math.pi/10] for r in [.18,.58,.88]])
  protected=[]
  def center(i):return np.array([i%15,i//15])*56+[60,88]
  def near(p):return np.linalg.norm(p-end)<=240
  for k in pk['native']['pad_cells']:
   c=center(k)
   if near(c):protected.extend([c+v for v in [[0,0],[5,0],[-5,0],[0,5],[0,-5]]])
  for k in pk['native']['treasure_cells']:
   c=center(k)
   if near(c):protected.extend(c+v for v in [(x,y) for x in [-21,-12,0,12,21] for y in [-13,0,14,22]]+[(24,-28),(15,-21)])
  for k in routes['road_cells']:
   c=center(k)
   if near(c) and not np.array_equal(c,end):protected.append(c)
  options=[]
  for ratio in [1.,1.06,1.12,1.18]:
   for push in [0.,3.,6.,9.,12.,-3.,-6.]:
    for across in [0.,-3.,3.,-6.,6.]:
     delta=np.array([-dx,-dy])*push+np.array([dy,-dx])*across;pos=door+(start-door)*ratio+delta
     def counts(points,threshold):
      q=np.floor((np.asarray(points)-pos)/(size*ratio)*[768,640]).astype(int);z=np.clip(q,[0,0],[767,639]);return [int(((im[z[:,1],z[:,0]]>=threshold)&(q==z).all(axis=1)).sum()) for im in a]
     if max(counts(protected,57))>0:continue
     cnt=counts(pts,141);worst=33-min(cnt);options.append((worst,round((ratio-1.)*48+float(np.linalg.norm(delta))*.9,5),ratio,push,across,cnt))
  out.append({'id':gid,'historical_ratio':f['ratio'],'best_legal_at_or_smaller':min((r for r in options if r[2]<=f['ratio']),default=None),'old_default_uncovered':row['uncovered_m18'],'source':'Offline frozen road/pad/chest and archived dimensions; real placement, HP plaques and 32 draws require native verification.'})
 return out
if __name__=='__main__':print(json.dumps(run(),indent=2))
