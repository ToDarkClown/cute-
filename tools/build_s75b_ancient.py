from pathlib import Path
import argparse, base64, io, json, hashlib
from PIL import Image

root=Path.cwd()
p=argparse.ArgumentParser()
p.add_argument('--transfer',type=Path,help="Optional first-time transfer of the source PNG as Base64")
a=p.parse_args()
master=root/'design/garden-guard/s7-5b/g300/master.png'
blob=base64.b64decode(a.transfer.read_text(encoding='utf-8-sig'),validate=True) if a.transfer else master.read_bytes()
image=Image.open(io.BytesIO(blob)).convert('RGBA')
image.load()
bbox=image.getchannel('A').point(lambda a: 255 if a>16 else 0).getbbox()
if bbox is None or image.getchannel('A').getextrema() != (0,255): raise RuntimeError('Image is not a valid transparent master')
src=root/'design/garden-guard/s7-5b/g300'
out=root/'game/assets/garden_guard_s7_5b/g300'
src.mkdir(parents=True,exist_ok=True)
out.mkdir(parents=True,exist_ok=True)
(src/'master.png').write_bytes(blob)
body=image.crop(bbox)
body.thumbnail((478,347),Image.Resampling.LANCZOS)
registered=Image.new('RGBA',(512,384))
registered.alpha_composite(body,((512-body.width)//2,365-body.height))
registered.save(out/'idle.png', optimize=True)
(src/'source.json').write_text(json.dumps({'route':'OpenAI ImageGen (built-in)','asset':'Ancient Root Caller original AI game art; no outside sprite used','runtime':'res://assets/garden_guard_s7_5b/g300/idle.png','master_sha256':hashlib.sha256(blob).hexdigest(),'source_alpha_bbox':bbox,'pivot':[256,364],'canvas':[512,384],'authoring':'premultiplied Lanczos bounding crop; original pixels otherwise preserved'},ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('root caller', image.size,bbox, registered.getbbox(),(out/'idle.png').stat().st_size)

