"""Rebuild the isolated six-region B2 catalog. Read-only inputs; runtime generation needs no Pillow."""
import argparse, base64, hashlib, json, math, subprocess, sys, zlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tmp/m3c_image_audit_deps'))
from PIL import Image
TARGET=ROOT/'tools/m45_scene_catalog.json'
def read(p): return json.loads(p.read_text('utf-8-sig'))
def rel(p): return ROOT/'game'/p.removeprefix('res://')
def packed(o):return json.dumps(o,ensure_ascii=False,sort_keys=True,separators=(',',':'))
def calibrated_sill(path,face,a,b):
    # Godot m32_directional_homes.gd solid_end + 21 raster samples. Source origins
    # are full PNG pixels; translating to/from integer used_rect does not alter the result.
    v={'west':(-1,0),'east':(1,0),'north':(0,-1),'south':(0,1)}[face]
    with Image.open(rel(path)) as im:
        alpha=im.convert('RGBA').getchannel('A');w,h=im.size;px=alpha.load()
        def solid(p):
            x,y=math.floor(p[0]),math.floor(p[1]);return 0<=x<w and 0<=y<h and px[x,y]>=179
        def inset(p,q):
            length=math.dist(p,q);steps=math.floor(min(4,length*.02)*4)
            for i in range(steps+1):
                at=[p[j]+(q[j]-p[j])/length*i*.25 for j in (0,1)]
                if solid(at):return at
            return p
        result=None
        for i in range(7):
            start=[a[j]-v[j]*i*.25 for j in (0,1)];end=[b[j]-v[j]*i*.25 for j in (0,1)];p=inset(start,end);q=inset(end,start)
            if i==0:result=p,q
            if all(solid([p[j]+(q[j]-p[j])*n/20 for j in (0,1)]) for n in range(21)):return p,q
        return result
def build():
    job=subprocess.run(['node',str(ROOT/'tools/m45_b2_scene_worker.cjs')],input='{"op":"catalog"}\n',text=True,encoding='utf8',capture_output=True,check=True)
    regions=json.loads(job.stdout)['result']; aliases=read(ROOT/'game/data/art_library.json')['textures']
    reverse={v:k for k,v in aliases.items()}; store={}; biomes={}
    def item(path,mask=False):
        if path in store:return store[path]
        f=rel(path)
        with Image.open(f) as im:
            alpha=im.convert('RGBA').getchannel('A');bbox=alpha.getbbox()
            if not bbox:raise ValueError('empty texture '+path)
            rec={'source_size':list(im.size),'tight_alpha_bbox':list(bbox),'sha256':hashlib.sha256(f.read_bytes()).hexdigest()}
            if mask:
                raw=alpha.point(lambda a:255 if a>=140 else 0).convert('1',dither=Image.Dither.NONE).tobytes()
                rec['solid_mask_z64']=base64.b64encode(zlib.compress(raw,9)).decode('ascii')
        store[path]=rec;return rec
    def asres(file):return file.replace('game/','res://',1)
    for i,(region,z) in enumerate(zip(['spring','summer','autumn','forest','snow','ancient'],regions)):
        art={}
        for key,(file,w,h,role,*_) in z['art'].items():
            path=asres(file);alias=key if aliases.get(key)==path else reverse[path]
            item(path,True)
            art[key]={'alias':alias,'path':path,'display_size':[w,h],'footprint':[max(1,math.ceil((w-4)/56)),max(1,math.ceil((h-4)/56))],'b2_role':role}
        biomes[region]={'region_no':i+1,'art':art,'background':{'path':asres(z['bg']),'road':asres(z['road']),'edge':asres(z['edge'])}}
    # Decorative aliases are only permitted for art-library registered files. Select entire
    # scenery namespaces used by the frozen decorator; never import additional textures into Godot.
    decor={}
    blueprint=(ROOT/'game/tests/m32_b2_blueprints.gd').read_text('utf8').split('const DECOR =',1)[1]
    import re
    allowed=set(re.findall(r'"([^"]+)"\s*:\s*"res://',blueprint.split('}',1)[0]))
    allowed.update(v['alias'] for z in biomes.values() for v in z['art'].values())
    for k in sorted(allowed):
        path=aliases[k];item(path);decor[path]=k
    specs=read(ROOT/'game/data/s7_4_landmark_homes.json')['skins'];refs=read(ROOT/'game/tests/m32_home_body_sizes.json')['skins']
    houses={}
    for s in specs:
        skin=s['skin_id'];theme=s['theme'];sl=Path(s['battle_texture']).stem
        prefix='res://tests/m32_home_art/'+theme+'/'+sl+'/';anchors=read(rel(prefix+'anchors.json'))
        house={'region':theme,'role':s['role'],'views':{}}
        for face in ('west','east','south','north'):
            path=prefix+face+'.png';item(path,True);a=anchors[face]
            assert abs(a['model_door_span']-a['source_door_span'])<1e-5
            p,q=calibrated_sill(path,face,a['a'],a['b'])
            house['views'][face]={'a':p,'b':q,'authored_a':a['a'],'authored_b':a['b'],'path':path,'body_box':refs[skin][face]}
        houses[skin]=house
    assert len(houses)==31
    return {'schema':'m45.scene-catalog/1','regions':biomes,'decor_alias_by_path':decor,'sources':store,'homes':houses}
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--write',action='store_true');args=p.parse_args()
    doc=build();text=packed(doc)+'\n'
    if args.write:TARGET.write_text(text,'utf8')
    elif TARGET.read_text('utf8')!=text:raise SystemExit('catalog stale: review source diff and run --write')
    print('regions',len(doc['regions']),'registered real textures',len(doc['sources']),'warehouse views',sum(len(x['views']) for x in doc['homes'].values()))
