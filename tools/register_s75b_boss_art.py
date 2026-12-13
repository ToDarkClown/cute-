"""Verify and register the S7-5B source assets without changing their pixels."""
from pathlib import Path
import argparse, hashlib, json
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument('--check',action='store_true')
args=p.parse_args()
runtime=ROOT/'game/assets/garden_guard_s7_5b'
sources=ROOT/'design/garden-guard/s7-5b'
paths=ROOT/'game/scripts/garden_guard/s7_5b_regional_boss.gd'
actual=paths.read_text(encoding='utf-8')
directory=runtime.relative_to(ROOT/'game').as_posix()
names={'g050':'厚壳石犰','g100':'犁沟滚团','g150':'荆篱召集者','g200':'萤灯伏壳','g300':'古根召集者'}
rows=[]
for level, name in names.items():
    for pose in ('idle','cast') if level!='g300' else ('idle',):
        file=runtime/level/(pose+'.png')
        res='res://'+file.relative_to(ROOT/'game').as_posix()
        assert res in actual, res
        with Image.open(file) as im:
            im.load()
            assert im.mode=='RGBA' and im.size==(512,384)
            alpha=im.getchannel('A')
            assert alpha.getextrema()==(0,255)
            x0,y0,x1,y1=alpha.point(lambda a:255 if a>120 else 0).getbbox()
            assert 3<x0<x1<509 and 3<y0 and 353<y1<375,(res,(x0,y0,x1,y1))
        meta=[q.relative_to(ROOT).as_posix() for q in sorted((sources/level).glob('*.json'))]
        assert meta,level+' has no source record'
        rows.append({'id':level+'_'+pose,'name':name,'target':res,'source_records':meta,
                     'canvas':[512,384],'pivot':[256,364],'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
payload={'id':'s7_5b_regional_bosses','provenance':'OpenAI ImageGen, original artwork created for this project; source records and master files archived with S7-5B.',
         'license':'Project-original AI-generated artwork; no imported third-party assets','runtime_directory':directory,'images':rows}
target=ROOT/'tools/policy_garden_guard_s7_5b.json'
serial=json.dumps(payload,ensure_ascii=False,indent=2)+'\n'
if args.check:
    assert json.loads(target.read_text(encoding='utf-8'))==payload,'asset registry is stale'
else:
    target.write_text(serial,encoding='utf-8')
print('S7-5B original art: %d verified RGBA poses, five bosses' % len(rows))

