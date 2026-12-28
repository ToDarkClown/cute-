"""Create and verify 31×4 lossless warehouse + approach-anchor resources, now payload v2.
No import/editor/Godot invocation; pixels, original PNG bytes and approved thresholds unchanged."""
from pathlib import Path
import argparse,hashlib,json
from m45_contract import canonical
G=Path(__file__).resolve().parents[1]/'game';OLD=G/'tests/m32_home_art';OUT=G/'data/m13/homes'
def h(b):return hashlib.sha256(b).hexdigest()
def sync(p,b,write):
    if p.is_file() and p.read_bytes()==b:return
    if not write:raise ValueError('candidate warehouse differs: '+str(p))
    p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
def build(write=False):
    sizes=json.loads((G/'tests/m32_home_body_sizes.json').read_bytes())['skins'];reg={}
    for where in sorted(OLD.glob('*/*/anchors.json')):
        region,skin,_=where.relative_to(OLD).parts;owner='s74_landmark_home_'+region+'_'+skin
        dims=sizes[owner];anchors=json.loads(where.read_bytes())
        for face in ('west','east','north','south'):
            src=where.with_name(face+'.png');b=src.read_bytes()
            assert b.startswith(b'\x89PNG\r\n\x1a\n') and len(anchors[face]['a'])==2 and len(dims[face])==2,(owner,face)
            source=b.hex();measure=canonical(anchors[face]).decode()
            data=('''[gd_resource type="Resource" load_steps=2 format=3]
[ext_resource type="Script" path="res://scripts/garden_guard/m13/home_image.gd" id="1"]
[resource]
script = ExtResource("1")
payload_format = 2
art_sha256 = "'''+h(b)+'"\npng_length = '+str(len(b))+'\npng_hex = "'+source+'"\nanchor_info = '+json.dumps(measure,ensure_ascii=False)+'\naccepted_size = Vector2('+', '.join(map(str,dims[face]))+')\n').encode('utf8')
            name=f'{region}/{skin}/{face}.tres';sync(OUT/name,data,write)
            reg[name]={'source':src.relative_to(G).as_posix(),'sha256':h(b),'resource_sha256':h(data),'anchor_sha256':h(canonical(anchors[face])),'accepted_size':dims[face],'payload_length':len(b)}
    if len(reg)!=len(sizes)*4 or len(reg)!=124:raise ValueError('review complete stable warehouse inventory before regeneration')
    sync(OUT/'index.json',canonical({'schema':'m13.facing-homes/2','payload_format':2,'inputs':reg}),write)
    print('warehouse directions',len(reg),'registered skins',len(sizes),'exact PNG bytes, format 2, unchanged thresholds')
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--write',action='store_true');build(ap.parse_args().write)
