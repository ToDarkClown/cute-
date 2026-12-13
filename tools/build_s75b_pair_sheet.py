"""Split the original transparent spring/summer development sheet into registered poses."""
from pathlib import Path
from PIL import Image, ImageChops, ImageFilter
from collections import deque
import argparse,base64,hashlib,io,json
from time import time

root=Path.cwd()
cli=argparse.ArgumentParser()
cli.add_argument('--from-transfer',action='store_true')
args=cli.parse_args()
design=root/'design/garden-guard/s7-5b'
asset=root/'game/assets/garden_guard_s7_5b'
master_path=design/'spring-summer.master.png'
if args.from_transfer:
    not_owned=[p for level in ['g050','g100'] for p in [asset/level/'idle.png',asset/level/'cast.png'] if p.exists()]
    if not_owned: raise RuntimeError('Existing independently-authored poses; do not overwrite: '+str(not_owned))
    merged=''.join((root/'tmp'/f's75b_pair_master_part{i}.txt').read_text(encoding='utf-8-sig').strip() for i in range(4))
    blob=base64.b64decode(merged,validate=True)
else:
    blob=master_path.read_bytes()
sheet=Image.open(io.BytesIO(blob)).convert('RGBA')
sheet.load()
w,h=sheet.size
assert sheet.getchannel('A').getextrema()==(0,255)
design.mkdir(exist_ok=True,parents=True)

def cut(rect):
    im=sheet.crop(rect)
    a=im.getchannel('A')
    bw,bh=im.size
    core=a.point(lambda x:255 if x>=118 else 0).tobytes()
    seen=bytearray(len(core))
    keep=[]
    for start,solid in enumerate(core):
        if not solid or seen[start]: continue
        comp=[]
        q=deque([start]);seen[start]=1
        while q:
            j=q.popleft(); comp.append(j); x=j%bw; y=j//bw
            for z in ((j-1 if x else j),(j+1 if x+1<bw else j),
                      (j-bw if y else j),(j+bw if y+1<bh else j)):
                if core[z] and not seen[z]:
                    seen[z]=1;q.append(z)
        if len(comp)>len(keep): keep=comp
    if not keep:raise ValueError('No body pixels.')
    m=bytearray(len(core))
    for i in keep:m[i]=255
    region=Image.frombytes('L',im.size,bytes(m)).filter(ImageFilter.MaxFilter(9))
    im.putalpha(ImageChops.multiply(a,region))
    return im.crop(im.getbbox())

sets={
 'g050': [cut((0,0,w//2,h//2)),cut((w//2,0,w,h//2))],
 'g100': [cut((0,h//2,w//2,h)),cut((w//2,h//2,w,h))],
}
master_path.write_bytes(blob)
sha=hashlib.sha256(blob).hexdigest()
for level, images in sets.items():
    out=asset/level;out.mkdir(exist_ok=True,parents=True)
    src=design/level;src.mkdir(exist_ok=True,parents=True)
    common=min(474/max(i.width for i in images),346/max(i.height for i in images))
    poses=[]
    for tag, body in zip(('idle','cast'),images):
        body=body.resize((round(body.width*common),round(body.height*common)),Image.Resampling.LANCZOS)
        canvas=Image.new('RGBA',(512,384))
        canvas.alpha_composite(body,((512-body.width)//2,365-body.height))
        path=out/(tag+'.png');canvas.save(path,optimize=True)
        poses.append({'pose':tag,'bbox':canvas.getbbox(),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    meta={'route':'OpenAI ImageGen (built-in)','joint_master':'../spring-summer.master.png','master_sha256':sha,
          'source':'Original AI-assisted project artwork. No outside image references.',
          'foot':[256,364],'canvas':[512,384],'direction':'left','common_scale':common,'poses':poses,
          'concept':'Spring armadillo tucked / exposed stone shell' if level=='g050' else 'River otter with copper guard / tightly curled rolling silhouette'}
    (src/'source.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf-8')
    print(level,poses)

