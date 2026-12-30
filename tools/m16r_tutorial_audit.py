"""Pure read-only proof, not a Godot combat test and never a claim about natural wins."""
import argparse,gzip,json
from math import dist,hypot
from pathlib import Path
from m12_effective import prepare
from m16_tutorial_patch import project
from m45_contract import canonical,digest
from m14_resources import GAME,M13,OUT

def load(path):return json.loads(path.read_bytes())
def decoded(path):return json.loads(gzip.decompress(path.read_bytes()))
def point_to_line(p,a,b):
    axis=(b[0]-a[0],b[1]-a[1])
    t=max(0,min(1,sum((x-y)*v for x,y,v in zip(p,a,axis))/sum(v*v for v in axis)))
    return hypot(p[0]-a[0]-axis[0]*t,p[1]-a[1]-axis[1]*t)
def static_geometry(gid,c,p):
    cells=c['route']['expanded'];common=[]
    for a,b in zip(*[reversed(x) for x in cells]):
        if a!=b:break
        common.append(a)
    suffix=common[::-1]
    merge=suffix[0][0]+15*suffix[0][1]
    first,second,expect=(54,72,55) if gid=='G002' else (53,71,54)
    xy=lambda i:(i%15,i//15)
    firstdist=[56*min(point_to_line(xy(first),a,b) for a,b in zip(path,path[1:])) for path in cells]
    seconddist=56*min(point_to_line(xy(second),a,b) for a,b in zip(suffix,suffix[1:]))
    allowed=set(p['native']['free_cells'])
    radius=p['native']['actors']['bigmouth']['radius']
    assert first in allowed and second in allowed and merge==expect
    assert all(x<=radius for x in firstdist) and seconddist<=radius
    return dict(merge=merge,first=first,second=second,first_per_lane_px=firstdist,second_to_common_px=seconddist,
                between_feet_px=round(56*dist(xy(first),xy(second)),3),radius_baseline_px=radius,
                cost_per_real_unit=p['native']['actors']['bigmouth']['cost'])
def run(live):
    before={};after={};result={}
    for gid in ('G002','G003'):
        c,p=prepare(load(GAME/'tests/m67_frozen'/(gid+'.json')),'live',None)
        assert canonical(c)==gzip.decompress((M13/'maps'/(gid+'.map.gz')).read_bytes())
        original=[w['spawns'] for w in c['wave']['waves']]
        before[gid]=list(map(len,original))
        if gid=='G003':e=project(c,p)
        q=p['native']['wave_spawns']
        after[gid]=list(map(len,q))
        assert [w['spawns'] for w in c['wave']['waves']]==q==[w['spawns'] for w in p['wave']['waves']]
        assert all(w['capacity']['accepted'] and w['capacity']['severe_ticks']==w['capacity']['same_tick_pairs']==0 for w in c['wave']['waves'])
        result[gid]=dict(geometry=static_geometry(gid,c,p),queue_sha256=digest(q),opening_food_source='actual fresh save only in separate Godot course receipt')
    assert before=={'G002':[5,7],'G003':[8,10,9,13,11]} and after=={'G002':[5,7],'G003':[5,5,5,7]}
    actual=None
    if live:
        delta=[];total=0
        for n in range(1,301):
            gid='G%03d'%n
            old=decoded(M13/'maps'/(gid+'.map.gz'))
            new=decoded(OUT/'levels'/(gid+'.map.bin'));p=decoded(OUT/'levels'/(gid+'.packet.bin'))
            if old['wave']!=new['wave']:delta.append(gid)
            q=[w['spawns'] for w in new['wave']['waves']]
            assert q==p['native']['wave_spawns']==[w['spawns'] for w in p['wave']['waves']]
            if gid=='G003':assert digest(q)==e['queue_sha256']
            if n>=4:assert min(map(len,q))>=15
            total+=sum(map(len,q))
        assert delta==['G003'] and total==52413
        actual=dict(changed_waves_in_levels=delta,direct_before_choices=total,levels=300)
    print(json.dumps(dict(scope='offline producer geometry & nominal entrance checks, NOT real interception or human play',before=before,after=after,levels=result,formal_corpus=actual),ensure_ascii=False,indent=2))
if __name__=='__main__':
    cli=argparse.ArgumentParser();cli.add_argument('--live',action='store_true',help='also require final formal 300-map projection');run(cli.parse_args().live)
