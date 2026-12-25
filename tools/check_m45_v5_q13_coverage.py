"""Exact circle/unique-road edge intersections at the approved Q13-A cell (geometric reach, not damage)."""
import json,math,time,sys
from collections import defaultdict
from m45_trial_v5 import prepare_v5
from m45_contract import FROZEN,ROOT
from m45_wave_capacity import paths
def clipped(origin,a,b,r):
    x,y=origin;dx=(b[0]-a[0])*56;dy=(b[1]-a[1])*56;ox=(a[0]-x)*56;oy=(a[1]-y)*56
    aa=dx*dx+dy*dy;bb=2*(ox*dx+oy*dy);cc=ox*ox+oy*oy-r*r
    det=bb*bb-4*aa*cc
    if det<=0 or aa<=0:return 0
    l,h=sorted(((-bb-math.sqrt(det))/(2*aa),(-bb+math.sqrt(det))/(2*aa)))
    return max(0.,min(1,h)-max(0,l))*math.sqrt(aa)
def main():
    c,eff=prepare_v5(json.loads((FROZEN/"Q13-A.json").read_bytes()))
    center=(2,4);cell=center[0]+15*center[1]
    assert cell==62 and cell in eff["native"]["free_cells"] and cell not in eff["native"]["seals"]
    edges=defaultdict(set)
    for lane,way in enumerate(paths(c["route"])):
        # m45_wave_capacity.paths returns expanded zero-based (x,y) cell pairs.
        for a,b in zip(way,way[1:]):
            edges[tuple(sorted((a,b)))].add(lane)
    roles={(0,1,2,3):"shared",(0,2):"upper_spawn",(1,3):"lower_spawn",(0,1):"long_bank",(2,3):"wet_bank"}
    order=list(roles.values());results=[]
    for actor in ["mushroom","longneck","bigmouth"]:
        for tier,r in enumerate(eff["trial_v5"]["actor_stages"][actor]["range"]):
            totals={k:0. for k in order}
            for (a,b),lanes in edges.items():
                tag=roles[tuple(sorted(lanes))]
                totals[tag]+=clipped(center,a,b,r)
            results.append({"actor":actor,"tier":tier,"radius_px":r,"distinct_edge_length_px":{k:round(v,2) for k,v in totals.items()}})
    assert any(v["actor"]=="mushroom" and v["tier"]==0 and v["distinct_edge_length_px"]["upper_spawn"]>0 and v["distinct_edge_length_px"]["lower_spawn"]>0 for v in results)
    d=ROOT/"tmp/checks/m45-v5-qa"/("geometry-q13-"+str(time.time_ns()));d.mkdir(parents=True);(d/"coverage.json").write_text(json.dumps({"approved_cell":62,"free":True,"effective_id":eff["effective_id"],"results":results,"scope":"Static unique road length; not simultaneous attack, damage or natural gameplay."},indent=2),encoding="utf-8");print(d);print(results)
if __name__=="__main__":main()
